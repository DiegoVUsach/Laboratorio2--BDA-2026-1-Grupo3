package usach.cl.laboratorio1.controller;

import java.util.List;
import java.util.Map;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import usach.cl.laboratorio1.repository.GeoRepository;
import usach.cl.laboratorio1.repository.PersonajeRepository;

/**
 * API geoespacial (Lab 2). Entrega/recibe GeoJSON y coordenadas.
 */
@RestController
@RequestMapping("/api/geo")
@CrossOrigin("*")
public class GeoController {

    @Autowired
    private GeoRepository geoRepository;

    @Autowired
    private PersonajeRepository personajeRepository;

    // Clanes mas cercanos a un GPS -> GeoJSON FeatureCollection
    @GetMapping("/clanes/cercanos")
    public ResponseEntity<String> clanesCercanos(@RequestParam double lon,
            @RequestParam double lat,
            @RequestParam(defaultValue = "5") int limit) {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON)
                .body(geoRepository.clanesCercanos(lon, lat, limit));
    }

    // Mapa de calor de clanes mejor rankeados -> GeoJSON
    @GetMapping("/clanes/heatmap")
    public ResponseEntity<String> heatmap() {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON)
                .body(geoRepository.heatmapClanes());
    }

    @PostMapping("/clanes/heatmap/refrescar")
    public ResponseEntity<?> refrescarHeatmap() {
        geoRepository.refrescarHeatmap();
        return ResponseEntity.ok("Heatmap actualizado.");
    }

    // Mapa historico de "Sedes de Poder" de un clan -> GeoJSON
    @GetMapping("/clanes/{id}/sedes-poder")
    public ResponseEntity<String> sedesPoder(@PathVariable Integer id) {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON)
                .body(geoRepository.sedesPoder(id));
    }

    // Regiones del mapa -> GeoJSON (poligonos)
    @GetMapping("/regiones")
    public ResponseEntity<String> regiones() {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON)
                .body(geoRepository.regionesGeoJson());
    }

    // Asistentes elegibles para botin (dentro del radio del boss)
    @GetMapping("/raids/{id}/elegibles-botin")
    public List<Map<String, Object>> elegiblesBotin(@PathVariable Integer id) {
        return geoRepository.elegiblesBotin(id);
    }

    // Healers en la misma region que el tanque lider
    @GetMapping("/raids/{id}/healers-region")
    public List<Map<String, Object>> healersRegion(@PathVariable Integer id) {
        return geoRepository.healersRegion(id);
    }

    // --- Setear geometrias desde el front ---
    @PutMapping("/clanes/{id}/ubicacion")
    public ResponseEntity<?> setUbicacionClan(@PathVariable Integer id, @RequestBody UbicacionClanRequest req) {
        geoRepository.setUbicacionClan(id, req.lon, req.lat, req.x, req.y);
        geoRepository.refrescarHeatmap();
        return ResponseEntity.ok("Ubicacion del clan actualizada.");
    }

    @PutMapping("/raids/{id}/geo")
    public ResponseEntity<?> setGeoRaid(@PathVariable Integer id, @RequestBody GeoRaidRequest req) {
        geoRepository.setGeoRaid(id, req.lon, req.lat, req.bossX, req.bossY);
        return ResponseEntity.ok("Geometria de la raid actualizada.");
    }

    @PutMapping("/inscripciones/{id}/posicion")
    public ResponseEntity<?> setPosicion(@PathVariable Integer id, @RequestBody PosicionRequest req) {
        try {
            geoRepository.setPosicionInscripcion(id, req.x, req.y);
            return ResponseEntity.ok("Posicion registrada.");
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(e.getMessage());
        }
    }

    private boolean esGuildMaster(String username) {
        return personajeRepository.findByUsuario(username).stream()
                .anyMatch(p -> "Guild Master".equals(p.getRolClan()));
    }

    static class UbicacionClanRequest {
        public double lon;
        public double lat;
        public double x;
        public double y;
    }

    static class GeoRaidRequest {
        public double lon;
        public double lat;
        public double bossX;
        public double bossY;
    }

    static class PosicionRequest {
        public double x;
        public double y;
    }
}
