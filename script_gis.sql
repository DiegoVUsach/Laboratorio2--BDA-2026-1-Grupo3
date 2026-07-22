-- ============================================================
-- LAB 2 - CAPA GEOESPACIAL (PostGIS) - Grupo 3: Clanes y Raids
-- Aditivo sobre el esquema del Lab 1. Ejecutar DESPUES de script_db.sql.
-- ============================================================
-- MUNDO VIRTUAL "AETHERMOOR" (SRID 0, plano cartesiano 1200 x 800).
-- Todo el componente espacial vive en el mundo del juego: sedes de clan,
-- ubicacion de raids, punto de muerte del jefe, posicion de los personajes
-- en el encuentro y regiones del mapa. La "ubicacion" que entrega el
-- cliente es la posicion del personaje dentro del mundo (equivalente al
-- GPS del enunciado, trasladado al dominio del videojuego).
-- ============================================================
CREATE EXTENSION IF NOT EXISTS postgis;

-- ------------------------------------------------------------
-- Componente espacial: geometrias en las tablas existentes
-- ------------------------------------------------------------
ALTER TABLE clanes ADD COLUMN IF NOT EXISTS sede geometry(Point, 0);                  -- sede del clan
ALTER TABLE raids  ADD COLUMN IF NOT EXISTS ubicacion geometry(Point, 0);             -- lugar de la raid
ALTER TABLE raids  ADD COLUMN IF NOT EXISTS punto_muerte_boss geometry(Point, 0);     -- punto de muerte del jefe
ALTER TABLE inscripciones_raid ADD COLUMN IF NOT EXISTS posicion geometry(Point, 0);  -- posicion en el encuentro
ALTER TABLE auditoria_liderazgo ADD COLUMN IF NOT EXISTS coordenadas geometry(Point, 0); -- sede de poder
ALTER TABLE personaje ADD COLUMN IF NOT EXISTS ubicacion geometry(Point, 0);          -- posicion del personaje en el mundo

-- Regiones del mundo virtual (poligonos)
CREATE TABLE IF NOT EXISTS region_mapa (
    id_region SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL,
    tipo   VARCHAR(40) NOT NULL DEFAULT 'llanura',  -- bosque, nieve, pantano, desierto, ciudad, abismo...
    geom geometry(Polygon, 0) NOT NULL
);

-- ------------------------------------------------------------
-- Indices GIST (obligatorio por enunciado)
-- ------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_gist_clanes_sede    ON clanes USING GIST (sede);
CREATE INDEX IF NOT EXISTS idx_gist_raids_ubic     ON raids  USING GIST (ubicacion);
CREATE INDEX IF NOT EXISTS idx_gist_raids_boss     ON raids  USING GIST (punto_muerte_boss);
CREATE INDEX IF NOT EXISTS idx_gist_insc_pos       ON inscripciones_raid USING GIST (posicion);
CREATE INDEX IF NOT EXISTS idx_gist_region_geom    ON region_mapa USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_gist_personaje_ubic ON personaje USING GIST (ubicacion);
CREATE INDEX IF NOT EXISTS idx_gist_auditoria_coord ON auditoria_liderazgo USING GIST (coordenadas);

-- ============================================================
-- TAREA PostGIS: clanes mas cercanos a una ubicacion -> GeoJSON
-- ============================================================
-- Usa el operador KNN (<->), que aprovecha el indice GIST para ordenar
-- por cercania, y ST_Distance para reportar la distancia en unidades
-- del mundo virtual.
CREATE OR REPLACE FUNCTION fn_clanes_cercanos(
    p_x double precision,
    p_y double precision,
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
                'distancia', round(ST_Distance(
                    c.sede, ST_SetSRID(ST_MakePoint(p_x, p_y), 0))::numeric, 1),
                'region', (SELECT rm.nombre FROM region_mapa rm
                           WHERE ST_Contains(rm.geom, c.sede) LIMIT 1)
            )
        ) AS f
        FROM clanes c
        WHERE c.sede IS NOT NULL
        ORDER BY c.sede <-> ST_SetSRID(ST_MakePoint(p_x, p_y), 0)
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
    COALESCE(SUM(p.item_level), 0)               AS ilvl_total,   -- poder militar del clan
    COALESCE(AVG(p.item_level), 0)::int          AS ilvl_promedio,
    COALESCE(SUM(p.puntos_dkp_actuales), 0)      AS dkp_total,    -- moneda, solo informativo
    (SELECT rm.nombre FROM region_mapa rm WHERE ST_Contains(rm.geom, c.sede) LIMIT 1) AS region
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

-- Salida GeoJSON del heatmap (peso = dkp_total, para la intensidad)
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
                    'peso', ilvl_total,
                    'ilvl_total', ilvl_total,
                    'ilvl_promedio', ilvl_promedio,
                    'dkp_total', dkp_total,
                    'miembros', miembros,
                    'region', region
                )
            )
        ), '[]'::jsonb)
    )
    FROM vista_heatmap_clanes;
$$ LANGUAGE sql STABLE;

-- Regiones del mundo -> GeoJSON (para dibujar el mapa del juego)
CREATE OR REPLACE FUNCTION fn_regiones_geojson()
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(geom)::jsonb,
                'properties', jsonb_build_object(
                    'id_region', id_region, 'nombre', nombre, 'tipo', tipo)
            )
        ), '[]'::jsonb)
    )
    FROM region_mapa;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- MECANICAS DE PROXIMIDAD: botin solo a personajes dentro de
-- 50 unidades del punto de muerte del jefe.
-- ============================================================
-- Asistentes ELEGIBLES (confirmados y dentro del radio).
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
      AND ST_DWithin(i.posicion, r.punto_muerte_boss, p_radio)
    ORDER BY 3;
$$ LANGUAGE sql STABLE;

-- Asistentes EXCLUIDOS (confirmados pero fuera del radio).
CREATE OR REPLACE FUNCTION fn_excluidos_botin(p_id_raid integer, p_radio double precision DEFAULT 50)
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
      AND NOT ST_DWithin(i.posicion, r.punto_muerte_boss, p_radio)
    ORDER BY 3;
$$ LANGUAGE sql STABLE;

-- Posiciones de los asistentes -> GeoJSON (para pintar el encuentro)
-- ============================================================
-- Tanque lider de una raid: el TANQUE inscrito con mayor item level
-- ============================================================
CREATE OR REPLACE FUNCTION fn_tanque_lider(p_id_raid integer)
RETURNS TABLE(id_personaje integer, nombre_personaje varchar, item_level integer, region varchar) AS $$
    SELECT p.id_personaje, p.nombre_personaje, p.item_level,
           (SELECT rm.nombre FROM region_mapa rm WHERE ST_Contains(rm.geom, i.posicion) LIMIT 1)
    FROM inscripciones_raid i
    JOIN personaje p ON p.id_personaje = i.id_personaje
    WHERE i.id_raid = p_id_raid AND i.rol_en_raid = 'TANQUE'
    ORDER BY p.item_level DESC, i.id_inscripcion
    LIMIT 1;
$$ LANGUAGE sql STABLE;

CREATE OR REPLACE FUNCTION fn_encuentro_geojson(p_id_raid integer, p_radio double precision DEFAULT 50)
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(i.posicion)::jsonb,
                'properties', jsonb_build_object(
                    'id_personaje', p.id_personaje,
                    'nombre_personaje', p.nombre_personaje,
                    'rol', i.rol_en_raid,
                    'item_level', p.item_level,
                    'confirmado', i.confirmado,
                    'distancia_boss', round(ST_Distance(i.posicion, r.punto_muerte_boss)::numeric, 1),
                    'en_rango', ST_DWithin(i.posicion, r.punto_muerte_boss, p_radio),
                    'region', (SELECT rm.nombre FROM region_mapa rm
                               WHERE ST_Contains(rm.geom, i.posicion) LIMIT 1),
                    'es_tanque_lider', (p.id_personaje = (SELECT tl.id_personaje FROM fn_tanque_lider(p_id_raid) tl))
                )
            )
        ), '[]'::jsonb)
    )
    FROM inscripciones_raid i
    JOIN personaje p ON p.id_personaje = i.id_personaje
    JOIN raids r ON r.id_raid = i.id_raid
    WHERE i.id_raid = p_id_raid AND i.posicion IS NOT NULL;
$$ LANGUAGE sql STABLE;

-- SOBRESCRIBE sp_distribuir_botin: si la raid tiene punto de muerte del
-- jefe, el sorteo solo alcanza a los asistentes dentro del radio (50u).
-- Sin punto de boss, cae al comportamiento base (todos los confirmados).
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
        VALUES (r.id_personaje, 'BOTIN', 'Recibiste un item para canjear: estabas en rango del jefe.');
    END LOOP;
END;
$$;

-- ============================================================
-- FORMACION DE GRUPOS: Healers en la misma REGION que el Tanque lider
-- ============================================================
-- El "tanque lider" es el primer TANQUE inscrito en la raid. Su region se
-- determina por contencion (ST_Contains) de su posicion en un poligono de
-- region_mapa. Se listan los HEALERS de esa misma raid cuya posicion cae
-- dentro de la misma region.
CREATE OR REPLACE FUNCTION fn_healers_misma_region_que_tanque(p_id_raid integer)
RETURNS TABLE(id_personaje integer, nombre_personaje varchar, region varchar, tanque_lider varchar) AS $$
    WITH tanque AS (
        -- El TANQUE LIDER es el tanque inscrito con MAYOR item level
        SELECT p.nombre_personaje AS nombre, rm.nombre AS region
        FROM inscripciones_raid i
        JOIN personaje p ON p.id_personaje = i.id_personaje
        JOIN region_mapa rm ON ST_Contains(rm.geom, i.posicion)
        WHERE i.id_raid = p_id_raid AND i.rol_en_raid = 'TANQUE'
        ORDER BY p.item_level DESC, i.id_inscripcion
        LIMIT 1
    )
    SELECT p.id_personaje, p.nombre_personaje, rm.nombre, t.nombre
    FROM inscripciones_raid i
    JOIN personaje p ON p.id_personaje = i.id_personaje
    JOIN region_mapa rm ON ST_Contains(rm.geom, i.posicion)
    CROSS JOIN tanque t
    WHERE i.id_raid = p_id_raid
      AND i.rol_en_raid = 'HEALER'
      AND i.confirmado = TRUE
      AND rm.nombre = t.region;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- AUDITORIA TERRITORIAL: al transferir el mando se guarda la coordenada
-- del mundo virtual donde ocurrio (Sede de Poder).
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_auditar_liderazgo()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO auditoria_liderazgo (id_clan, id_lider_anterior, id_lider_nuevo, coordenadas)
    VALUES (OLD.id_clan, OLD.id_lider, NEW.id_lider, NEW.sede);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
-- (el trigger trg_auditoria_liderazgo del Lab 1 ya invoca esta funcion)

-- Mapa historico de "Sedes de Poder" -> GeoJSON (con nombres y fecha)
CREATE OR REPLACE FUNCTION fn_sedes_poder_geojson(p_id_clan integer)
RETURNS jsonb AS $$
    SELECT jsonb_build_object(
        'type', 'FeatureCollection',
        'features', COALESCE(jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(a.coordenadas)::jsonb,
                'properties', jsonb_build_object(
                    'id_auditoria', a.id_auditoria,
                    'lider_anterior', COALESCE(pa.nombre_personaje, 'Fundacion'),
                    'lider_nuevo', pn.nombre_personaje,
                    'fecha', to_char(a.fecha_transferencia, 'YYYY-MM-DD HH24:MI'),
                    'region', (SELECT rm.nombre FROM region_mapa rm
                               WHERE ST_Contains(rm.geom, a.coordenadas) LIMIT 1)
                )
            ) ORDER BY a.fecha_transferencia
        ), '[]'::jsonb)
    )
    FROM auditoria_liderazgo a
    LEFT JOIN personaje pa ON pa.id_personaje = a.id_lider_anterior
    LEFT JOIN personaje pn ON pn.id_personaje = a.id_lider_nuevo
    WHERE a.id_clan = p_id_clan AND a.coordenadas IS NOT NULL;
$$ LANGUAGE sql STABLE;



-- Punto de muerte del jefe de una raid (para dibujar el radio de botin)
CREATE OR REPLACE FUNCTION fn_boss_geojson(p_id_raid integer)
RETURNS jsonb AS $$
    SELECT COALESCE(
        jsonb_build_object(
            'type','Feature',
            'geometry', ST_AsGeoJSON(punto_muerte_boss)::jsonb,
            'properties', jsonb_build_object('id_raid', id_raid, 'nombre_raid', nombre_raid, 'radio', 50)
        ), 'null'::jsonb)
    FROM raids WHERE id_raid = p_id_raid AND punto_muerte_boss IS NOT NULL;
$$ LANGUAGE sql STABLE;
