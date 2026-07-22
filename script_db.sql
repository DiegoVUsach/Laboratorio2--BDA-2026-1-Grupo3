-- ============================================================
-- SCRIPT DE BASE DE DATOS v2 - Grupo 3: Gestor de Clanes y Raids
-- Taller de Base de Datos - USACH 2026-1
-- Replanteamiento conceptual (comportamiento tipo MMORPG):
--   * Cualquier jugador sin clan puede FUNDAR un clan (queda Guild Master)
--   * Unirse / salir / disolver clan como operaciones atomicas
--   * Item Level = SUMA de los items equipados (no promedio)
--   * Raids pertenecen a un clan; solo sus miembros participan
--   * Botin DROPEA en la raid al finalizarla; se reparte entre asistentes
--   * Notificaciones (invitaciones, botin, cambios de rol)
--   * Estado de la raid explicito (PROGRAMADA -> EN_CURSO -> COMPLETADA)
-- ============================================================

-- ============================================================
-- TABLAS BASE
-- ============================================================
CREATE TABLE usuario (
    id_usuario SERIAL PRIMARY KEY,
    nombre_usuario VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    rol VARCHAR(20) DEFAULT 'USER'
);

CREATE TABLE clanes (
    id_clan SERIAL PRIMARY KEY,
    nombre_clan VARCHAR(100) NOT NULL UNIQUE,
    id_lider INTEGER
);

CREATE TABLE personaje (
    id_personaje SERIAL PRIMARY KEY,
    id_usuario INTEGER NOT NULL,
    id_clan INTEGER,
    nombre_personaje VARCHAR(100) NOT NULL UNIQUE,
    clase VARCHAR(50) NOT NULL,
    faccion VARCHAR(50) NOT NULL,
    rol_clan VARCHAR(50) DEFAULT 'Member',
    nivel INTEGER DEFAULT 1,
    item_level INTEGER DEFAULT 0,
    puntos_dkp_actuales INTEGER DEFAULT 0,
    CONSTRAINT chk_personaje_faccion CHECK (faccion IN (
        'Los Primordiales de la Luz',
        'Los Hijos del Gris',
        'Los Marcados por el Abismo'
    )),
    CONSTRAINT fk_usuario FOREIGN KEY (id_usuario) REFERENCES usuario(id_usuario) ON DELETE CASCADE,
    CONSTRAINT fk_clan FOREIGN KEY (id_clan) REFERENCES clanes(id_clan) ON DELETE SET NULL
);

ALTER TABLE clanes
    ADD CONSTRAINT fk_lider
        FOREIGN KEY (id_lider) REFERENCES personaje(id_personaje) ON DELETE SET NULL;

CREATE INDEX idx_personaje_clase ON personaje(clase);

CREATE TABLE auditoria_liderazgo (
    id_auditoria SERIAL PRIMARY KEY,
    id_clan INTEGER,
    id_lider_anterior INTEGER,
    id_lider_nuevo INTEGER,
    fecha_transferencia TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Raids AHORA pertenecen a un clan (id_clan NOT NULL).
CREATE TABLE raids (
    id_raid SERIAL PRIMARY KEY,
    id_clan INTEGER NOT NULL,
    nombre_raid VARCHAR(100) NOT NULL,
    fecha_raid TIMESTAMP NOT NULL,
    item_level_minimo INTEGER NOT NULL,
    tanques INTEGER NOT NULL,
    healers INTEGER NOT NULL,
    dps INTEGER NOT NULL,
    estado VARCHAR(20) DEFAULT 'PROGRAMADA',
    CONSTRAINT chk_raid_estado CHECK (estado IN ('PROGRAMADA', 'EN_CURSO', 'COMPLETADA', 'CANCELADA')),
    CONSTRAINT fk_raid_clan FOREIGN KEY (id_clan) REFERENCES clanes(id_clan) ON DELETE CASCADE
);
CREATE INDEX idx_raids_clan ON raids(id_clan);

-- confirmado = TRUE  -> el personaje asistira/asistio (auto-inscripcion o invitacion aceptada)
-- confirmado = FALSE -> invitado por el GM, aun sin aceptar (si la raid termina asi, es AUSENCIA)
CREATE TABLE inscripciones_raid (
    id_inscripcion SERIAL PRIMARY KEY,
    id_raid INTEGER REFERENCES raids(id_raid) ON DELETE CASCADE,
    id_personaje INTEGER REFERENCES personaje(id_personaje) ON DELETE CASCADE,
    rol_en_raid VARCHAR(20),
    confirmado BOOLEAN DEFAULT FALSE,
    fecha_inscripcion TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_inscripcion_unica UNIQUE (id_raid, id_personaje)
);
CREATE INDEX idx_inscripciones_raid ON inscripciones_raid(id_raid);
CREATE INDEX idx_inscripciones_personaje ON inscripciones_raid(id_personaje);

CREATE TABLE item (
    id_item SERIAL PRIMARY KEY,
    nombre_item VARCHAR(100) NOT NULL,
    rareza VARCHAR(30) DEFAULT 'Comun',
    tipo VARCHAR(20) DEFAULT 'ACCESORIO',
    nivel INTEGER DEFAULT 1,
    costo_dkp INTEGER NOT NULL,
    CONSTRAINT chk_item_tipo CHECK (tipo IN ('ARMADURA', 'ARMA', 'ACCESORIO'))
);

CREATE TABLE inventario (
    id_inventario SERIAL PRIMARY KEY,
    id_personaje INTEGER NOT NULL UNIQUE,
    armadura_equipado INTEGER,
    arma_equipado INTEGER,
    accesorio_equipado INTEGER,
    CONSTRAINT fk_inventario_personaje FOREIGN KEY (id_personaje) REFERENCES personaje(id_personaje) ON DELETE CASCADE,
    CONSTRAINT fk_inventario_armadura FOREIGN KEY (armadura_equipado) REFERENCES item(id_item) ON DELETE SET NULL,
    CONSTRAINT fk_inventario_arma FOREIGN KEY (arma_equipado) REFERENCES item(id_item) ON DELETE SET NULL,
    CONSTRAINT fk_inventario_accesorio FOREIGN KEY (accesorio_equipado) REFERENCES item(id_item) ON DELETE SET NULL
);

CREATE TABLE inventario_item (
    id_inventario INTEGER NOT NULL,
    id_item INTEGER NOT NULL,
    PRIMARY KEY (id_inventario, id_item),
    CONSTRAINT fk_inventario_item_inventario FOREIGN KEY (id_inventario) REFERENCES inventario(id_inventario) ON DELETE CASCADE,
    CONSTRAINT fk_inventario_item_item FOREIGN KEY (id_item) REFERENCES item(id_item) ON DELETE CASCADE
);

CREATE TABLE historial_botin (
    id_entrega SERIAL PRIMARY KEY,
    id_personaje INTEGER REFERENCES personaje(id_personaje),
    id_item INTEGER REFERENCES item(id_item),
    id_raid INTEGER REFERENCES raids(id_raid),
    fecha_entrega TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- POOL DE CANJE por jugador: al finalizar una raid, a cada asistente confirmado
-- se le asigna un item AL AZAR del catalogo. El jugador lo acumula y decide cuando
-- canjearlo (paga DKP y pasa a su inventario).
CREATE TABLE botin_pool (
    id_pool SERIAL PRIMARY KEY,
    id_personaje INTEGER NOT NULL REFERENCES personaje(id_personaje) ON DELETE CASCADE,
    id_item INTEGER NOT NULL REFERENCES item(id_item) ON DELETE CASCADE,
    id_raid INTEGER REFERENCES raids(id_raid) ON DELETE SET NULL,
    canjeado BOOLEAN DEFAULT FALSE,
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX idx_botin_pool_personaje ON botin_pool(id_personaje, canjeado);

-- NUEVA: notificaciones para el jugador (invitaciones, botin, cambios de rol).
CREATE TABLE notificacion (
    id_notificacion SERIAL PRIMARY KEY,
    id_personaje INTEGER NOT NULL REFERENCES personaje(id_personaje) ON DELETE CASCADE,
    tipo VARCHAR(30) NOT NULL,
    mensaje TEXT NOT NULL,
    leida BOOLEAN DEFAULT FALSE,
    fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX idx_notificacion_personaje ON notificacion(id_personaje, leida);

-- ============================================================
-- TRIGGER: Auditoria de transferencia de liderazgo (Req 6)
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_auditar_liderazgo()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO auditoria_liderazgo (id_clan, id_lider_anterior, id_lider_nuevo)
    VALUES (OLD.id_clan, OLD.id_lider, NEW.id_lider);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_auditoria_liderazgo
    AFTER UPDATE OF id_lider ON clanes
    FOR EACH ROW
    EXECUTE FUNCTION funcion_auditar_liderazgo();

-- ============================================================
-- TRIGGER: Validar item level al inscribirse (Req 5)
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_validar_item_level()
RETURNS TRIGGER AS $$
DECLARE
    lvl_requerido INTEGER;
    lvl_personaje INTEGER;
BEGIN
    SELECT item_level_minimo INTO lvl_requerido FROM raids WHERE id_raid = NEW.id_raid;
    SELECT item_level INTO lvl_personaje FROM personaje WHERE id_personaje = NEW.id_personaje;
    IF lvl_personaje < lvl_requerido THEN
        RAISE EXCEPTION 'Tu nivel de equipo (%) es insuficiente para esta Raid (Minimo: %)',
            lvl_personaje, lvl_requerido;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_item_level
    BEFORE INSERT ON inscripciones_raid
    FOR EACH ROW
    EXECUTE FUNCTION funcion_validar_item_level();

-- ============================================================
-- TRIGGER: Solo miembros del clan dueno pueden entrar a la raid
-- ============================================================
-- Impide inscribirse a raids de OTRO clan (o sin clan).
CREATE OR REPLACE FUNCTION funcion_validar_raid_mismo_clan()
RETURNS TRIGGER AS $$
DECLARE
    v_clan_raid INTEGER;
    v_clan_pers INTEGER;
BEGIN
    SELECT id_clan INTO v_clan_raid FROM raids WHERE id_raid = NEW.id_raid;
    SELECT id_clan INTO v_clan_pers FROM personaje WHERE id_personaje = NEW.id_personaje;
    IF v_clan_pers IS NULL OR v_clan_pers <> v_clan_raid THEN
        RAISE EXCEPTION 'Solo los miembros del clan dueno de la raid pueden participar.';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_raid_mismo_clan
    BEFORE INSERT ON inscripciones_raid
    FOR EACH ROW
    EXECUTE FUNCTION funcion_validar_raid_mismo_clan();

-- ============================================================
-- TRIGGER: Congelar asistencia en raids ya cerradas
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_bloquear_raid_cerrada()
RETURNS TRIGGER AS $$
DECLARE
    v_estado VARCHAR(20);
    v_id_raid INTEGER;
BEGIN
    v_id_raid := COALESCE(NEW.id_raid, OLD.id_raid);
    SELECT estado INTO v_estado FROM raids WHERE id_raid = v_id_raid;
    IF v_estado = 'COMPLETADA' THEN
        RAISE EXCEPTION 'La raid % ya finalizo: no se puede inscribir, confirmar ni anular asistencia.', v_id_raid;
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_bloquear_raid_cerrada
    BEFORE INSERT OR UPDATE OR DELETE ON inscripciones_raid
    FOR EACH ROW
    EXECUTE FUNCTION funcion_bloquear_raid_cerrada();

-- ============================================================
-- TRIGGER: Recalcular item_level = SUMA de items equipados
-- ============================================================
-- Antes usaba AVG (un solo item alto disparaba el iLvl). Ahora es
-- la SUMA de los 3 slots: para maximizar hay que llenar los tres.
-- Slot vacio = 0 (simplemente no suma).
CREATE OR REPLACE FUNCTION funcion_recalcular_item_level()
RETURNS TRIGGER AS $$
DECLARE
    v_id_personaje INTEGER;
    v_nuevo_item_level INTEGER;
BEGIN
    v_id_personaje := NEW.id_personaje;
    SELECT COALESCE(SUM(i.nivel), 0) INTO v_nuevo_item_level
    FROM (
        SELECT armadura_equipado AS id_item FROM inventario WHERE id_personaje = v_id_personaje AND armadura_equipado IS NOT NULL
        UNION ALL
        SELECT arma_equipado FROM inventario WHERE id_personaje = v_id_personaje AND arma_equipado IS NOT NULL
        UNION ALL
        SELECT accesorio_equipado FROM inventario WHERE id_personaje = v_id_personaje AND accesorio_equipado IS NOT NULL
    ) slots
    JOIN item i ON slots.id_item = i.id_item;

    UPDATE personaje SET item_level = v_nuevo_item_level WHERE id_personaje = v_id_personaje;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ============================================================
-- TRIGGER: cada personaje nace con su inventario
-- ============================================================
-- Sin esta fila, un personaje recien creado no tiene donde guardar ni
-- equipar items y la pantalla "Mi Personaje" no puede cargar su inventario.
CREATE OR REPLACE FUNCTION funcion_crear_inventario_personaje()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO inventario (id_personaje) VALUES (NEW.id_personaje)
    ON CONFLICT DO NOTHING;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_crear_inventario_personaje
    AFTER INSERT ON personaje
    FOR EACH ROW
    EXECUTE FUNCTION funcion_crear_inventario_personaje();

-- ============================================================
-- TRIGGER: lo que se equipa siempre existe en la bolsa
-- ============================================================
-- Evita que un item equipado desaparezca al desequiparlo: al equipar, el
-- item queda tambien registrado en inventario_item (la bolsa del jugador).
CREATE OR REPLACE FUNCTION funcion_equipado_en_bolsa()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.armadura_equipado IS NOT NULL THEN
        INSERT INTO inventario_item (id_inventario, id_item)
        VALUES (NEW.id_inventario, NEW.armadura_equipado)
        ON CONFLICT (id_inventario, id_item) DO NOTHING;
    END IF;
    IF NEW.arma_equipado IS NOT NULL THEN
        INSERT INTO inventario_item (id_inventario, id_item)
        VALUES (NEW.id_inventario, NEW.arma_equipado)
        ON CONFLICT (id_inventario, id_item) DO NOTHING;
    END IF;
    IF NEW.accesorio_equipado IS NOT NULL THEN
        INSERT INTO inventario_item (id_inventario, id_item)
        VALUES (NEW.id_inventario, NEW.accesorio_equipado)
        ON CONFLICT (id_inventario, id_item) DO NOTHING;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_equipado_en_bolsa
    AFTER INSERT OR UPDATE ON inventario
    FOR EACH ROW
    EXECUTE FUNCTION funcion_equipado_en_bolsa();

CREATE TRIGGER trg_recalcular_item_level
    AFTER INSERT OR UPDATE ON inventario
    FOR EACH ROW
    EXECUTE FUNCTION funcion_recalcular_item_level();

-- ============================================================
-- TRIGGER: Coherencia de faccion dentro del clan
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_validar_faccion_clan()
RETURNS TRIGGER AS $$
DECLARE
    faccion_clan VARCHAR(50);
BEGIN
    IF NEW.id_clan IS NULL THEN
        RETURN NEW;
    END IF;
    SELECT faccion INTO faccion_clan
    FROM personaje
    WHERE id_clan = NEW.id_clan AND id_personaje <> NEW.id_personaje
    LIMIT 1;
    IF faccion_clan IS NOT NULL AND faccion_clan <> NEW.faccion THEN
        RAISE EXCEPTION 'Incoherencia de faccion: el clan pertenece a % y el personaje es %',
            faccion_clan, NEW.faccion;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_faccion_clan
    BEFORE INSERT OR UPDATE OF id_clan ON personaje
    FOR EACH ROW
    EXECUTE FUNCTION funcion_validar_faccion_clan();

-- ============================================================
-- TRIGGER: Un personaje sin clan no puede ser Raider ni Guild Master
-- ============================================================
CREATE OR REPLACE FUNCTION funcion_validar_rol_sin_clan()
RETURNS TRIGGER AS $$
BEGIN
    IF (NEW.id_clan IS NULL) AND (NEW.rol_clan IN ('Raider', 'Guild Master')) THEN
        RAISE EXCEPTION 'Un personaje sin clan no puede tener rol de Raider o Guild Master.';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_rol_sin_clan
    BEFORE INSERT OR UPDATE ON personaje
    FOR EACH ROW
    EXECUTE FUNCTION funcion_validar_rol_sin_clan();

-- ============================================================
-- TRIGGER: Notificar cambio de rol dentro del clan
-- ============================================================
-- ============================================================
-- TRIGGER: solo los Raiders (y el Guild Master) participan en raids
-- ============================================================
-- Un personaje con rol 'Member' no puede ser inscrito ni invitado a una
-- raid: primero el Guild Master debe promoverlo a Raider.
CREATE OR REPLACE FUNCTION funcion_validar_rol_raider()
RETURNS TRIGGER AS $$
DECLARE
    v_rol VARCHAR(50);
    v_nombre VARCHAR(100);
BEGIN
    SELECT rol_clan, nombre_personaje INTO v_rol, v_nombre
    FROM personaje WHERE id_personaje = NEW.id_personaje;

    IF v_rol NOT IN ('Raider', 'Guild Master') THEN
        RAISE EXCEPTION '% no puede participar en raids: su rol es %. El Guild Master debe promoverlo a Raider.',
            v_nombre, v_rol;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validar_rol_raider
BEFORE INSERT ON inscripciones_raid
FOR EACH ROW EXECUTE FUNCTION funcion_validar_rol_raider();

-- ============================================================
-- TRIGGER: no degradar a un Raider que tiene raids pendientes
-- ============================================================
-- Si el personaje sigue en el mismo clan y esta inscrito en alguna raid que
-- todavia no se completa, no se le puede quitar el rol de Raider.
CREATE OR REPLACE FUNCTION funcion_bloquear_degradar_raider()
RETURNS TRIGGER AS $$
DECLARE
    v_pendientes INTEGER;
BEGIN
    -- Solo bloquear si el nuevo rol es una DEGRADACION real (Member u otro),
    -- NO si es una promocion a Guild Master.
    IF OLD.rol_clan = 'Raider' AND NEW.rol_clan NOT IN ('Raider', 'Guild Master')
       AND NEW.id_clan IS NOT NULL AND NEW.id_clan IS NOT DISTINCT FROM OLD.id_clan THEN

        SELECT COUNT(*) INTO v_pendientes
        FROM inscripciones_raid i
        JOIN raids r ON r.id_raid = i.id_raid
        WHERE i.id_personaje = OLD.id_personaje
          AND r.estado <> 'COMPLETADA';

        IF v_pendientes > 0 THEN
            RAISE EXCEPTION 'No puedes quitarle el rol de Raider a %: esta inscrito en % raid(s) sin completar.',
                OLD.nombre_personaje, v_pendientes;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_bloquear_degradar_raider
BEFORE UPDATE ON personaje
FOR EACH ROW EXECUTE FUNCTION funcion_bloquear_degradar_raider();

CREATE OR REPLACE FUNCTION funcion_notificar_cambio_rol()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.rol_clan IS DISTINCT FROM OLD.rol_clan AND NEW.id_clan IS NOT NULL THEN
        INSERT INTO notificacion (id_personaje, tipo, mensaje)
        VALUES (NEW.id_personaje, 'ROL', 'Tu rol en el clan cambio a ' || NEW.rol_clan || '.');
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_notificar_cambio_rol
    AFTER UPDATE OF rol_clan ON personaje
    FOR EACH ROW
    EXECUTE FUNCTION funcion_notificar_cambio_rol();

-- ============================================================
-- TRIGGER: Al disolver un clan, resetear roles de sus miembros
-- ============================================================
-- Arregla el bug de "personaje sin clan con rol Guild Master": antes
-- de que el ON DELETE SET NULL suelte a los miembros, bajamos su rol a
-- 'Member'. Asi un DELETE directo del clan tambien funciona.
CREATE OR REPLACE FUNCTION funcion_reset_roles_al_disolver()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE personaje SET rol_clan = 'Member', id_clan = NULL WHERE id_clan = OLD.id_clan;
    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_reset_roles_al_disolver
    BEFORE DELETE ON clanes
    FOR EACH ROW
    EXECUTE FUNCTION funcion_reset_roles_al_disolver();

-- ============================================================
-- SP: Fundar un clan (cualquier jugador sin clan puede)
-- ============================================================
CREATE OR REPLACE PROCEDURE sp_fundar_clan(
    p_id_personaje INTEGER,
    p_nombre_clan VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_clan INTEGER;
    v_clan_actual INTEGER;
BEGIN
    SELECT id_clan INTO v_clan_actual FROM personaje WHERE id_personaje = p_id_personaje;
    IF v_clan_actual IS NOT NULL THEN
        RAISE EXCEPTION 'Ya perteneces a un clan. Debes salir antes de fundar uno nuevo.';
    END IF;

    INSERT INTO clanes (nombre_clan) VALUES (p_nombre_clan) RETURNING id_clan INTO v_id_clan;

    UPDATE personaje
    SET id_clan = v_id_clan, rol_clan = 'Guild Master'
    WHERE id_personaje = p_id_personaje;

    UPDATE clanes SET id_lider = p_id_personaje WHERE id_clan = v_id_clan;
END;
$$;

-- ============================================================
-- SP: Unirse a un clan existente
-- ============================================================
CREATE OR REPLACE PROCEDURE sp_unirse_clan(
    p_id_personaje INTEGER,
    p_id_clan INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_clan_actual INTEGER;
BEGIN
    SELECT id_clan INTO v_clan_actual FROM personaje WHERE id_personaje = p_id_personaje;
    IF v_clan_actual IS NOT NULL THEN
        RAISE EXCEPTION 'Ya perteneces a un clan. Debes salir antes de unirte a otro.';
    END IF;

    -- La coherencia de faccion la valida trg_validar_faccion_clan.
    UPDATE personaje
    SET id_clan = p_id_clan, rol_clan = 'Member'
    WHERE id_personaje = p_id_personaje;
END;
$$;

-- ============================================================
-- SP: Salir de un clan
-- ============================================================
CREATE OR REPLACE PROCEDURE sp_salir_clan(
    p_id_personaje INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_clan INTEGER;
    v_rol VARCHAR(50);
BEGIN
    SELECT id_clan, rol_clan INTO v_clan, v_rol FROM personaje WHERE id_personaje = p_id_personaje;
    IF v_clan IS NULL THEN
        RAISE EXCEPTION 'No perteneces a ningun clan.';
    END IF;
    IF v_rol = 'Guild Master' THEN
        RAISE EXCEPTION 'El Guild Master debe transferir el liderazgo o disolver el clan antes de salir.';
    END IF;

    UPDATE personaje SET id_clan = NULL, rol_clan = 'Member' WHERE id_personaje = p_id_personaje;
END;
$$;

-- ============================================================
-- SP: Disolver un clan (solo el lider)
-- ============================================================
CREATE OR REPLACE PROCEDURE sp_disolver_clan(
    p_id_clan INTEGER,
    p_id_ejecutor INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_lider INTEGER;
BEGIN
    SELECT id_lider INTO v_lider FROM clanes WHERE id_clan = p_id_clan;
    IF v_lider IS NULL THEN
        RAISE EXCEPTION 'El clan con ID % no existe.', p_id_clan;
    END IF;
    IF v_lider <> p_id_ejecutor THEN
        RAISE EXCEPTION 'Solo el Guild Master puede disolver el clan.';
    END IF;

    -- El trigger trg_reset_roles_al_disolver baja los roles y suelta a los
    -- miembros ANTES de borrar, evitando el error de "rol sin clan".
    DELETE FROM clanes WHERE id_clan = p_id_clan;
END;
$$;

-- ============================================================
-- SP1 (Req 3): Canjear un item del pool del jugador
-- ============================================================
-- El jugador decide canjear un item que tiene en su pool (botin_pool). El SP:
--   1. Verifica que la entrada existe y es de ese personaje
--   2. Verifica que no fue canjeada aun
--   3. Verifica y descuenta DKP
--   4. Deposita el item en la bolsa (inventario_item)
--   5. Marca como canjeado, registra historial y notifica
-- Todo en una sola transaccion atomica.
CREATE OR REPLACE PROCEDURE sp_canjear_item(
    p_id_pool INTEGER,
    p_id_personaje INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_item INTEGER;
    v_canjeado BOOLEAN;
    v_dueno INTEGER;
    v_costo INTEGER;
    v_dkp INTEGER;
    v_id_inventario INTEGER;
    v_nombre_item VARCHAR(100);
BEGIN
    SELECT id_item, canjeado, id_personaje INTO v_id_item, v_canjeado, v_dueno
    FROM botin_pool WHERE id_pool = p_id_pool;
    IF v_id_item IS NULL THEN
        RAISE EXCEPTION 'La entrada de botin % no existe.', p_id_pool;
    END IF;
    IF v_dueno <> p_id_personaje THEN
        RAISE EXCEPTION 'Ese botin no pertenece a tu personaje.';
    END IF;
    IF v_canjeado THEN
        RAISE EXCEPTION 'Ese item ya fue canjeado.';
    END IF;

    SELECT costo_dkp, nombre_item INTO v_costo, v_nombre_item FROM item WHERE id_item = v_id_item;
    SELECT puntos_dkp_actuales INTO v_dkp FROM personaje WHERE id_personaje = p_id_personaje;
    IF v_dkp < v_costo THEN
        RAISE EXCEPTION 'DKP insuficientes (Tienes: %, Necesitas: %)', v_dkp, v_costo;
    END IF;

    UPDATE personaje SET puntos_dkp_actuales = puntos_dkp_actuales - v_costo
    WHERE id_personaje = p_id_personaje;

    SELECT id_inventario INTO v_id_inventario FROM inventario WHERE id_personaje = p_id_personaje;
    IF v_id_inventario IS NULL THEN
        INSERT INTO inventario (id_personaje) VALUES (p_id_personaje) RETURNING id_inventario INTO v_id_inventario;
    END IF;

    INSERT INTO inventario_item (id_inventario, id_item)
    VALUES (v_id_inventario, v_id_item)
    ON CONFLICT (id_inventario, id_item) DO NOTHING;

    UPDATE botin_pool SET canjeado = TRUE WHERE id_pool = p_id_pool;

    INSERT INTO historial_botin (id_personaje, id_item, id_raid)
    SELECT p_id_personaje, v_id_item, id_raid FROM botin_pool WHERE id_pool = p_id_pool;

    INSERT INTO notificacion (id_personaje, tipo, mensaje)
    VALUES (p_id_personaje, 'CANJE', 'Canjeaste el item: ' || v_nombre_item || '.');
END;
$$;

-- ============================================================
-- SP2 (Req 4): Invitacion masiva de Raiders a una raid
-- ============================================================
-- Invita (confirmado=FALSE) a todos los Raiders del clan dueno de la
-- raid. Cada invitado recibe una notificacion. Si un raider no cumple
-- el item_level, ese se salta y los demas siguen.
-- ============================================================
-- SP2: Invitacion masiva de Raiders a una raid
-- ============================================================
-- Invita a los Raiders del clan que cumplen el item level minimo y que
-- todavia no estan inscritos, dejandoles una notificacion. La funcion
-- devuelve a quienes se invito, para que la API lo informe.
CREATE OR REPLACE FUNCTION fn_invitar_raiders(
    p_id_raid INTEGER,
    p_id_clan INTEGER
)
RETURNS TABLE(id_personaje INTEGER, nombre_personaje VARCHAR, item_level INTEGER) AS $$
DECLARE
    r RECORD;
    v_nombre_raid VARCHAR(100);
    v_min_ilvl INTEGER;
BEGIN
    SELECT raids.nombre_raid, raids.item_level_minimo INTO v_nombre_raid, v_min_ilvl
    FROM raids WHERE raids.id_raid = p_id_raid;

    IF v_nombre_raid IS NULL THEN
        RAISE EXCEPTION 'La raid % no existe.', p_id_raid;
    END IF;

    FOR r IN
        SELECT p.id_personaje, p.nombre_personaje, p.item_level
        FROM personaje p
        WHERE p.id_clan = p_id_clan
          AND p.rol_clan = 'Raider'
          AND p.item_level >= COALESCE(v_min_ilvl, 0)
          AND NOT EXISTS (
              SELECT 1 FROM inscripciones_raid i
              WHERE i.id_raid = p_id_raid AND i.id_personaje = p.id_personaje)
        ORDER BY p.item_level DESC
    LOOP
        INSERT INTO inscripciones_raid (id_raid, id_personaje, rol_en_raid, confirmado)
        VALUES (p_id_raid, r.id_personaje, 'DPS', FALSE);

        INSERT INTO notificacion (id_personaje, tipo, mensaje)
        VALUES (r.id_personaje, 'INVITACION_RAID',
                'Fuiste invitado a la raid "' || v_nombre_raid || '". Confirma tu asistencia.');

        id_personaje := r.id_personaje;
        nombre_personaje := r.nombre_personaje;
        item_level := r.item_level;
        RETURN NEXT;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- Procedimiento almacenado equivalente (envoltorio de la funcion)
CREATE OR REPLACE PROCEDURE sp_invitacion_masiva_raiders(
    p_id_raid INTEGER,
    p_id_clan INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_total FROM fn_invitar_raiders(p_id_raid, p_id_clan);
    RAISE NOTICE 'Raiders invitados: %', v_total;
END;
$$;

-- ============================================================
-- SP: Distribuir botin -> a cada asistente confirmado, un item AL AZAR del
-- catalogo, a su pool de canje (botin_pool). En Lab 2 se SOBRESCRIBE para
-- aplicar el gate de proximidad al punto de muerte del boss.
CREATE OR REPLACE PROCEDURE sp_distribuir_botin(p_id_raid INTEGER)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_item INTEGER;
BEGIN
    FOR r IN
        SELECT id_personaje FROM inscripciones_raid
        WHERE id_raid = p_id_raid AND confirmado = TRUE
    LOOP
        SELECT id_item INTO v_item FROM item ORDER BY random() LIMIT 1;
        INSERT INTO botin_pool (id_personaje, id_item, id_raid)
        VALUES (r.id_personaje, v_item, p_id_raid);
        INSERT INTO notificacion (id_personaje, tipo, mensaje)
        VALUES (r.id_personaje, 'BOTIN', 'Recibiste un item para canjear de la raid.');
    END LOOP;
END;
$$;

-- SP: Finalizar una raid. Marca COMPLETADA (congela la asistencia),
-- reparte el botin y refresca el ranking. El GM solo finaliza; el sistema
-- entrega a cada asistente un item al azar a su pool.
CREATE OR REPLACE PROCEDURE sp_finalizar_raid(p_id_raid INTEGER)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado VARCHAR(20);
BEGIN
    SELECT estado INTO v_estado FROM raids WHERE id_raid = p_id_raid;
    IF v_estado IS NULL THEN
        RAISE EXCEPTION 'La raid con ID % no existe.', p_id_raid;
    END IF;
    IF v_estado = 'COMPLETADA' THEN
        RAISE EXCEPTION 'La raid % ya estaba finalizada.', p_id_raid;
    END IF;

    UPDATE raids SET estado = 'COMPLETADA' WHERE id_raid = p_id_raid;
    CALL sp_distribuir_botin(p_id_raid);
    REFRESH MATERIALIZED VIEW vista_ranking_clan;
END;
$$;

-- ============================================================
-- VISTA MATERIALIZADA (Req 7): Ranking del clan con asistencia
-- ============================================================
-- Solo cuenta raids COMPLETADA:
--   raids_invitado  = a cuantas raids cerradas fue invitado/inscrito
--   raids_asistidas = de esas, a cuantas confirmo (asistio)
--   ausencias       = invitado pero NO confirmo
--   asistencia_perfecta = asistio a TODAS a las que lo invitaron
CREATE MATERIALIZED VIEW vista_ranking_clan AS
SELECT
    p.id_personaje,
    p.nombre_personaje,
    c.nombre_clan,
    p.faccion,
    COUNT(i.id_inscripcion)                                     AS raids_invitado,
    COUNT(i.id_inscripcion) FILTER (WHERE i.confirmado = TRUE)  AS raids_asistidas,
    COUNT(i.id_inscripcion) FILTER (WHERE i.confirmado = FALSE) AS ausencias,
    (COUNT(i.id_inscripcion) > 0
        AND COUNT(i.id_inscripcion) FILTER (WHERE i.confirmado = FALSE) = 0) AS asistencia_perfecta,
    p.puntos_dkp_actuales                                      AS contribucion_dkp
FROM personaje p
    JOIN clanes c ON p.id_clan = c.id_clan
    LEFT JOIN inscripciones_raid i ON p.id_personaje = i.id_personaje
    LEFT JOIN raids r ON i.id_raid = r.id_raid AND r.estado = 'COMPLETADA'
WHERE i.id_raid IS NULL OR r.id_raid IS NOT NULL
GROUP BY p.id_personaje, p.nombre_personaje, c.nombre_clan, p.faccion, p.puntos_dkp_actuales
ORDER BY asistencia_perfecta DESC, raids_asistidas DESC, contribucion_dkp DESC;

CREATE OR REPLACE FUNCTION refrescar_ranking_clan()
RETURNS VOID AS $$
BEGIN
    REFRESH MATERIALIZED VIEW vista_ranking_clan;
END;
$$ LANGUAGE plpgsql;
