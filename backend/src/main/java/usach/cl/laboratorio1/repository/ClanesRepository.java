package usach.cl.laboratorio1.repository;

import usach.cl.laboratorio1.tablas.Clanes;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public class ClanesRepository {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    // Notar el (Integer) rs.getObject("id_lider") en vez de rs.getInt().
    // ¿Por que? Porque id_lider puede ser NULL (un clan recien creado
    // aun no tiene lider). getInt() convertiria NULL a 0, lo cual es
    // incorrecto. getObject() respeta el null.
    private final RowMapper<Clanes> rowMapper = (rs, rowNum) -> {
        Clanes c = new Clanes();
        c.setIdClan(rs.getInt("id_clan"));
        c.setIdLider((Integer) rs.getObject("id_lider"));
        c.setNombreClan(rs.getString("nombre_clan"));
        try { c.setFaccion(rs.getString("faccion")); } catch (Exception ignored) {}
        return c;
    };

    public List<Clanes> findAll() {
        // Incluye la faccion del clan (la de cualquiera de sus miembros)
        return jdbcTemplate.query(
                "SELECT c.*, (SELECT p.faccion FROM personaje p WHERE p.id_clan = c.id_clan LIMIT 1) AS faccion " +
                "FROM clanes c", rowMapper);
    }

    public Clanes findById(Integer id) {
        List<Clanes> list = jdbcTemplate.query(
                "SELECT * FROM clanes WHERE id_clan = ?", rowMapper, id);
        return list.isEmpty() ? null : list.get(0);
    }

    public int save(Clanes entity) {
        return jdbcTemplate.update(
                "INSERT INTO clanes (nombre_clan, id_lider) VALUES (?, ?)",
                entity.getNombreClan(), entity.getIdLider());
    }

    // Este UPDATE es el que dispara el Trigger de auditoria (Req 6).
    // Cuando cambia id_lider, PostgreSQL ejecuta trg_auditoria_liderazgo
    // automaticamente y guarda el cambio en auditoria_liderazgo.
    public int update(Clanes entity) {
        return jdbcTemplate.update(
                "UPDATE clanes SET id_lider = ?, nombre_clan = ? WHERE id_clan = ?",
                entity.getIdLider(), entity.getNombreClan(), entity.getIdClan());
    }

    public int deleteById(Integer id) {
        return jdbcTemplate.update("DELETE FROM clanes WHERE id_clan = ?", id);
    }

    // --- Ciclo de vida del clan (llaman a Stored Procedures) ---
    public void fundarClan(Integer idPersonaje, String nombreClan) {
        jdbcTemplate.update("CALL sp_fundar_clan(?, ?)", idPersonaje, nombreClan);
    }
    public void unirseClan(Integer idPersonaje, Integer idClan) {
        jdbcTemplate.update("CALL sp_unirse_clan(?, ?)", idPersonaje, idClan);
    }
    public void salirClan(Integer idPersonaje) {
        jdbcTemplate.update("CALL sp_salir_clan(?)", idPersonaje);
    }
    public void disolverClan(Integer idClan, Integer idEjecutor) {
        jdbcTemplate.update("CALL sp_disolver_clan(?, ?)", idClan, idEjecutor);
    }
}
