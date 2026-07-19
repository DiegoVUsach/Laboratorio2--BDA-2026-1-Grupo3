-- ============================================================
-- LAB 2 - CAPA GEOESPACIAL (PostGIS) - Grupo 3: Clanes y Raids
-- Aditivo sobre el esquema v2 del Lab 1. Ejecutar DESPUES de script_db.sql.
-- Dos sistemas de coordenadas:
--   * GPS real  (SRID 4326): sede del clan y ubicacion de la raid.
--   * Mundo virtual (SRID 0): posiciones en el encuentro, boss, regiones.
-- ============================================================
CREATE EXTENSION IF NOT EXISTS postgis;

-- ------------------------------------------------------------
-- Componente espacial: geometrias en las tablas existentes
-- ------------------------------------------------------------
ALTER TABLE clanes ADD COLUMN IF NOT EXISTS sede geometry(Point, 4326);          -- HQ real (GPS)
ALTER TABLE clanes ADD COLUMN IF NOT EXISTS sede_virtual geometry(Point, 0);     -- HQ en el mundo virtual
ALTER TABLE raids  ADD COLUMN IF NOT EXISTS ubicacion geometry(Point, 4326);     -- lugar real (GPS)
ALTER TABLE raids  ADD COLUMN IF NOT EXISTS punto_muerte_boss geometry(Point, 0);-- punto de muerte del jefe (virtual)
ALTER TABLE inscripciones_raid ADD COLUMN IF NOT EXISTS posicion geometry(Point, 0); -- posicion del personaje en el encuentro
ALTER TABLE auditoria_liderazgo ADD COLUMN IF NOT EXISTS coordenadas geometry(Point, 0); -- donde se transfirio el mando

-- Regiones del mundo virtual (poligonos)
CREATE TABLE IF NOT EXISTS region_mapa (
    id_region SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL,
    geom geometry(Polygon, 0) NOT NULL
);

-- ------------------------------------------------------------
-- Indices GIST (obligatorio; usamos 5 columnas espaciales)
-- ------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_gist_clanes_sede  ON clanes USING GIST (sede);
CREATE INDEX IF NOT EXISTS idx_gist_raids_ubic   ON raids  USING GIST (ubicacion);
CREATE INDEX IF NOT EXISTS idx_gist_raids_boss   ON raids  USING GIST (punto_muerte_boss);
CREATE INDEX IF NOT EXISTS idx_gist_insc_pos     ON inscripciones_raid USING GIST (posicion);
CREATE INDEX IF NOT EXISTS idx_gist_region_geom  ON region_mapa USING GIST (geom);

-- ============================================================
-- TAREA PostGIS: clanes mas cercanos a un GPS -> GeoJSON
-- ============================================================
-- Usa el operador KNN (<->) que aprovecha el indice GIST para el
-- ordenamiento por cercania, y ST_DistanceSphere para reportar metros.
CREATE OR REPLACE FUNCTION fn_clanes_cercanos(
    p_lon double precision,
    p_lat double precision,
    p_limit integer DEFAULT 5
)
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(f), '[]'::jsonb)
    )
    FROM (
        SELECT jsonb_build_object(
            'type', 'Feature',
            'geometry', ST_AsGeoJSON(c.sede)::jsonb,
            'properties', jsonb_build_object(
                'id_clan', c.id_clan,
                'nombre_clan', c.nombre_clan,
                'distancia_m', round(ST_DistanceSphere(
                    c.sede, ST_SetSRID(ST_MakePoint(p_lon, p_lat), 4326))::numeric, 1)
            )
        ) AS f
        FROM clanes c
        WHERE c.sede IS NOT NULL
        ORDER BY c.sede <-> ST_SetSRID(ST_MakePoint(p_lon, p_lat), 4326)
        LIMIT p_limit
    ) sub;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- VISTA MATERIALIZADA: mapa de calor "Clanes mejor rankeados"
-- ============================================================
CREATE MATERIALIZED VIEW IF NOT EXISTS vista_heatmap_clanes AS
SELECT
    c.id_clan,
    c.nombre_clan,
    c.sede,
    COUNT(p.id_personaje)                        AS miembros,
    COALESCE(SUM(p.puntos_dkp_actuales), 0)      AS dkp_total,
    COALESCE(AVG(p.item_level), 0)::int          AS ilvl_promedio
FROM clanes c
LEFT JOIN personaje p ON p.id_clan = c.id_clan
WHERE c.sede IS NOT NULL
GROUP BY c.id_clan, c.nombre_clan, c.sede;

CREATE OR REPLACE FUNCTION refrescar_heatmap_clanes()
RETURNS VOID AS $$
BEGIN
    REFRESH MATERIALIZED VIEW vista_heatmap_clanes;
END;
$$ LANGUAGE plpgsql;

-- Salida GeoJSON del heatmap (peso = dkp_total, para intensidad)
CREATE OR REPLACE FUNCTION fn_heatmap_clanes_geojson()
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(sede)::jsonb,
                'properties', jsonb_build_object(
                    'id_clan', id_clan,
                    'nombre_clan', nombre_clan,
                    'peso', dkp_total,
                    'miembros', miembros,
                    'ilvl_promedio', ilvl_promedio
                )
            )
        ), '[]'::jsonb)
    )
    FROM vista_heatmap_clanes;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- MECANICAS DE PROXIMIDAD: botin solo a personajes dentro de
-- 50 unidades del punto de muerte del jefe.
-- ============================================================
-- Lista de asistentes ELEGIBLES (confirmados y dentro del radio).
CREATE OR REPLACE FUNCTION fn_elegibles_botin(p_id_raid integer, p_radio double precision DEFAULT 50)
RETURNS TABLE(id_personaje integer, nombre_personaje varchar, distancia double precision) AS $$
    SELECT p.id_personaje, p.nombre_personaje,
           round(ST_Distance(i.posicion, r.punto_muerte_boss)::numeric, 2)::double precision
    FROM inscripciones_raid i
    JOIN personaje p ON p.id_personaje = i.id_personaje
    JOIN raids r ON r.id_raid = i.id_raid
    WHERE i.id_raid = p_id_raid
      AND i.confirmado = TRUE
      AND i.posicion IS NOT NULL
      AND r.punto_muerte_boss IS NOT NULL
      AND ST_DWithin(i.posicion, r.punto_muerte_boss, p_radio);
$$ LANGUAGE sql STABLE;

-- MECANICA DE PROXIMIDAD (Lab 2): SOBRESCRIBE sp_distribuir_botin para que,
-- si la raid tiene punto de muerte del jefe, el sorteo del botin solo alcance
-- a los asistentes dentro del radio (50u). Sin punto de boss, cae al
-- comportamiento base (todos los confirmados). sp_finalizar_raid (Lab 1) llama
-- a esta version automaticamente.
CREATE OR REPLACE PROCEDURE sp_distribuir_botin(p_id_raid INTEGER)
LANGUAGE plpgsql
AS $$
DECLARE
    v_boss geometry;
    r RECORD;
    v_item INTEGER;
BEGIN
    SELECT punto_muerte_boss INTO v_boss FROM raids WHERE id_raid = p_id_raid;
    FOR r IN
        SELECT i.id_personaje FROM inscripciones_raid i
        WHERE i.id_raid = p_id_raid AND i.confirmado = TRUE
          AND (v_boss IS NULL
               OR (i.posicion IS NOT NULL AND ST_DWithin(i.posicion, v_boss, 50)))
    LOOP
        SELECT id_item INTO v_item FROM item ORDER BY random() LIMIT 1;
        INSERT INTO botin_pool (id_personaje, id_item, id_raid)
        VALUES (r.id_personaje, v_item, p_id_raid);
        INSERT INTO notificacion (id_personaje, tipo, mensaje)
        VALUES (r.id_personaje, 'BOTIN', 'Recibiste un item para canjear de la raid (proximidad al boss).');
    END LOOP;
END;
$$;

-- ============================================================
-- FORMACION DE GRUPOS: Healers en la misma REGION que el Tanque lider
-- ============================================================
CREATE OR REPLACE FUNCTION fn_healers_misma_region_que_tanque(p_id_raid integer)
RETURNS TABLE(id_personaje integer, nombre_personaje varchar, region varchar) AS $$
    WITH tanque AS (
        SELECT rm.nombre AS region
        FROM inscripciones_raid i
        JOIN region_mapa rm ON ST_Contains(rm.geom, i.posicion)
        WHERE i.id_raid = p_id_raid AND i.rol_en_raid = 'TANQUE'
        ORDER BY i.id_inscripcion
        LIMIT 1
    )
    SELECT p.id_personaje, p.nombre_personaje, rm.nombre
    FROM inscripciones_raid i
    JOIN personaje p ON p.id_personaje = i.id_personaje
    JOIN region_mapa rm ON ST_Contains(rm.geom, i.posicion)
    CROSS JOIN tanque t
    WHERE i.id_raid = p_id_raid
      AND i.rol_en_raid = 'HEALER'
      AND rm.nombre = t.region;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- AUDITORIA TERRITORIAL: al transferir el mando, guardar la coordenada
-- (Sede de Poder). Extiende el trigger de auditoria del Lab 1.
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_auditar_liderazgo()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO auditoria_liderazgo (id_clan, id_lider_anterior, id_lider_nuevo, coordenadas)
    VALUES (OLD.id_clan, OLD.id_lider, NEW.id_lider, NEW.sede_virtual);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
-- (el trigger trg_auditoria_liderazgo del Lab 1 ya invoca esta funcion)

-- Mapa historico de "Sedes de Poder" -> GeoJSON
CREATE OR REPLACE FUNCTION fn_sedes_poder_geojson(p_id_clan integer)
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(coordenadas)::jsonb,
                'properties', jsonb_build_object(
                    'id_auditoria', id_auditoria,
                    'lider_anterior', id_lider_anterior,
                    'lider_nuevo', id_lider_nuevo,
                    'fecha', fecha_transferencia
                )
            )
        ), '[]'::jsonb)
    )
    FROM auditoria_liderazgo
    WHERE id_clan = p_id_clan AND coordenadas IS NOT NULL;
$$ LANGUAGE sql STABLE;
