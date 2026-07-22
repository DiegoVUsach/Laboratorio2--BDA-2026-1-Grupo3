<script setup lang="ts">
/**
 * Mapa del mundo virtual "Aethermoor" (Lab 2).
 * Leaflet en modo L.CRS.Simple: plano cartesiano del juego, sin mapas de
 * calles ni tiles externos. El mundo mide 300 x 200 metros y las regiones
 * son los poligonos que entrega PostGIS como GeoJSON.
 */
import { ref, onMounted, onBeforeUnmount, watch, nextTick } from 'vue';
import * as L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import 'leaflet.heat';
import { geoService } from '../services/api';
import type { WorldMarker } from '../types/world';

const props = withDefaults(defineProps<{
  markers?: WorldMarker[];
  heatPoints?: { x: number; y: number; intensidad: number }[];
  pickable?: boolean;
  height?: string;
  showRegions?: boolean;
}>(), { markers: () => [], heatPoints: () => [], pickable: false, height: '520px', showRegions: true });

const emit = defineEmits<{ (e: 'pick', p: { x: number; y: number }): void }>();

const WORLD_W = 300, WORLD_H = 200;
const el = ref<HTMLDivElement | null>(null);
let map: L.Map | null = null;
let layerRegiones: L.LayerGroup | null = null;
let layerMarkers: L.LayerGroup | null = null;
let pickMarker: L.Marker | null = null;
let heatLayer: any = null;
const coords = ref<{ x: number; y: number } | null>(null);

const terreno: Record<string, { fill: string; borde: string }> = {
  bosque:   { fill: '#5f8f4e', borde: '#3f6634' },
  pantano:  { fill: '#6d7f57', borde: '#4c5a3d' },
  nieve:    { fill: '#dcecf5', borde: '#a3c3d4' },
  ciudad:   { fill: '#e2cb8d', borde: '#b39a58' },
  desierto: { fill: '#eddaa6', borde: '#c4ab6e' },
  abismo:   { fill: '#6a5c80', borde: '#453a56' },
  ceniza:   { fill: '#a89791', borde: '#7a6a63' },
  estepa:   { fill: '#c9ba86', borde: '#9c8e5f' },
  costa:    { fill: '#a9d2de', borde: '#79a8b6' },
  llanura:  { fill: '#bcc98f', borde: '#8fa065' },
};

// Glifos dibujados en un lienzo de 24x24, siempre centrados en (12,12)
const GLIFOS: Record<string, string> = {
  clan:    '<path d="M12 4 L19 20 H5 Z" fill="#fff"/>',
  raid:    '<path d="M12 3 L15 12 L12 21 L9 12 Z" fill="#fff"/>',
  boss:    '<path d="M12 3 L20 12 L12 21 L4 12 Z" fill="#fff"/>',
  jugador: '<circle cx="12" cy="12" r="5.5" fill="#fff"/>',
  yo:      '<circle cx="12" cy="12" r="5.5" fill="#fff"/><circle cx="12" cy="12" r="2.4" fill="currentColor"/>',
  sede:    '<path d="M5 20 V11 L12 5 L19 11 V20 Z" fill="#fff"/>',
  pick:    '<circle cx="12" cy="12" r="5.5" fill="#fff"/>',
  lider:   '<path d="M12 4 L18.5 7 v5.5 c0 3.8-2.7 6-6.5 7.5 -3.8-1.5-6.5-3.7-6.5-7.5 V7 Z" fill="#fff"/>',
};

function iconoDe(m: WorldMarker): L.DivIcon {
  const color = m.color || '#a9791f';
  const S = m.highlight ? 34 : 26;   // lado del icono en px
  const c = S / 2;                   // centro exacto
  const k = (S * 0.62) / 24;         // escala del glifo de 24x24
  const off = (S - 24 * k) / 2;      // desplazamiento para centrarlo
  const glifo = GLIFOS[m.kind || 'clan'] || GLIFOS.clan;
  const anillo = m.highlight
    ? `<circle cx="${c}" cy="${c}" r="${c - 1.2}" fill="none" stroke="#ffffff" stroke-width="2.4"/>
       <circle cx="${c}" cy="${c}" r="${c - 3.4}" fill="none" stroke="${color}" stroke-width="1.6"/>`
    : '';
  return L.divIcon({
    className: 'world-pin',
    iconSize: [S, S],
    iconAnchor: [c, c],
    popupAnchor: [0, -c],
    html: `<svg width="${S}" height="${S}" viewBox="0 0 ${S} ${S}" style="color:${color}">
             <circle cx="${c}" cy="${c}" r="${c - 4.5}" fill="${color}" stroke="#ffffff" stroke-width="2"/>
             <g transform="translate(${off},${off}) scale(${k})">${glifo}</g>
             ${anillo}
           </svg>`,
  });
}

async function dibujarRegiones() {
  if (!map || !props.showRegions || !layerRegiones) return;
  layerRegiones.clearLayers();
  let fc: any;
  try { fc = await geoService.regiones(); } catch { return; }
  (fc?.features || []).forEach((f: any) => {
    const t = terreno[f.properties?.tipo] || terreno.llanura;
    const poly = L.geoJSON(f, {
      pane: 'paneRegiones',
      style: { fillColor: t.fill, fillOpacity: 0.85, color: t.borde, weight: 1.6 },
    });
    poly.addTo(layerRegiones!);
    const centro = poly.getBounds().getCenter();
    L.marker(centro, {
      interactive: false,
      pane: 'paneEtiquetas',
      icon: L.divIcon({
        className: '',
        iconSize: [130, 16],
        iconAnchor: [65, 8],
        html: `<div class="region-label">${f.properties?.nombre || ''}</div>`,
      }),
    }).addTo(layerRegiones!);
  });
}

function dibujarHeat() {
  if (!map) return;
  if (heatLayer) { map.removeLayer(heatLayer); heatLayer = null; }
  if (!props.heatPoints || props.heatPoints.length === 0) return;
  const puntos = props.heatPoints.map(p => [p.y, p.x, Math.max(0.05, Math.min(1, p.intensidad))]);
  heatLayer = (L as any).heatLayer(puntos, {
    radius: 70,
    blur: 45,
    minOpacity: 0.35,
    max: 1.0,
    gradient: { 0.15: '#1f6feb', 0.35: '#2f8f3e', 0.55: '#f9a825', 0.75: '#ef6c00', 1.0: '#c62828' },
  });
  heatLayer.addTo(map);
}

function dibujarMarkers() {
  if (!map || !layerMarkers) return;
  layerMarkers.clearLayers();
  props.markers.forEach(m => {
    if (m.radius) {
      L.circle(L.latLng(m.y, m.x), {
        pane: 'paneCirculos',
        radius: m.radius,
        color: m.radiusColor || '#c62828',
        fillColor: m.radiusColor || '#c62828',
        fillOpacity: m.radiusOpacity ?? 0.22,
        weight: 2.5,
        dashArray: m.radiusSolido ? undefined : '5 4',
      }).addTo(layerMarkers!);
    }
  });
  props.markers.forEach(m => {
    const mk = L.marker(L.latLng(m.y, m.x), { icon: iconoDe(m), zIndexOffset: m.highlight ? 800 : 0 })
      .addTo(layerMarkers!);
    mk.bindTooltip(m.label, {
      direction: 'top',
      offset: [0, -14],
      permanent: !!m.permanent,
      className: m.permanent ? 'pin-label' : '',
    });
    if (m.popup) mk.bindPopup(m.popup);
  });
}

function init() {
  if (!el.value || map) return;
  const bounds = L.latLngBounds(L.latLng(0, 0), L.latLng(WORLD_H, WORLD_W));
  map = L.map(el.value, {
    crs: L.CRS.Simple,
    minZoom: -1, maxZoom: 4,
    attributionControl: false,
    maxBounds: bounds.pad(0.35),
  });
  map.fitBounds(bounds);

  // Orden de dibujo explicito: las regiones se cargan de forma asincrona, asi
  // que sin paneles terminaban tapando los circulos de radio.
  map.createPane('paneRegiones');   map.getPane('paneRegiones')!.style.zIndex = '350';
  map.createPane('paneEtiquetas');  map.getPane('paneEtiquetas')!.style.zIndex = '380';
  map.createPane('paneCirculos');   map.getPane('paneCirculos')!.style.zIndex = '450';

  L.rectangle(bounds, { color: '#8a7248', weight: 2.5, fill: false, dashArray: '2 6', pane: 'paneRegiones' }).addTo(map);
  layerRegiones = L.layerGroup().addTo(map);
  layerMarkers = L.layerGroup().addTo(map);
  dibujarRegiones();
  dibujarHeat();
  dibujarMarkers();
  if (props.pickable) {
    map.on('click', (e: L.LeafletMouseEvent) => {
      const x = Math.round(e.latlng.lng), y = Math.round(e.latlng.lat);
      if (x < 0 || x > WORLD_W || y < 0 || y > WORLD_H) return;
      coords.value = { x, y };
      if (pickMarker) map!.removeLayer(pickMarker);
      pickMarker = L.marker(e.latlng, {
        icon: iconoDe({ x, y, label: 'Aqui', kind: 'pick', color: '#1f6feb' }),
      }).addTo(map!);
      emit('pick', { x, y });
    });
  }
  setTimeout(() => map?.invalidateSize(), 250);
}

onMounted(async () => { await nextTick(); setTimeout(init, 120); });
onBeforeUnmount(() => { map?.remove(); map = null; });
watch(() => props.markers, () => dibujarMarkers(), { deep: true });
watch(() => props.heatPoints, () => { dibujarHeat(); dibujarMarkers(); }, { deep: true });
</script>

<template>
  <div class="world-wrap">
    <div ref="el" class="world-map" :style="{ height }"></div>
    <div class="world-foot">
      <span v-if="pickable" class="world-hint">Haz clic en el mapa para elegir la ubicacion</span>
      <span v-if="coords" class="world-coords">Coordenadas: {{ coords.x }}, {{ coords.y }}</span>
      <span class="world-scale">Aethermoor — 300 x 200 metros</span>
    </div>
  </div>
</template>

<style scoped>
.world-wrap { display: flex; flex-direction: column; gap: 6px; }
.world-map {
  width: 100%;
  border-radius: 10px;
  overflow: hidden;
  background: radial-gradient(circle at 50% 45%, #f7f0dd 0%, #e4d7b8 100%);
  border: 1px solid var(--border);
  z-index: 0;
}
.world-foot { display: flex; gap: 14px; flex-wrap: wrap; font-size: 12px; color: var(--text-dim); align-items: center; }
.world-coords { font-weight: 700; color: var(--gold); }
.world-scale { margin-left: auto; font-style: italic; }
</style>

<style>
.region-label {
  text-align: center;
  font-family: 'Cinzel', serif;
  font-size: 11px;
  font-weight: 700;
  color: #3a3123;
  text-shadow: 0 1px 2px rgba(255,255,255,0.95), 0 0 6px rgba(255,255,255,0.8);
  pointer-events: none;
  letter-spacing: 0.4px;
  white-space: nowrap;
}
.leaflet-container { background: transparent !important; }
.world-pin { background: transparent; border: none; }
.leaflet-tooltip.pin-label {
  background: rgba(255,255,255,0.92);
  border: 1px solid #cbbf9f;
  color: #3a3123;
  font-size: 11px;
  font-weight: 600;
  padding: 2px 7px;
  box-shadow: none;
}
.leaflet-tooltip.pin-label::before { display: none; }
</style>
