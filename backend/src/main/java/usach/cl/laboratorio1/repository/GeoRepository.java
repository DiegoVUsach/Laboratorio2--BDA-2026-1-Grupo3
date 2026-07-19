package usach.cl.laboratorio1.repository;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Repositorio geoespacial (Lab 2). Centraliza las consultas PostGIS.
 * Las funciones que devuelven GeoJSON retornan jsonb casteado a texto,
 * para exponerlo tal cual como application/json.
 */
@Repository
public class GeoRepository {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    // --- GeoJSON ---
    public String clanesCercanos(double lon, double lat, int limit) {
        return jdbcTemplate.queryForObject(
                "SELECT fn_clanes_cercanos(?, ?, ?)::text", String.class, lon, lat, limit);
    }

    public String heatmapClanes() {
        return jdbcTemplate.queryForObject(
                "SELECT fn_heatmap_clanes_geojson()::text", String.class);
    }

    public void refrescarHeatmap() {
        jdbcTemplate.execute("SELECT refrescar_heatmap_clanes()");
    }

    public String sedesPoder(Integer idClan) {
        return jdbcTemplate.queryForObject(
                "SELECT fn_sedes_poder_geojson(?)::text", String.class, idClan);
    }

    public String regionesGeoJson() {
        return jdbcTemplate.queryForObject(
                "SELECT COALESCE(jsonb_build_object(" +
                "  'type','FeatureCollection'," +
                "  'features', jsonb_agg(jsonb_build_object(" +
                "     'type','Feature'," +
                "     'geometry', ST_AsGeoJSON(geom)::jsonb," +
                "     'properties', jsonb_build_object('id_region', id_region, 'nombre', nombre)" +
                "  )))," +
                "  '{\"type\":\"FeatureCollection\",\"features\":[]}'::jsonb)::text " +
                "FROM region_mapa", String.class);
    }

    // --- Tablas (rows) ---
    public List<Map<String, Object>> elegiblesBotin(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_elegibles_botin(?)", idRaid);
    }

    public List<Map<String, Object>> healersRegion(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_healers_misma_region_que_tanque(?)", idRaid);
    }

    // --- Setear geometrias desde el front ---
    public void setUbicacionClan(Integer idClan, double lon, double lat, double x, double y) {
        jdbcTemplate.update(
                "UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(?, ?), 4326), " +
                "sede_virtual = ST_SetSRID(ST_MakePoint(?, ?), 0) WHERE id_clan = ?",
                lon, lat, x, y, idClan);
    }

    public void setGeoRaid(Integer idRaid, double lon, double lat, double bossX, double bossY) {
        jdbcTemplate.update(
                "UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(?, ?), 4326), " +
                "punto_muerte_boss = ST_SetSRID(ST_MakePoint(?, ?), 0) WHERE id_raid = ?",
                lon, lat, bossX, bossY, idRaid);
    }

    public void setPosicionInscripcion(Integer idInscripcion, double x, double y) {
        jdbcTemplate.update(
                "UPDATE inscripciones_raid SET posicion = ST_SetSRID(ST_MakePoint(?, ?), 0) " +
                "WHERE id_inscripcion = ?", x, y, idInscripcion);
    }
}
