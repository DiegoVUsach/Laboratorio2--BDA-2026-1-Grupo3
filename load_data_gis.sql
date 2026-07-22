-- ============================================================
-- LAB 2 - SEED DEL MUNDO VIRTUAL "AETHERMOOR"
-- Ejecutar despues de load_data.sql
-- ============================================================
-- Plano cartesiano de 300 x 200 metros (SRID 0). Las distancias del juego
-- se expresan en metros del mundo. El radio de botin del jefe es de 50 m.
-- El continente se divide en 9 regiones rectangulares que cubren todo el
-- mapa (3 columnas x 3 filas), sin espacios sin dueno.
-- ============================================================

-- 1. REGIONES DEL MAPA (cubren el mundo completo)
INSERT INTO region_mapa (nombre, tipo, geom) VALUES
-- Fila sur (y 0-67)
('Pantano de Murkmire','pantano',
  ST_GeomFromText('POLYGON((0 0,100 0,100 67,0 67,0 0))',0)),
('Llanuras de Ceniza','ceniza',
  ST_GeomFromText('POLYGON((100 0,200 0,200 67,100 67,100 0))',0)),
('Abismo Sombrio','abismo',
  ST_GeomFromText('POLYGON((200 0,300 0,300 67,200 67,200 0))',0)),
-- Fila central (y 67-133)
('Bosque de Elderwood','bosque',
  ST_GeomFromText('POLYGON((0 67,100 67,100 133,0 133,0 67))',0)),
('Ciudadela de Aurora','ciudad',
  ST_GeomFromText('POLYGON((100 67,200 67,200 133,100 133,100 67))',0)),
('Desierto de Zar''Kuun','desierto',
  ST_GeomFromText('POLYGON((200 67,300 67,300 133,200 133,200 67))',0)),
-- Fila norte (y 133-200)
('Picos Helados de Kaltharn','nieve',
  ST_GeomFromText('POLYGON((0 133,100 133,100 200,0 200,0 133))',0)),
('Estepas de Hierro','estepa',
  ST_GeomFromText('POLYGON((100 133,200 133,200 200,100 200,100 133))',0)),
('Islas del Alba','costa',
  ST_GeomFromText('POLYGON((200 133,300 133,300 200,200 200,200 133))',0));

-- 2. SEDES DE LOS CLANES
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(150,100),0) WHERE id_clan = 1; -- Ciudadela de Aurora
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint( 50, 33),0) WHERE id_clan = 2; -- Pantano de Murkmire
UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(250, 33),0) WHERE id_clan = 3; -- Abismo Sombrio

-- 3. POSICION DE CADA PERSONAJE EN EL MUNDO (alrededor de la sede del clan)
-- El radio varia entre 15 y 75 m, de modo que en una raid cercana a la sede
-- algunos miembros queden dentro del radio de botin y otros fuera.
UPDATE personaje p
SET ubicacion = ST_SetSRID(ST_MakePoint(
        GREATEST(2, LEAST(298, ST_X(c.sede) + (15 + (p.id_personaje % 5) * 15) * cos(p.id_personaje * 1.7))),
        GREATEST(2, LEAST(198, ST_Y(c.sede) + (15 + (p.id_personaje % 5) * 15) * sin(p.id_personaje * 1.3)))), 0)
FROM clanes c
WHERE p.id_clan = c.id_clan;
UPDATE personaje SET ubicacion = ST_SetSRID(ST_MakePoint(120,90),0) WHERE ubicacion IS NULL;

-- 4. UBICACION Y JEFE DE LAS RAIDS YA CREADAS
--    (todas tienen punto de muerte del jefe para poder mostrar el radio)
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(140,110),0) WHERE id_raid = 1; -- cerca de la sede del clan 1
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(165, 90),0) WHERE id_raid = 2; -- cerca de la sede del clan 1
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(155, 95),0) WHERE id_raid = 3; -- Ciudadela de Aurora
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint( 58, 42),0) WHERE id_raid = 4; -- cerca de la sede del clan 2
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(150, 30),0) WHERE id_raid = 5; -- Llanuras de Ceniza
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(242, 25),0) WHERE id_raid = 6; -- cerca de la sede del clan 3
UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(240, 95),0) WHERE id_raid = 7; -- Desierto de Zar'Kuun
UPDATE raids SET punto_muerte_boss = ubicacion WHERE punto_muerte_boss IS NULL AND ubicacion IS NOT NULL;

-- ============================================================
-- 5. ENCUENTROS ESPACIALES (uno por clan): posiciones elegidas a mano
--    para demostrar el reparto por proximidad (radio de 50 m).
-- ============================================================

-- ---------- CLAN 1: "Caida del Rey Liche" (Bosque de Elderwood) ----------
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado, ubicacion, punto_muerte_boss)
VALUES (1,'Caida del Rey Liche','2026-07-12 20:00:00',400,2,3,6,'PROGRAMADA',
        ST_SetSRID(ST_MakePoint(50,100),0), ST_SetSRID(ST_MakePoint(50,100),0));

INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado, posicion)
SELECT r.id_raid, x.idp, x.rol, TRUE, ST_SetSRID(ST_MakePoint(x.px,x.py),0)
FROM (SELECT id_raid FROM raids WHERE nombre_raid='Caida del Rey Liche') r,
     (VALUES
        ( 1,'TANQUE', 50.0,100.0),  -- Arthon  iLvl 845 -> TANQUE LIDER, a 0 m
        ( 9,'TANQUE', 65.0,110.0),  -- Theron  a 18 m
        ( 2,'HEALER', 40.0, 90.0),  -- Elyndra a 14 m  (Bosque de Elderwood)
        (12,'HEALER', 60.0, 85.0),  -- Nessa   a 18 m  (Bosque de Elderwood)
        ( 6,'HEALER',150.0, 33.0),  -- Mira    lejos    (Llanuras de Ceniza)
        ( 3,'DPS',    75.0,120.0),  -- Kaelen  a 32 m
        ( 4,'DPS',   150.0,100.0),  -- Sylara  a 100 m (fuera)
        (10,'DPS',    15.0, 55.0)   -- Isolde  a 57 m  (fuera)
     ) AS x(idp,rol,px,py);

-- ---------- CLAN 2: "El Devorador de Almas" (Pantano de Murkmire) ----------
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado, ubicacion, punto_muerte_boss)
VALUES (2,'El Devorador de Almas','2026-07-13 21:00:00',400,2,2,5,'PROGRAMADA',
        ST_SetSRID(ST_MakePoint(50,33),0), ST_SetSRID(ST_MakePoint(50,33),0));

INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado, posicion)
SELECT r.id_raid, x.idp, x.rol, TRUE, ST_SetSRID(ST_MakePoint(x.px,x.py),0)
FROM (SELECT id_raid FROM raids WHERE nombre_raid='El Devorador de Almas') r,
     (VALUES
        (15,'TANQUE', 50.0, 33.0),  -- Draven iLvl 820 -> TANQUE LIDER, a 0 m
        (22,'TANQUE', 40.0, 43.0),  -- Osric  a 14 m
        (16,'HEALER', 60.0, 25.0),  -- Selene a 13 m  (Pantano de Murkmire)
        (18,'HEALER',150.0, 33.0),  -- Ashka  lejos    (Llanuras de Ceniza)
        (17,'DPS',    65.0, 48.0),  -- Korrin a 21 m
        (21,'DPS',   250.0, 33.0),  -- Petra  lejos    (fuera)
        (14,'DPS',     5.0,  5.0)   -- Nyx    a 53 m   (fuera)
     ) AS x(idp,rol,px,py);

-- ---------- CLAN 3: "Heraldo del Vacio" (Abismo Sombrio) ----------
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado, ubicacion, punto_muerte_boss)
VALUES (3,'Heraldo del Vacio','2026-07-14 21:00:00',400,2,2,5,'PROGRAMADA',
        ST_SetSRID(ST_MakePoint(250,33),0), ST_SetSRID(ST_MakePoint(250,33),0));

INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado, posicion)
SELECT r.id_raid, x.idp, x.rol, TRUE, ST_SetSRID(ST_MakePoint(x.px,x.py),0)
FROM (SELECT id_raid FROM raids WHERE nombre_raid='Heraldo del Vacio') r,
     (VALUES
        (31,'TANQUE',258.0, 43.0),  -- Rurik iLvl 830 -> TANQUE LIDER, a 13 m
        (25,'TANQUE',250.0, 33.0),  -- Grimm iLvl 780, a 0 m
        (26,'HEALER',240.0, 25.0),  -- Velka a 13 m  (Abismo Sombrio)
        (30,'HEALER',262.0, 20.0),  -- Kessa a 18 m  (Abismo Sombrio)
        (32,'HEALER',150.0,100.0),  -- Nyra  lejos    (Ciudadela de Aurora)
        (24,'DPS',   260.0, 48.0),  -- Zaira a 18 m
        (28,'DPS',   150.0, 33.0),  -- Sable a 100 m  (fuera)
        (27,'DPS',   205.0,  5.0)   -- Torvin a 53 m  (fuera)
     ) AS x(idp,rol,px,py);

-- ============================================================
-- 6. POSICION PARA EL RESTO DE LAS INSCRIPCIONES
--    Se reparten en anillos de 12, 26, 40, 54 y 68 m alrededor del jefe, de
--    modo que en toda raid queden asistentes dentro y fuera del radio de 50 m.
-- ============================================================
-- (a) Raids que se cerraran mas abajo (3, 5 y 7): posiciones historicas del
--     encuentro, repartidas en anillos alrededor del jefe.
UPDATE inscripciones_raid i
SET posicion = ST_SetSRID(ST_MakePoint(
        GREATEST(2, LEAST(298, ST_X(r.punto_muerte_boss) + (12 + (i.id_inscripcion % 5) * 14) * cos(i.id_inscripcion * 1.1))),
        GREATEST(2, LEAST(198, ST_Y(r.punto_muerte_boss) + (12 + (i.id_inscripcion % 5) * 14) * sin(i.id_inscripcion * 1.4)))), 0)
FROM raids r
WHERE i.id_raid = r.id_raid
  AND i.posicion IS NULL
  AND r.id_raid IN (3, 5, 7);

-- (b) Raids que quedan PROGRAMADAS: el jugador figura donde esta ahora en el
--     mundo, para que el mapa de raids y el detalle del encuentro coincidan.
UPDATE inscripciones_raid i
SET posicion = p.ubicacion
FROM raids r, personaje p
WHERE i.id_raid = r.id_raid
  AND p.id_personaje = i.id_personaje
  AND i.posicion IS NULL
  AND r.estado = 'PROGRAMADA'
  AND p.ubicacion IS NOT NULL;

-- (c) Cualquier inscripcion restante: anillo alrededor del jefe.
UPDATE inscripciones_raid i
SET posicion = ST_SetSRID(ST_MakePoint(
        GREATEST(2, LEAST(298, ST_X(r.punto_muerte_boss) + (12 + (i.id_inscripcion % 5) * 14) * cos(i.id_inscripcion * 1.1))),
        GREATEST(2, LEAST(198, ST_Y(r.punto_muerte_boss) + (12 + (i.id_inscripcion % 5) * 14) * sin(i.id_inscripcion * 1.4)))), 0)
FROM raids r
WHERE i.id_raid = r.id_raid
  AND i.posicion IS NULL
  AND r.punto_muerte_boss IS NOT NULL;

-- ============================================================
-- 7. FINALIZAR LAS RAIDS PASADAS (ya con posiciones registradas)
--    El reparto del botin aplica la mecanica de proximidad de 50 m.
-- ============================================================
CALL sp_finalizar_raid(3);  -- Asalto a la Ciudadela   (clan 1)
CALL sp_finalizar_raid(5);  -- Cripta de Ceniza        (clan 2)
CALL sp_finalizar_raid(7);  -- Fauces del Abismo       (clan 3)

DO $$
DECLARE v INTEGER; n TEXT;
BEGIN
    FOREACH n IN ARRAY ARRAY['Caida del Rey Liche','El Devorador de Almas','Heraldo del Vacio'] LOOP
        SELECT id_raid INTO v FROM raids WHERE nombre_raid = n;
        CALL sp_finalizar_raid(v);
    END LOOP;
END $$;

-- 8. CANJE DEMO: algunos jugadores canjean un item que pueden pagar
DO $$
DECLARE v INTEGER; p INTEGER;
BEGIN
    FOREACH p IN ARRAY ARRAY[1,13,23,2,16,31] LOOP
        SELECT bp.id_pool INTO v
        FROM botin_pool bp
        JOIN item it ON bp.id_item = it.id_item
        JOIN personaje pe ON pe.id_personaje = bp.id_personaje
        WHERE bp.id_personaje = p AND bp.canjeado = FALSE
          AND it.costo_dkp <= pe.puntos_dkp_actuales
        ORDER BY bp.id_pool LIMIT 1;
        IF v IS NOT NULL THEN CALL sp_canjear_item(v, p); END IF;
        v := NULL;
    END LOOP;
END $$;

-- ============================================================
-- 9. AUDITORIA TERRITORIAL: mapa historico de "Sedes de Poder"
-- ============================================================
INSERT INTO auditoria_liderazgo (id_clan, id_lider_anterior, id_lider_nuevo, coordenadas, fecha_transferencia) VALUES
-- Clan 1: nace en el Bosque y asciende a la Ciudadela
(1, NULL,  1, ST_SetSRID(ST_MakePoint( 40, 95),0), '2026-02-11 12:00:00'),
(1,  1,    9, ST_SetSRID(ST_MakePoint(120,110),0), '2026-04-03 18:30:00'),
(1,  9,    1, ST_SetSRID(ST_MakePoint(150,100),0), '2026-06-21 20:15:00'),
-- Clan 2: del Pantano a los Picos Helados y de vuelta
(2, NULL, 13, ST_SetSRID(ST_MakePoint( 30, 20),0), '2026-03-02 10:00:00'),
(2, 13,   15, ST_SetSRID(ST_MakePoint( 55,160),0), '2026-05-14 22:00:00'),
(2, 15,   13, ST_SetSRID(ST_MakePoint( 50, 33),0), '2026-07-01 19:45:00'),
-- Clan 3: del Desierto al Abismo
(3, NULL, 23, ST_SetSRID(ST_MakePoint(245, 90),0), '2026-03-19 09:30:00'),
(3, 23,   25, ST_SetSRID(ST_MakePoint(270, 55),0), '2026-05-27 21:10:00'),
(3, 25,   23, ST_SetSRID(ST_MakePoint(250, 33),0), '2026-07-04 23:00:00');

-- 10. Refrescar la vista materializada del mapa de calor
SELECT refrescar_heatmap_clanes();
