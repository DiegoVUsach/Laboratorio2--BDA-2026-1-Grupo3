package usach.cl.laboratorio1.controller;

import usach.cl.laboratorio1.util.ErrorUtil;
import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import usach.cl.laboratorio1.repository.GeoRepository;

/**
 * API geoespacial (Lab 2) - Mundo virtual "Aethermoor".
 * Entrega GeoJSON listo para dibujar en el mapa del juego y recibe
 * coordenadas x/y del mundo (plano 1200 x 800).
 */
@RestController
@RequestMapping("/api/geo")
@CrossOrigin("*")
public class GeoController {

    @Autowired
    private GeoRepository geoRepository;

    private ResponseEntity<String> json(String body) {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON).body(body);
    }

    // ---- Mapas (GeoJSON) ----

    // Regiones del mundo virtual (poligonos con nombre y tipo de terreno)
    @GetMapping("/regiones")
    public ResponseEntity<String> regiones() {
        return json(geoRepository.regionesGeoJson());
    }

    // Clanes mas cercanos a una ubicacion del mundo
    @GetMapping("/clanes/cercanos")
    public ResponseEntity<String> clanesCercanos(@RequestParam double x,
                                                 @RequestParam double y,
                                                 @RequestParam(defaultValue = "5") int limit) {
        return json(geoRepository.clanesCercanos(x, y, limit));
    }

    // Clanes mas cercanos usando la ubicacion guardada del personaje
    @GetMapping("/clanes/cercanos-de/{idPersonaje}")
    public ResponseEntity<String> cercanosDe(@PathVariable Integer idPersonaje,
                                             @RequestParam(defaultValue = "10") int limit) {
        return json(geoRepository.clanesCercanosDePersonaje(idPersonaje, limit));
    }

    // Mapa de calor de clanes mejor rankeados (vista materializada)
    @GetMapping("/clanes/heatmap")
    public ResponseEntity<String> heatmap() {
        return json(geoRepository.heatmapClanes());
    }

    @PostMapping("/clanes/heatmap/refrescar")
    public ResponseEntity<?> refrescarHeatmap() {
        geoRepository.refrescarHeatmap();
        return ResponseEntity.ok("Heatmap actualizado.");
    }

    // Mapa historico de "Sedes de Poder" de un clan
    @GetMapping("/clanes/{id}/sedes-poder")
    public ResponseEntity<String> sedesPoder(@PathVariable Integer id) {
        return json(geoRepository.sedesPoder(id));
    }

    // Raids ubicadas en el mundo (opcionalmente filtradas por clan)
    @GetMapping("/raids/mapa")
    public ResponseEntity<String> raidsMapa(@RequestParam(required = false) Integer idClan) {
        return json(geoRepository.raidsGeoJson(idClan));
    }

    // Posiciones de los asistentes de una raid (con distancia al boss)
    @GetMapping("/raids/{id}/encuentro")
    public ResponseEntity<String> encuentro(@PathVariable Integer id) {
        return json(geoRepository.encuentroGeoJson(id));
    }

    // Ubicacion del personaje en el mundo
    @GetMapping("/personajes/{id}/ubicacion")
    public ResponseEntity<String> ubicacionPersonaje(@PathVariable Integer id) {
        return json(geoRepository.ubicacionPersonaje(id));
    }

    // Punto de muerte del jefe (para dibujar el radio de botin)
    @GetMapping("/raids/{id}/boss")
    public ResponseEntity<String> boss(@PathVariable Integer id) {
        return json(geoRepository.bossGeoJson(id));
    }

    // ---- Tablas ----

    // Asistentes dentro del radio de 50u del punto de muerte del jefe
    @GetMapping("/raids/{id}/elegibles-botin")
    public List<Map<String, Object>> elegiblesBotin(@PathVariable Integer id) {
        return geoRepository.elegiblesBotin(id);
    }

    // Asistentes confirmados que quedaron FUERA del radio
    @GetMapping("/raids/{id}/excluidos-botin")
    public List<Map<String, Object>> excluidosBotin(@PathVariable Integer id) {
        return geoRepository.excluidosBotin(id);
    }

    // Tanque lider (el TANQUE inscrito con mayor item level)
    @GetMapping("/raids/{id}/tanque-lider")
    public List<Map<String, Object>> tanqueLider(@PathVariable Integer id) {
        return geoRepository.tanqueLider(id);
    }

    // Healers en la misma region que el tanque lider
    @GetMapping("/raids/{id}/healers-region")
    public List<Map<String, Object>> healersRegion(@PathVariable Integer id) {
        return geoRepository.healersRegion(id);
    }

    // ---- Setear geometrias desde el cliente ----

    @PutMapping("/clanes/{id}/ubicacion")
    public ResponseEntity<?> setUbicacionClan(@PathVariable Integer id, @RequestBody PuntoRequest req) {
        geoRepository.setUbicacionClan(id, req.x, req.y);
        geoRepository.refrescarHeatmap();
        return ResponseEntity.ok("Sede del clan actualizada.");
    }

    @PutMapping("/personajes/{id}/ubicacion")
    public ResponseEntity<?> setUbicacionPersonaje(@PathVariable Integer id, @RequestBody PuntoRequest req) {
        geoRepository.setUbicacionPersonaje(id, req.x, req.y);
        return ResponseEntity.ok("Ubicacion del personaje actualizada.");
    }

    @PutMapping("/raids/{id}/geo")
    public ResponseEntity<?> setGeoRaid(@PathVariable Integer id, @RequestBody GeoRaidRequest req) {
        geoRepository.setGeoRaid(id, req.x, req.y, req.bossX, req.bossY);
        return ResponseEntity.ok("Ubicacion de la raid actualizada.");
    }

    @PutMapping("/inscripciones/{id}/posicion")
    public ResponseEntity<?> setPosicion(@PathVariable Integer id, @RequestBody PuntoRequest req) {
        try {
            geoRepository.setPosicionInscripcion(id, req.x, req.y);
            return ResponseEntity.ok("Posicion registrada.");
        } catch (Exception e) { return ResponseEntity.badRequest().body(ErrorUtil.msg(e)); }
    }

    // Posicion del personaje en una raid (al inscribirse)
    @PutMapping("/raids/{idRaid}/posicion/{idPersonaje}")
    public ResponseEntity<?> setPosicionEnRaid(@PathVariable Integer idRaid,
                                               @PathVariable Integer idPersonaje,
                                               @RequestBody PuntoRequest req) {
        try {
            geoRepository.setPosicionDePersonajeEnRaid(idRaid, idPersonaje, req.x, req.y);
            return ResponseEntity.ok("Posicion registrada.");
        } catch (Exception e) { return ResponseEntity.badRequest().body(ErrorUtil.msg(e)); }
    }

    static class PuntoRequest { public double x; public double y; }
    static class GeoRaidRequest { public double x; public double y; public double bossX; public double bossY; }
}
