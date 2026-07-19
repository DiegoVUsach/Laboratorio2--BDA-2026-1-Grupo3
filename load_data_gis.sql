-- ============================================================
-- LAB 2 - SEED GEOESPACIAL - Grupo 3. Ejecutar DESPUES de load_data.sql
-- ============================================================
-- Sedes de los clanes: real (GPS, Santiago) y virtual (mundo del juego)
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(-70.6693,-33.4489),4326), sede_virtual = ST_SetSRID(ST_MakePoint(50,50),0)  WHERE id_clan=1;
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(-70.6100,-33.4200),4326), sede_virtual = ST_SetSRID(ST_MakePoint(150,50),0) WHERE id_clan=2;
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(-70.7050,-33.5100),4326), sede_virtual = ST_SetSRID(ST_MakePoint(50,150),0) WHERE id_clan=3;

-- Regiones del mundo virtual (poligonos)
INSERT INTO region_mapa (nombre, geom) VALUES
('Bosque del Norte', ST_GeomFromText('POLYGON((0 0,100 0,100 100,0 100,0 0))',0)),
('Pantano del Sur',  ST_GeomFromText('POLYGON((100 0,200 0,200 100,100 100,100 0))',0)),
('Ciudadela',        ST_GeomFromText('POLYGON((0 100,100 100,100 200,0 200,0 100))',0));

-- Ubicacion GPS de las raids existentes
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(-70.66,-33.45),4326) WHERE id_clan=1;
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(-70.61,-33.42),4326) WHERE id_clan=2;
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(-70.70,-33.51),4326) WHERE id_clan=3;

-- Nueva raid con componente espacial completo (clan 1). Boss muere en (50,50).
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado, ubicacion, punto_muerte_boss)
VALUES (1,'Guarida de Onyxia','2026-05-05 20:00:00',400,1,2,7,'PROGRAMADA',
        ST_SetSRID(ST_MakePoint(-70.65,-33.44),4326), ST_SetSRID(ST_MakePoint(50,50),0));

-- Asistentes con posicion en el encuentro (dentro/fuera del radio 50 del boss)
INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado, posicion) VALUES
((SELECT max(id_raid) FROM raids),1,'TANQUE',TRUE, ST_SetSRID(ST_MakePoint(50,50),0)),   -- en el boss (Bosque)
((SELECT max(id_raid) FROM raids),6,'DPS',   TRUE, ST_SetSRID(ST_MakePoint(60,55),0)),   -- dentro
((SELECT max(id_raid) FROM raids),5,'HEALER',TRUE, ST_SetSRID(ST_MakePoint(55,45),0)),   -- dentro (Bosque, misma region que tanque)
((SELECT max(id_raid) FROM raids),4,'DPS',   TRUE, ST_SetSRID(ST_MakePoint(95,95),0));   -- fuera (~63 unidades)

-- Finalizar la raid espacial con un drop
DO $$ DECLARE v INTEGER; BEGIN
  SELECT max(id_raid) INTO v FROM raids;
  CALL sp_finalizar_raid(v);  -- botin al azar a asistentes en rango del boss
END $$;

SELECT refrescar_heatmap_clanes();

-- Sedes de Poder historicas (auditoria territorial) para el mapa del clan 1
INSERT INTO auditoria_liderazgo (id_clan, id_lider_anterior, id_lider_nuevo, coordenadas, fecha_transferencia) VALUES
(1, NULL, 1, ST_SetSRID(ST_MakePoint(50, 50), 0), '2026-04-01 12:00:00'),
(1, 1, 2,    ST_SetSRID(ST_MakePoint(58, 44), 0), '2026-04-20 15:30:00'),
(1, 2, 1,    ST_SetSRID(ST_MakePoint(47, 55), 0), '2026-05-02 19:00:00');
