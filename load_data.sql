-- ============================================================
-- DATOS DE PRUEBA v4 - Grupo 3: Gestor de Clanes y Raids
-- Poblado masivo: 3 clanes con plantilla completa (tanques, healers,
-- dps), catalogo de 20 items, 10 raids y varias ya completadas para
-- alimentar el ranking. El mundo virtual y las posiciones espaciales
-- se cargan en load_data_gis.sql.
-- Password de TODOS los usuarios: 123456
-- ============================================================

-- 1. USUARIOS (admin + 33 jugadores)
INSERT INTO usuario (nombre_usuario, password, rol) VALUES
('admin','$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2','ADMIN');
INSERT INTO usuario (nombre_usuario, password, rol)
SELECT 'jugador'||g, '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'
FROM generate_series(1,33) g;

-- 2. CLANES
INSERT INTO clanes (nombre_clan) VALUES
('Los Heraldos de Aurora'),   -- 1  Luz     - Ciudadela de Aurora
('Sombras del Ocaso'),        -- 2  Gris    - Pantano de Murkmire
('Culto del Abismo');         -- 3  Abismo  - Abismo Sombrio

-- 3. PERSONAJES (34). item_level lo calcula el trigger al equipar.
INSERT INTO personaje (id_usuario, id_clan, nombre_personaje, clase, faccion, rol_clan, nivel, puntos_dkp_actuales) VALUES
-- ---------- CLAN 1: Los Heraldos de Aurora (Luz) ----------
( 1, 1, 'Arthon',  'Paladin',  'Los Primordiales de la Luz','Guild Master',60,1500),
( 2, 1, 'Elyndra', 'Sacerdote','Los Primordiales de la Luz','Raider',      58, 980),
( 3, 1, 'Kaelen',  'Mago',     'Los Primordiales de la Luz','Raider',      59, 910),
( 4, 1, 'Sylara',  'Cazador',  'Los Primordiales de la Luz','Raider',      57, 860),
( 5, 1, 'Bran',    'Guerrero', 'Los Primordiales de la Luz','Raider',      58, 940),
( 6, 1, 'Mira',    'Chaman',   'Los Primordiales de la Luz','Raider',      55, 640),
( 7, 1, 'Dorn',    'Guerrero', 'Los Primordiales de la Luz','Member',      45, 320),
( 8, 1, 'Lira',    'Sacerdote','Los Primordiales de la Luz','Raider',      50, 480),
( 9, 1, 'Theron',  'Paladin',  'Los Primordiales de la Luz','Raider',      60,1120),
(10, 1, 'Isolde',  'Mago',     'Los Primordiales de la Luz','Raider',      59, 890),
(11, 1, 'Gareth',  'Picaro',   'Los Primordiales de la Luz','Member',      52, 560),
(12, 1, 'Nessa',   'Chaman',   'Los Primordiales de la Luz','Raider',      57, 830),
-- ---------- CLAN 2: Sombras del Ocaso (Gris) ----------
(13, 2, 'Vorlok',  'Brujo',    'Los Hijos del Gris','Guild Master',60,1340),
(14, 2, 'Nyx',     'Picaro',   'Los Hijos del Gris','Raider',      54, 620),
(15, 2, 'Draven',  'Guerrero', 'Los Hijos del Gris','Raider',      60,1180),
(16, 2, 'Selene',  'Sacerdote','Los Hijos del Gris','Raider',      58, 900),
(17, 2, 'Korrin',  'Cazador',  'Los Hijos del Gris','Raider',      58, 870),
(18, 2, 'Ashka',   'Chaman',   'Los Hijos del Gris','Raider',      57, 810),
(19, 2, 'Ryn',     'Picaro',   'Los Hijos del Gris','Member',      44, 260),
(20, 2, 'Halvar',  'Guerrero', 'Los Hijos del Gris','Member',      53, 540),
(21, 2, 'Petra',   'Mago',     'Los Hijos del Gris','Raider',      58, 850),
(22, 2, 'Osric',   'Paladin',  'Los Hijos del Gris','Raider',      59,1040),
-- ---------- CLAN 3: Culto del Abismo (Abismo) ----------
(23, 3, 'Malketh', 'Brujo',    'Los Marcados por el Abismo','Guild Master',60,1420),
(24, 3, 'Zaira',   'Mago',     'Los Marcados por el Abismo','Raider',      58, 880),
(25, 3, 'Grimm',   'Guerrero', 'Los Marcados por el Abismo','Raider',      59,1060),
(26, 3, 'Velka',   'Sacerdote','Los Marcados por el Abismo','Raider',      58, 920),
(27, 3, 'Torvin',  'Cazador',  'Los Marcados por el Abismo','Raider',      56, 780),
(28, 3, 'Sable',   'Picaro',   'Los Marcados por el Abismo','Raider',      55, 700),
(29, 3, 'Umbra',   'Brujo',    'Los Marcados por el Abismo','Member',      43, 240),
(30, 3, 'Kessa',   'Chaman',   'Los Marcados por el Abismo','Raider',      57, 830),
(31, 3, 'Rurik',   'Paladin',  'Los Marcados por el Abismo','Raider',      60,1150),
(32, 3, 'Nyra',    'Sacerdote','Los Marcados por el Abismo','Raider',      51, 500),
-- ---------- SIN CLAN (para probar fundar / unirse) ----------
(33, NULL, 'Aeliana','Cazador','Los Primordiales de la Luz','Member',20,60),
(34, NULL, 'Kodrun', 'Guerrero','Los Hijos del Gris',       'Member',18,40);

UPDATE clanes SET id_lider = 1  WHERE id_clan = 1;
UPDATE clanes SET id_lider = 13 WHERE id_clan = 2;
UPDATE clanes SET id_lider = 23 WHERE id_clan = 3;

-- 4. CATALOGO DE ITEMS (20)
INSERT INTO item (nombre_item, rareza, tipo, nivel, costo_dkp) VALUES
('Agonia de Escarcha','Legendario','ARMA',280,500),        -- 1
('Filo de Tormenta','Epico','ARMA',260,350),               -- 2
('Daga del Vacio','Raro','ARMA',230,180),                  -- 3
('Baculo del Arcano','Epico','ARMA',270,400),              -- 4
('Hacha de Lenador','Comun','ARMA',150,40),                -- 5
('Pechera de Lordaeron','Epico','ARMADURA',260,300),       -- 6
('Tunica de Telar Arcano','Raro','ARMADURA',240,150),      -- 7
('Coraza del Berserker','Legendario','ARMADURA',290,550),  -- 8
('Cota de Mallas Oxidada','Comun','ARMADURA',160,30),      -- 9
('Vestiduras de las Sombras','Epico','ARMADURA',250,280),  -- 10
('Anillo del Destino','Epico','ACCESORIO',250,300),        -- 11
('Capa de las Sombras','Raro','ACCESORIO',235,120),        -- 12
('Amuleto de Fuego Solar','Legendario','ACCESORIO',275,480),-- 13
('Trinket de Novato','Comun','ACCESORIO',140,25),          -- 14
('Pendiente del Oraculo','Epico','ACCESORIO',255,320),     -- 15
('Martillo del Alba','Epico','ARMA',265,380),              -- 16
('Arco de Vientos','Raro','ARMA',245,200),                 -- 17
('Grebas de Obsidiana','Epico','ARMADURA',270,420),        -- 18
('Yelmo del Vigia','Raro','ARMADURA',230,140),             -- 19
('Sello del Abismo','Legendario','ACCESORIO',265,460);     -- 20

-- 5. INVENTARIOS: (armadura, arma, accesorio) -> item_level = suma
-- El trigger trg_crear_inventario_personaje ya creo una fila vacia por
-- personaje; aqui solo se define que lleva equipado cada uno.
UPDATE inventario SET armadura_equipado = v.arm, arma_equipado = v.arma, accesorio_equipado = v.acc
FROM (VALUES
( 1, 8, 1,13),( 2,10, 4,15),( 3, 7, 4,11),( 4, 6, 2,12),( 5, 6, 1,11),( 6, 7, 3,14),
( 7, 9, 5,14),( 8, 9, 5,12),( 9,18,16,13),(10, 7, 4,20),(11,19,17,12),(12,10,16,15),
(13,10, 4,11),(14, 7, 3,12),(15, 8, 1,11),(16,10,16,15),(17, 6,17,13),(18, 7, 4,20),
(19, 9, 5,14),(20,19, 2,12),(21, 7, 4,11),(22,18,16,20),
(23, 8, 1,13),(24, 7, 4,15),(25,18, 2,11),(26,10,16,20),(27, 6,17,12),(28, 7, 3,12),
(29, 9, 5,14),(30,10, 4,15),(31, 8,16,13),(32,19,17,20),
(33, 9, 5,14),(34, 9, 5,14)
) AS v(pj, arm, arma, acc)
WHERE inventario.id_personaje = v.pj;

-- Items sueltos en la bolsa (ademas de lo equipado)
-- (el trigger trg_equipado_en_bolsa ya deja lo equipado en la bolsa)
INSERT INTO inventario_item (id_inventario, id_item)
SELECT i.id_inventario, it.id_item
FROM inventario i
CROSS JOIN LATERAL (SELECT id_item FROM item ORDER BY random() LIMIT 3) it
ON CONFLICT (id_inventario, id_item) DO NOTHING;

-- 6. RAIDS (las espaciales se crean en load_data_gis.sql)
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado) VALUES
-- Clan 1
(1,'Fortaleza de Elderwood','2026-07-28 20:00:00',600,2,3,6,'PROGRAMADA'), -- 1
(1,'Cavernas de Murkmire',  '2026-08-02 19:00:00',700,2,2,6,'PROGRAMADA'), -- 2
(1,'Asalto a la Ciudadela', '2026-07-05 18:00:00',500,2,3,6,'PROGRAMADA'), -- 3 -> se completa
-- Clan 2
(2,'Guarida Sombria',       '2026-07-29 21:00:00',600,2,2,5,'PROGRAMADA'), -- 4
(2,'Cripta de Ceniza',      '2026-07-06 20:00:00',500,2,2,5,'PROGRAMADA'), -- 5 -> se completa
-- Clan 3
(3,'Ritual del Vacio',      '2026-07-30 21:00:00',600,2,2,5,'PROGRAMADA'), -- 6
(3,'Fauces del Abismo',     '2026-07-07 20:00:00',500,2,2,5,'PROGRAMADA'); -- 7 -> se completa

-- 7. INSCRIPCIONES (solo miembros del mismo clan; iLvl valido)
-- Clan 1 / Raid 1 (min 600)
INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado) VALUES
(1, 1,'TANQUE',TRUE),(1, 9,'TANQUE',TRUE),(1, 2,'HEALER',TRUE),(1,12,'HEALER',TRUE),
(1, 3,'DPS',TRUE),(1, 4,'DPS',TRUE),
-- Clan 1 / Raid 2 (min 700)
(2, 1,'TANQUE',TRUE),(2, 5,'TANQUE',TRUE),(2, 2,'HEALER',TRUE),(2,12,'HEALER',FALSE),
(2, 3,'DPS',TRUE),(2,10,'DPS',TRUE),
-- Clan 1 / Raid 3 (min 500) -> se completa
(3, 1,'TANQUE',TRUE),(3, 5,'TANQUE',TRUE),(3, 2,'HEALER',TRUE),(3, 8,'HEALER',TRUE),
(3, 3,'DPS',TRUE),(3, 4,'DPS',TRUE),(3,12,'HEALER',FALSE),
-- Clan 2 / Raid 4 (min 600)
(4,15,'TANQUE',TRUE),(4,22,'TANQUE',TRUE),(4,16,'HEALER',TRUE),(4,18,'HEALER',TRUE),
(4,17,'DPS',TRUE),
-- Clan 2 / Raid 5 (min 500) -> se completa
(5,15,'TANQUE',TRUE),(5,22,'TANQUE',TRUE),(5,16,'HEALER',TRUE),(5,18,'HEALER',FALSE),
(5,17,'DPS',TRUE),(5,21,'DPS',TRUE),(5,14,'DPS',TRUE),
-- Clan 3 / Raid 6 (min 600)
(6,25,'TANQUE',TRUE),(6,31,'TANQUE',TRUE),(6,26,'HEALER',TRUE),(6,30,'HEALER',TRUE),
(6,24,'DPS',TRUE),
-- Clan 3 / Raid 7 (min 500) -> se completa
(7,25,'TANQUE',TRUE),(7,31,'TANQUE',TRUE),(7,26,'HEALER',TRUE),(7,30,'HEALER',TRUE),
(7,24,'DPS',TRUE),(7,28,'DPS',TRUE),(7,32,'HEALER',FALSE),(7,27,'DPS',FALSE);

-- 8. INVITACION MASIVA (SP2): el GM invita a los Raiders de su clan.
--    Los Members (Dorn, Gareth, Ryn, Halvar, Umbra) no son invitados.
CALL sp_invitacion_masiva_raiders(1, 1);
CALL sp_invitacion_masiva_raiders(4, 2);
CALL sp_invitacion_masiva_raiders(6, 3);

SELECT refrescar_ranking_clan();
