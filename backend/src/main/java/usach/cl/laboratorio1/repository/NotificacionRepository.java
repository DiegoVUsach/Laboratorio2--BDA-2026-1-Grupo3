package usach.cl.laboratorio1.repository;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class NotificacionRepository {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    public List<Map<String, Object>> misNotificaciones(Integer idPersonaje) {
        return jdbcTemplate.queryForList(
                "SELECT id_notificacion, tipo, mensaje, leida, fecha " +
                        "FROM notificacion WHERE id_personaje = ? ORDER BY fecha DESC", idPersonaje);
    }

    public Integer contarNoLeidas(Integer idPersonaje) {
        return jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM notificacion WHERE id_personaje = ? AND leida = FALSE",
                Integer.class, idPersonaje);
    }

    public void marcarTodasLeidas(Integer idPersonaje) {
        jdbcTemplate.update("UPDATE notificacion SET leida = TRUE WHERE id_personaje = ?", idPersonaje);
    }

    public void marcarLeida(Integer idNotificacion) {
        jdbcTemplate.update("UPDATE notificacion SET leida = TRUE WHERE id_notificacion = ?", idNotificacion);
    }
}
