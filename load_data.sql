-- ============================================================
-- DATOS DE PRUEBA (Seeders) v2 - Grupo 3: Clanes y Raids
-- ============================================================
-- Modelo MMORPG:
--   * item_level = SUMA de los 3 items equipados
--   * cada raid pertenece a un clan; solo sus miembros participan
--   * el botin dropea al finalizar la raid y se reparte entre asistentes
--   * notificaciones de invitacion y botin
-- ============================================================

-- ============================================================
-- 1. USUARIOS (password de todos: '123456' hasheada con BCrypt)
-- ============================================================
INSERT INTO usuario (nombre_usuario, password, rol) VALUES
('admin',    '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'ADMIN'),
('jugador1', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador2', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador3', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador4', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador5', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador6', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER'),
('jugador7', '$2a$10$sryR9keWKkegImZmgjLz4.xs1UyF4Z8dzbqVaSzlea2D7UaRJ50b2', 'USER');

-- ============================================================
-- 2. CLANES (uno por faccion)
-- ============================================================
INSERT INTO clanes (nombre_clan) VALUES
('Los Heraldos de Azeroth'),   -- id 1, faccion Los Primordiales de la Luz
('Sombras del Crepusculo'),    -- id 2, faccion Los Hijos del Gris
('Legion del Abismo Eterno');  -- id 3, faccion Los Marcados por el Abismo

-- ============================================================
-- 3. PERSONAJES (item_level lo calcula el trigger al equipar)
-- ============================================================
INSERT INTO personaje (id_usuario, id_clan, nombre_personaje, clase, faccion, rol_clan, nivel, puntos_dkp_actuales) VALUES
(1, 1, 'ArthasPvP',      'Paladin',   'Los Primordiales de la Luz', 'Guild Master', 60, 1200), -- 1
(2, 1, 'JainaFrost',     'Mago',      'Los Primordiales de la Luz', 'Raider',       58,  850), -- 2
(2, 1, 'ThrallShaman',   'Chaman',    'Los Primordiales de la Luz', 'Member',       45,  400), -- 3
(3, 1, 'SylvanasArcher', 'Cazador',   'Los Primordiales de la Luz', 'Raider',       55,  780), -- 4
(5, 1, 'UtherSanador',   'Sacerdote', 'Los Primordiales de la Luz', 'Raider',       57,  720), -- 5
(6, 1, 'TiraelGuardia',  'Guerrero',  'Los Primordiales de la Luz', 'Raider',       53,  650), -- 6
(4, 2, 'VoljinShadow',   'Brujo',     'Los Hijos del Gris', 'Guild Master', 60, 900), -- 7
(4, 2, 'GarroshWarrior', 'Guerrero',  'Los Hijos del Gris', 'Raider',       56, 550), -- 8
(7, 2, 'MedivhArcano',   'Mago',      'Los Hijos del Gris', 'Raider',       59, 810), -- 9
(7, 2, 'KhadgarSabio',   'Sacerdote', 'Los Hijos del Gris', 'Member',       48, 300), -- 10
(8, 3, 'IllidanFuria',   'Picaro',    'Los Marcados por el Abismo', 'Guild Master', 60, 1100), -- 11
(8, 3, 'GuldanOscuro',   'Brujo',     'Los Marcados por el Abismo', 'Raider',       54,  620), -- 12
(6, 3, 'MalfurionDruid', 'Chaman',    'Los Marcados por el Abismo', 'Raider',       56,  690), -- 13
(5, NULL, 'RoninErrante','Cazador',   'Los Hijos del Gris',          'Member',       30, 100), -- 14 (sin clan)
(3, NULL, 'NoviceHero',  'Guerrero',  'Los Primordiales de la Luz',  'Member',       10,  50); -- 15 (sin clan)

-- Asignar lideres (dispara la auditoria de liderazgo)
UPDATE clanes SET id_lider = 1  WHERE id_clan = 1;
UPDATE clanes SET id_lider = 7  WHERE id_clan = 2;
UPDATE clanes SET id_lider = 11 WHERE id_clan = 3;

-- ============================================================
-- 4. ITEMS
-- ============================================================
INSERT INTO item (nombre_item, rareza, tipo, nivel, costo_dkp) VALUES
('Agonia de Escarcha','Legendario','ARMA',280,500),      -- 1
('Filo de Tormenta','Epico','ARMA',260,350),             -- 2
('Daga del Vacio','Raro','ARMA',230,180),                -- 3
('Baculo del Arcano','Epico','ARMA',270,400),            -- 4
('Hacha de Lenador','Comun','ARMA',150,40),              -- 5
('Pechera de Lordaeron','Epico','ARMADURA',260,300),     -- 6
('Tunica de Telar Arcano','Raro','ARMADURA',240,150),    -- 7
('Coraza del Berserker','Legendario','ARMADURA',290,550),-- 8
('Cota de Mallas Oxidada','Comun','ARMADURA',160,30),    -- 9
('Vestiduras de las Sombras','Epico','ARMADURA',250,280),-- 10
('Anillo del Destino','Epico','ACCESORIO',250,300),      -- 11
('Capa de las Sombras','Raro','ACCESORIO',235,120),      -- 12
('Amuleto de Fuego Solar','Legendario','ACCESORIO',275,480), -- 13
('Trinket de Novato','Comun','ACCESORIO',140,25),        -- 14
('Pendiente del Oraculo','Epico','ACCESORIO',255,320);   -- 15

-- ============================================================
-- 5. INVENTARIOS Y EQUIPAMIENTO
-- ============================================================
-- Al equipar, el trigger recalcula item_level = SUMA de los 3 slots.
-- iLvl resultante: Arthas 845, Uther 775, Jaina 760, Sylvanas 755,
-- Tirael 610, Thrall 450 | Medivh 825, Voljin 780, Garrosh 485,
-- Khadgar 450 | Illidan 845, Malfurion 775, Guldan 705 | Ronin 450, Novice 150.
INSERT INTO inventario (id_personaje, armadura_equipado, arma_equipado, accesorio_equipado) VALUES
(1, 8,1,13),(2, 7,4,11),(3, 9,5,14),(4, 6,2,12),(5, 10,4,15),(6, 7,3,14),
(7, 6,4,11),(8, 10,NULL,12),(9, 8,1,15),(10, 9,5,14),
(11, 8,1,13),(12, 7,3,12),(13, 6,2,15),(14, 9,5,14),(15, NULL,5,NULL);

-- Items sueltos en la bolsa (ademas de los equipados)
INSERT INTO inventario_item (id_inventario, id_item) VALUES
(1,8),(1,1),(1,13),(1,6),(1,3),
(2,7),(2,4),(2,11),(2,12),
(3,9),(3,5),(3,14),
(4,6),(4,2),(4,12),(4,15),
(5,10),(5,4),(5,15),
(6,7),(6,3),(6,14),
(7,6),(7,4),(7,11),
(8,10),(8,12),
(9,8),(9,1),(9,15),(9,7),
(10,9),(10,5),(10,14),
(11,8),(11,1),(11,13),(11,2),(11,11),
(12,7),(12,3),(12,12),
(13,6),(13,2),(13,15),
(14,9),(14,5),(14,14),
(15,5);

-- ============================================================
-- 6. RAIDS (cada una pertenece a un clan)
-- ============================================================
INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps, estado) VALUES
(1,'Ciudadela de la Corona de Hielo 25H','2026-05-10 20:00:00',700,2,5,18,'PROGRAMADA'), -- 1
(1,'Ulduar 10 Normal',                  '2026-05-12 19:00:00',600,2,3, 5,'PROGRAMADA'), -- 2 (se completara)
(2,'Naxxramas 25 Heroico',              '2026-05-08 21:00:00',700,2,6,17,'PROGRAMADA'), -- 3 (se completara)
(3,'Templo Oscuro 10H',                 '2026-05-15 20:30:00',700,2,4,14,'PROGRAMADA'), -- 4
(1,'Cavernas del Tiempo 10N',           '2026-05-06 18:00:00',400,1,2, 7,'PROGRAMADA'), -- 5 (se completara)
(1,'Foso de Osseria 10N',              '2026-05-20 19:30:00',600,2,3,10,'PROGRAMADA'); -- 6 (demo invitacion masiva)

-- ============================================================
-- 7. INSCRIPCIONES (dentro del clan de la raid, con iLvl suficiente)
-- ============================================================
-- confirmado=TRUE  -> asistira (auto-inscripcion o invitacion aceptada)
-- confirmado=FALSE -> invitado sin aceptar (si la raid termina asi, es ausencia)
INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado) VALUES
(1,1,'TANQUE',TRUE),(1,2,'DPS',TRUE),(1,4,'DPS',TRUE),(1,5,'HEALER',FALSE),
(2,1,'TANQUE',TRUE),(2,6,'DPS',TRUE),(2,4,'DPS',TRUE),(2,5,'HEALER',TRUE),
(3,9,'DPS',TRUE),(3,7,'DPS',FALSE),
(4,11,'TANQUE',TRUE),(4,13,'HEALER',TRUE),(4,12,'DPS',FALSE),
(5,3,'HEALER',TRUE),(5,6,'DPS',TRUE),(5,1,'TANQUE',TRUE);

-- ============================================================
-- 8. FINALIZAR RAIDS PASADAS (marca COMPLETADA + registra drops + refresca)
-- ============================================================
CALL sp_finalizar_raid(2);   -- al azar del catalogo a cada asistente confirmado
CALL sp_finalizar_raid(3);
CALL sp_finalizar_raid(5);

-- ============================================================
-- 9. CANJE DE BOTIN (pool -> inventario)
-- ============================================================
-- Al finalizar (paso 8), a cada asistente confirmado se le asigno un item
-- al azar en su pool de canje. Aqui demostramos que algunos canjean.
DO $$
DECLARE v INTEGER;
BEGIN
    -- Arthas canjea un item de su pool que pueda pagar con su DKP
    SELECT bp.id_pool INTO v
    FROM botin_pool bp JOIN item it ON bp.id_item = it.id_item
    JOIN personaje p ON p.id_personaje = bp.id_personaje
    WHERE bp.id_personaje = 1 AND bp.canjeado = FALSE AND it.costo_dkp <= p.puntos_dkp_actuales
    ORDER BY bp.id_pool LIMIT 1;
    IF v IS NOT NULL THEN CALL sp_canjear_item(v, 1); END IF;

    -- Medivh igual
    SELECT bp.id_pool INTO v
    FROM botin_pool bp JOIN item it ON bp.id_item = it.id_item
    JOIN personaje p ON p.id_personaje = bp.id_personaje
    WHERE bp.id_personaje = 9 AND bp.canjeado = FALSE AND it.costo_dkp <= p.puntos_dkp_actuales
    ORDER BY bp.id_pool LIMIT 1;
    IF v IS NOT NULL THEN CALL sp_canjear_item(v, 9); END IF;
    -- El resto queda en el pool de cada jugador, pendiente de canjear.
END $$;

-- ============================================================
-- 10. DEMO INVITACION MASIVA (SP2): invitar Raiders del clan 1 a la raid 6
-- ============================================================
-- Crea inscripciones confirmado=FALSE + una notificacion por cada Raider.
CALL sp_invitacion_masiva_raiders(6, 1);

-- ============================================================
-- 11. REFRESCAR VISTA MATERIALIZADA
-- ============================================================
SELECT refrescar_ranking_clan();
