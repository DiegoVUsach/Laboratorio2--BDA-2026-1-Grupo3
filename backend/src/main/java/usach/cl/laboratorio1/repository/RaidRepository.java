package usach.cl.laboratorio1.repository;

import java.sql.PreparedStatement;
import java.sql.Statement;
import java.util.List;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

import usach.cl.laboratorio1.tablas.Raid;

@Repository
public class RaidRepository {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    private final RowMapper<Raid> raidMapper = (rs, rowNum) -> {
        Raid r = new Raid();
        r.setIdRaid(rs.getInt("id_raid"));
        r.setIdClan(rs.getInt("id_clan"));
        r.setNombreRaid(rs.getString("nombre_raid"));
        r.setFechaRaid(rs.getTimestamp("fecha_raid").toLocalDateTime());
        r.setItemLevelMinimo(rs.getInt("item_level_minimo"));
        r.setTanques(rs.getInt("tanques"));
        r.setHealers(rs.getInt("healers"));
        r.setDps(rs.getInt("dps"));
        r.setEstado(rs.getString("estado"));
        return r;
    };

    public List<Raid> findAll(int page, int size) {
        String sql = "SELECT * FROM raids ORDER BY fecha_raid ASC LIMIT ? OFFSET ?";
        return jdbcTemplate.query(sql, raidMapper, size, page * size);
    }

    public List<Raid> findAll() {
        return jdbcTemplate.query("SELECT * FROM raids ORDER BY fecha_raid ASC", raidMapper);
    }

    public Raid findById(Integer id) {
        List<Raid> list = jdbcTemplate.query(
                "SELECT * FROM raids WHERE id_raid = ?", raidMapper, id);
        return list.isEmpty() ? null : list.get(0);
    }

public Integer save(Raid r) {
    String sql = "INSERT INTO raids (id_clan, nombre_raid, fecha_raid, item_level_minimo, tanques, healers, dps) VALUES (?, ?, ?, ?, ?, ?, ?)";
    KeyHolder keyHolder = new GeneratedKeyHolder();

    jdbcTemplate.update(connection -> {
        PreparedStatement ps = connection.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);
        ps.setInt(1, r.getIdClan());
        ps.setString(2, r.getNombreRaid());
        ps.setTimestamp(3, java.sql.Timestamp.valueOf(r.getFechaRaid()));
        ps.setInt(4, r.getItemLevelMinimo());
        ps.setInt(5, r.getTanques());
        ps.setInt(6, r.getHealers());
        ps.setInt(7, r.getDps());
        return ps;
    }, keyHolder);

    // Retorna el ID generado (suponiendo que es la columna 1 o llamada id_raid)
    return (Integer) keyHolder.getKeys().get("id_raid");
}

    public int update(Raid r) {
        String sql = "UPDATE raids SET nombre_raid = ?, fecha_raid = ?, " +
                "item_level_minimo = ?, tanques = ?, healers = ?, dps = ?, " +
                "estado = ? WHERE id_raid = ?";
        return jdbcTemplate.update(sql,
                r.getNombreRaid(), r.getFechaRaid(), r.getItemLevelMinimo(),
                r.getTanques(), r.getHealers(), r.getDps(),
                r.getEstado(), r.getIdRaid());
    }

    public int deleteById(Integer id) {
        return jdbcTemplate.update("DELETE FROM raids WHERE id_raid = ?", id);
    }

    // Ejecuta el Stored Procedure 2 (Req 4): invitacion masiva.
    // CALL es la forma de ejecutar un procedimiento almacenado en PostgreSQL.
    // Internamente el SP busca todos los personajes del clan con rol 'Raider'
    // y los inscribe a la raid. El Trigger 1 se activa en cada INSERT.
    // Invitacion masiva: devuelve a quienes se invito (id, nombre, item level)
    public java.util.List<java.util.Map<String, Object>> invitarRaiders(Integer idRaid, Integer idClan) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_invitar_raiders(?, ?)", idRaid, idClan);
    }
    public int eliminarInscripcion(Integer idRaid, Integer idPersonaje) {
    String sql = "DELETE FROM inscripciones_raid WHERE id_raid = ? AND id_personaje = ?";
    return jdbcTemplate.update(sql, idRaid, idPersonaje);
}

    // Finalizar raid: marca COMPLETADA, registra los drops y refresca ranking.
    public void finalizarRaid(Integer idRaid) {
        jdbcTemplate.update("CALL sp_finalizar_raid(?)", idRaid);
    }

    // Lista el botin (drops) de una raid: reclamados y no.
    // (botinDeRaid eliminado: el modelo de botin ahora es pool por jugador)
}
