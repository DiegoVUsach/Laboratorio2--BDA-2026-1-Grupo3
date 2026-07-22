package usach.cl.laboratorio1.repository;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Repositorio geoespacial (Lab 2) - Mundo virtual "Aethermoor" (SRID 0).
 * Todas las coordenadas son x/y del mundo del juego (plano 1200 x 800).
 * Las funciones que devuelven GeoJSON retornan jsonb casteado a texto,
 * para exponerlo tal cual como application/json.
 */
@Repository
public class GeoRepository {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    // ---------------- GeoJSON (mapas) ----------------
    public String clanesCercanos(double x, double y, int limit) {
        return jdbcTemplate.queryForObject(
                "SELECT fn_clanes_cercanos(?, ?, ?)::text", String.class, x, y, limit);
    }

    public String clanesCercanosDePersonaje(Integer idPersonaje, int limit) {
        return jdbcTemplate.queryForObject(
                "SELECT COALESCE((SELECT fn_clanes_cercanos(ST_X(ubicacion), ST_Y(ubicacion), ?) " +
                "FROM personaje WHERE id_personaje = ? AND ubicacion IS NOT NULL), " +
                "'{\"type\":\"FeatureCollection\",\"features\":[]}'::jsonb)::text",
                String.class, limit, idPersonaje);
    }

    public String heatmapClanes() {
        return jdbcTemplate.queryForObject("SELECT fn_heatmap_clanes_geojson()::text", String.class);
    }

    public void refrescarHeatmap() {
        jdbcTemplate.execute("SELECT refrescar_heatmap_clanes()");
    }

    public String sedesPoder(Integer idClan) {
        return jdbcTemplate.queryForObject(
                "SELECT fn_sedes_poder_geojson(?)::text", String.class, idClan);
    }

    public String regionesGeoJson() {
        return jdbcTemplate.queryForObject("SELECT fn_regiones_geojson()::text", String.class);
    }

    public String encuentroGeoJson(Integer idRaid) {
        return jdbcTemplate.queryForObject(
                "SELECT fn_encuentro_geojson(?)::text", String.class, idRaid);
    }

    // Todas las raids con ubicacion en el mundo -> GeoJSON
    public String raidsGeoJson(Integer idClan) {
        return jdbcTemplate.queryForObject(
                "SELECT COALESCE(jsonb_build_object('type','FeatureCollection','features'," +
                " jsonb_agg(jsonb_build_object(" +
                "   'type','Feature'," +
                "   'geometry', ST_AsGeoJSON(r.ubicacion)::jsonb," +
                "   'properties', jsonb_build_object('id_raid', r.id_raid, 'nombre_raid', r.nombre_raid," +
                "        'estado', r.estado, 'item_level_minimo', r.item_level_minimo," +
                "        'fecha', to_char(r.fecha_raid,'YYYY-MM-DD HH24:MI')," +
                "        'tiene_boss', (r.punto_muerte_boss IS NOT NULL))))), " +
                " '{\"type\":\"FeatureCollection\",\"features\":[]}'::jsonb)::text " +
                "FROM raids r WHERE r.ubicacion IS NOT NULL AND (? IS NULL OR r.id_clan = ?)",
                String.class, idClan, idClan);
    }

    // Ubicacion del personaje en el mundo -> GeoJSON (Feature o null)
    public String ubicacionPersonaje(Integer idPersonaje) {
        return jdbcTemplate.queryForObject(
                "SELECT COALESCE((SELECT jsonb_build_object(" +
                "  'type','Feature'," +
                "  'geometry', ST_AsGeoJSON(ubicacion)::jsonb," +
                "  'properties', jsonb_build_object('id_personaje', id_personaje," +
                "      'nombre_personaje', nombre_personaje, 'item_level', item_level," +
                "      'region', (SELECT rm.nombre FROM region_mapa rm WHERE ST_Contains(rm.geom, ubicacion) LIMIT 1)))" +
                " FROM personaje WHERE id_personaje = ? AND ubicacion IS NOT NULL), 'null'::jsonb)::text",
                String.class, idPersonaje);
    }

    public String bossGeoJson(Integer idRaid) {
        return jdbcTemplate.queryForObject("SELECT fn_boss_geojson(?)::text", String.class, idRaid);
    }

    // ---------------- Tablas ----------------
    public List<Map<String, Object>> elegiblesBotin(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_elegibles_botin(?)", idRaid);
    }

    public List<Map<String, Object>> excluidosBotin(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_excluidos_botin(?)", idRaid);
    }

    public List<Map<String, Object>> tanqueLider(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_tanque_lider(?)", idRaid);
    }

    public List<Map<String, Object>> healersRegion(Integer idRaid) {
        return jdbcTemplate.queryForList("SELECT * FROM fn_healers_misma_region_que_tanque(?)", idRaid);
    }

    // ---------------- Setear geometrias ----------------
    public void setUbicacionClan(Integer idClan, double x, double y) {
        jdbcTemplate.update(
                "UPDATE clanes SET sede = ST_SetSRID(ST_MakePoint(?, ?), 0) WHERE id_clan = ?", x, y, idClan);
    }

    public void setUbicacionPersonaje(Integer idPersonaje, double x, double y) {
        jdbcTemplate.update(
                "UPDATE personaje SET ubicacion = ST_SetSRID(ST_MakePoint(?, ?), 0) WHERE id_personaje = ?",
                x, y, idPersonaje);
    }

    public void setGeoRaid(Integer idRaid, double x, double y, double bossX, double bossY) {
        jdbcTemplate.update(
                "UPDATE raids SET ubicacion = ST_SetSRID(ST_MakePoint(?, ?), 0), " +
                "punto_muerte_boss = ST_SetSRID(ST_MakePoint(?, ?), 0) WHERE id_raid = ?",
                x, y, bossX, bossY, idRaid);
    }

    public void setPosicionInscripcion(Integer idInscripcion, double x, double y) {
        jdbcTemplate.update(
                "UPDATE inscripciones_raid SET posicion = ST_SetSRID(ST_MakePoint(?, ?), 0) " +
                "WHERE id_inscripcion = ?", x, y, idInscripcion);
    }

    // Posicion del personaje que se inscribe (por raid + personaje)
    public void setPosicionDePersonajeEnRaid(Integer idRaid, Integer idPersonaje, double x, double y) {
        jdbcTemplate.update(
                "UPDATE inscripciones_raid SET posicion = ST_SetSRID(ST_MakePoint(?, ?), 0) " +
                "WHERE id_raid = ? AND id_personaje = ?", x, y, idRaid, idPersonaje);
    }
}
