<script setup lang="ts">
import { ref, onMounted, computed, nextTick } from 'vue';
import { clanService, personajeService, raidService, inventarioService, itemService, inscripcionService, notificacionService, geoService, type Clan, type Personaje, type RaidDTO, type InventarioDTO, type InventarioItemDTO, type Item, type HistorialBotin, type RankingEntry, type Notificacion } from '../services/api';
import * as L from 'leaflet';
import 'leaflet/dist/leaflet.css';

const props = defineProps<{ character: any; token: string }>();

// ── State ──
const clanes = ref<Clan[]>([]);
const miembros = ref<Personaje[]>([]);
const miClan = ref<Clan | null>(null);
const loading = ref(true);
const error = ref('');
const success = ref('');

// Crear clan
const showCrear = ref(false);
const nombreClan = ref('');
const clanLat = ref<number | null>(null);
const clanLng = ref<number | null>(null);
let crearMap: L.Map | null = null;
let crearMarker: L.Marker | null = null;

// Unirse a clan
const showUnirse = ref(false);
const clanSeleccionado = ref<number | null>(null);

// Transferir liderazgo
const showTransferir = ref(false);
const nuevoLiderId = ref<number | null>(null);
const transferLat = ref<number | null>(null);
const transferLng = ref<number | null>(null);
let transferMap: L.Map | null = null;
let transferMarker: L.Marker | null = null;

// Ver en mapa
const showMapa = ref(false);
let vistaMap: L.Map | null = null;

// Inventario
const showInventario = ref(false);
const inventario = ref<InventarioDTO | null>(null);
const inventarioItems = ref<InventarioItemDTO[]>([]);
const allItems = ref<Item[]>([]);
const historial = ref<HistorialBotin[]>([]);

// Items / DKP
const showPool = ref(false);
const poolItems = ref<any[]>([]);

// Notificaciones
const showNotificaciones = ref(false);
const notificaciones = ref<Notificacion[]>([]);
const notifCount = ref(0);

// Ranking
const showRanking = ref(false);
const ranking = ref<RankingEntry[]>([]);

// Rol
const showAsignarRol = ref(false);
const miembroSeleccionado = ref<number | null>(null);
const nuevoRol = ref('');
const roles = ['Raider', 'Fundador'];

// ── Computados ──
const esGM = computed(() => props.character.rolClan === 'Guild Master');
const tieneClan = computed(() => props.character.idClan !== null && props.character.idClan !== undefined);
const clanesDisponibles = computed(() => clanes.value.filter(c => c.idClan !== props.character.idClan));

// ── Carga inicial ──
onMounted(async () => {
  await cargarDatos();
  await cargarNotificaciones();
});

async function cargarDatos() {
  loading.value = true;
  error.value = '';
  try {
    clanes.value = await clanService.getAll();
    if (tieneClan.value) {
      miClan.value = clanes.value.find(c => c.idClan === props.character.idClan) || null;
      miembros.value = await clanService.getMiembros(props.character.idClan);
      miembros.value = miembros.value.filter(m => m.idClan === props.character.idClan);
    }
  } catch (e: any) { error.value = e.message; }
  finally { loading.value = false; }
}

async function cargarNotificaciones() {
  try {
    const data = await notificacionService.noLeidas(props.character.idPersonaje);
    notifCount.value = data.count || 0;
  } catch { /* silenciar */ }
}

// ── Fundar Clan ──
function abrirCrear() {
  showCrear.value = true;
  nombreClan.value = '';
  clanLat.value = null;
  clanLng.value = null;
  setTimeout(() => initCrearMap(), 100);
}

function initCrearMap() {
  const el = document.getElementById('crear-clan-map');
  if (!el) return;
  if (crearMap) { crearMap.remove(); crearMap = null; }
  crearMap = L.map(el).setView([-33.45, -70.65], 12);
  L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '© OpenStreetMap'
  }).addTo(crearMap);
  crearMap.on('click', (e: L.LeafletMouseEvent) => {
    clanLat.value = parseFloat(e.latlng.lat.toFixed(6));
    clanLng.value = parseFloat(e.latlng.lng.toFixed(6));
    if (crearMarker) crearMap!.removeLayer(crearMarker);
    const clanSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="30" height="36" viewBox="0 0 30 36"><path d="M15 0C9.5 0 5 4.5 5 10c0 8 10 20 10 20s10-12 10-20C25 4.5 20.5 0 15 0z" fill="#C8963C" stroke="#fff" stroke-width="2"/><circle cx="15" cy="10" r="4" fill="#fff"/></svg>`;
    crearMarker = L.marker(e.latlng, { icon: L.divIcon({ html: clanSvg, className: '', iconSize: [30, 36], iconAnchor: [15, 36] }) }).addTo(crearMap!).bindPopup('Sede del Clan').openPopup();
  });
}

async function fundarClan() {
  if (!nombreClan.value) { error.value = 'Ingresa un nombre para el clan'; return; }
  if (clanLat.value === null || clanLng.value === null) { error.value = 'Haz clic en el mapa para elegir la sede del clan'; return; }
  error.value = ''; success.value = '';
  try {
    await clanService.fundar(props.character.idPersonaje, nombreClan.value);
    // Recargar personaje para obtener el id del nuevo clan
    const updated = await personajeService.getById(props.character.idPersonaje);
    Object.assign(props.character, updated);
    await cargarDatos();
    // Guardar ubicación GPS seleccionada en el mapa
    if (props.character.idClan && clanLat.value !== null && clanLng.value !== null) {
      try {
        await geoService.setUbicacionClan(props.character.idClan, clanLng.value, clanLat.value);
      } catch { /* ubicación opcional */ }
    }
    success.value = 'Clan fundado exitosamente';
    showCrear.value = false;
  } catch (e: any) { error.value = e.message; }
}

// ── Unirse a Clan ──
async function unirseAClan() {
  if (!clanSeleccionado.value) { error.value = 'Selecciona un clan'; return; }
  error.value = ''; success.value = '';
  try {
    await clanService.unirse(props.character.idPersonaje, clanSeleccionado.value);
    success.value = 'Te has unido al clan';
    showUnirse.value = false;
    const updated = await personajeService.getById(props.character.idPersonaje);
    Object.assign(props.character, updated);
    await cargarDatos();
  } catch (e: any) { error.value = e.message; }
}

// ── Salir del Clan ──
async function salirDelClan() {
  if (!confirm('¿Seguro que deseas salir del clan?')) return;
  error.value = ''; success.value = '';
  try {
    await clanService.salir(props.character.idPersonaje);
    success.value = 'Has salido del clan';
    const updated = await personajeService.getById(props.character.idPersonaje);
    Object.assign(props.character, updated);
    miClan.value = null;
    miembros.value = [];
    await cargarDatos();
  } catch (e: any) { error.value = e.message; }
}

// ── Disolver Clan ──
async function disolverClan() {
  if (!miClan.value) return;
  if (!confirm('¿Seguro que quieres DISOLVER el clan? Esta acción es irreversible.')) return;
  error.value = ''; success.value = '';
  try {
    await clanService.disolver(miClan.value.idClan);
    success.value = 'Clan disuelto';
    const updated = await personajeService.getById(props.character.idPersonaje);
    Object.assign(props.character, updated);
    miClan.value = null;
    miembros.value = [];
    await cargarDatos();
  } catch (e: any) { error.value = e.message; }
}

// ── Transferir Liderazgo ──
async function abrirTransferir() {
  showTransferir.value = true;
  nuevoLiderId.value = null;
  transferLat.value = null;
  transferLng.value = null;
  await nextTick();
  setTimeout(() => initTransferMap(), 200);
}

function initTransferMap() {
  const el = document.getElementById('transfer-map');
  if (!el) return;
  if (transferMap) { transferMap.remove(); transferMap = null; }
  transferMap = L.map(el).setView([-33.45, -70.65], 12);
  L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '© OpenStreetMap'
  }).addTo(transferMap);
  transferMap.on('click', (e: L.LeafletMouseEvent) => {
    transferLat.value = parseFloat(e.latlng.lat.toFixed(6));
    transferLng.value = parseFloat(e.latlng.lng.toFixed(6));
    if (transferMarker) transferMap!.removeLayer(transferMarker);
    const flagSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="30" height="36" viewBox="0 0 30 36"><path d="M15 0C9.5 0 5 4.5 5 10c0 8 10 20 10 20s10-12 10-20C25 4.5 20.5 0 15 0z" fill="#ef4444" stroke="#fff" stroke-width="2"/><rect x="12" y="6" width="8" height="6" rx="1" fill="#fff"/></svg>`;
    transferMarker = L.marker(e.latlng, { icon: L.divIcon({ html: flagSvg, className: '', iconSize: [30, 36], iconAnchor: [15, 36] }) }).addTo(transferMap!).bindPopup('Ceremonia de traspaso').openPopup();
  });
}

async function transferirLiderazgo() {
  if (!nuevoLiderId.value || !miClan.value) return;
  if (transferLat.value === null || transferLng.value === null) { error.value = 'Selecciona la ubicación de la ceremonia en el mapa'; return; }
  error.value = ''; success.value = '';
  try {
    await clanService.transferLeadership(miClan.value.idClan, props.character.idPersonaje, nuevoLiderId.value);
    success.value = 'Liderazgo transferido exitosamente';
    showTransferir.value = false;
    const updated = await personajeService.getById(props.character.idPersonaje);
    Object.assign(props.character, updated);
    await cargarDatos();
  } catch (e: any) { error.value = e.message; }
}

// ── Asignar Rol ──
async function asignarRol() {
  if (!miembroSeleccionado.value || !nuevoRol.value) { error.value = 'Selecciona miembro y rol'; return; }
  error.value = ''; success.value = '';
  try {
    await personajeService.asignarRol({ idEjecutor: props.character.idPersonaje, idObjetivo: miembroSeleccionado.value, nuevoRol: nuevoRol.value });
    success.value = 'Rol asignado';
    showAsignarRol.value = false;
    await cargarDatos();
  } catch (e: any) { error.value = e.message; }
}

// ── Mapa general — usa coordenadas reales de PostGIS ──
async function abrirMapa() {
  showMapa.value = true;
  await nextTick();
  setTimeout(async () => {
    const el = document.getElementById('vista-clanes-map');
    if (!el) return;
    if (vistaMap) { vistaMap.remove(); vistaMap = null; }
    vistaMap = L.map(el).setView([-33.45, -70.65], 10);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(vistaMap);
    setTimeout(() => vistaMap?.invalidateSize(), 300);

    const pinSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="28" height="34" viewBox="0 0 28 34"><path d="M14 0C8.5 0 4 4.5 4 10c0 8 10 20 10 20s10-12 10-20C24 4.5 19.5 0 14 0z" fill="#C8963C" stroke="#fff" stroke-width="2"/><rect x="9" y="5" width="10" height="2" fill="#fff" rx="1"/><rect x="9" y="8" width="10" height="2" fill="#fff" rx="1"/><rect x="9" y="11" width="6" height="2" fill="#fff" rx="1"/></svg>`;

    try {
      // Obtener clanes cercanos con coords reales de PostGIS
      const geojson = await geoService.clanesCercanos(-70.65, -33.45, 50);
      const features = geojson?.features ?? [];

      if (features.length > 0) {
        features.forEach((f: any) => {
          if (!f.geometry?.coordinates) return;
          const [lng, lat] = f.geometry.coordinates;
          const { nombre_clan, id_clan, distancia_m } = f.properties;
          const dist = distancia_m ? ` — ${Math.round(distancia_m)}m` : '';
          L.marker([lat, lng], { icon: L.divIcon({ html: pinSvg, className: '', iconSize: [28, 34], iconAnchor: [14, 34] }) })
            .addTo(vistaMap!)
            .bindPopup(`<b>${nombre_clan}</b><br>ID: ${id_clan}${dist}`);
        });
        // Ajustar vista a los marcadores
        const bounds = features
          .filter((f: any) => f.geometry?.coordinates)
          .map((f: any) => [f.geometry.coordinates[1], f.geometry.coordinates[0]] as [number, number]);
        if (bounds.length > 0) vistaMap!.fitBounds(bounds, { padding: [40, 40] });
      } else {
        // Sin coordenadas guardadas: mostrar clanes con posiciones distribuidas y aviso
        clanes.value.forEach((clan, i) => {
          const lat = -33.40 + (i * 0.03);
          const lng = -70.60 + (i * 0.02);
          L.marker([lat, lng], { icon: L.divIcon({ html: pinSvg, className: '', iconSize: [28, 34], iconAnchor: [14, 34] }) })
            .addTo(vistaMap!)
            .bindPopup(`<b>${clan.nombreClan}</b><br><em>Sin ubicación GPS</em>`);
        });
      }
    } catch {
      // Fallback: posiciones estimadas
      clanes.value.forEach((clan, i) => {
        const lat = -33.40 + (i * 0.03);
        const lng = -70.60 + (i * 0.02);
        L.marker([lat, lng], { icon: L.divIcon({ html: pinSvg, className: '', iconSize: [28, 34], iconAnchor: [14, 34] }) })
          .addTo(vistaMap!)
          .bindPopup(`<b>${clan.nombreClan}</b><br><em>Sin ubicación GPS</em>`);
      });
    }
  }, 200);
}

// ── Inventario ──
async function abrirInventario() {
  showInventario.value = true;
  try {
    inventario.value = await inventarioService.getByPersonaje(props.character.idPersonaje);
    inventarioItems.value = await inventarioService.getItemsByPersonaje(props.character.idPersonaje);
    historial.value = await itemService.getHistorial(props.character.idPersonaje);
  } catch (e: any) { error.value = e.message; }
}

// ── Pool de Canje ──
async function abrirPool() {
  showPool.value = true;
  try {
    poolItems.value = await itemService.miPool(props.character.idPersonaje);
  } catch (e: any) { error.value = e.message; }
}

async function canjearItem(idPool: number) {
  error.value = ''; success.value = '';
  try {
    await itemService.canjear(idPool, props.character.idPersonaje);
    success.value = 'Item canjeado exitosamente';
    poolItems.value = await itemService.miPool(props.character.idPersonaje);
  } catch (e: any) { error.value = e.message; }
}

// ── Ranking ──
async function abrirRanking() {
  showRanking.value = true;
  try {
    ranking.value = await itemService.getRanking();
  } catch (e: any) { error.value = e.message; }
}

async function refrescarRanking() {
  try {
    await itemService.refrescarRanking();
    ranking.value = await itemService.getRanking();
    success.value = 'Ranking actualizado';
  } catch (e: any) { error.value = e.message; }
}

// ── Notificaciones ──
async function abrirNotificaciones() {
  showNotificaciones.value = true;
  try {
    notificaciones.value = await notificacionService.mias(props.character.idPersonaje);
  } catch (e: any) { error.value = e.message; }
}

async function marcarLeida(id: number) {
  try {
    await notificacionService.marcarLeida(id);
    const n = notificaciones.value.find(x => x.id_notificacion === id);
    if (n) n.leida = true;
    notifCount.value = Math.max(0, notifCount.value - 1);
  } catch (e: any) { error.value = e.message; }
}

function cerrarModales() {
  showCrear.value = false; showUnirse.value = false; showTransferir.value = false;
  showMapa.value = false; showInventario.value = false; showPool.value = false;
  showRanking.value = false; showNotificaciones.value = false; showAsignarRol.value = false;
}
</script>

<template>
  <div class="clanes-view">
    <!-- Header -->
    <div class="view-header">
      <div>
        <h1>Gestión de Clanes</h1>
        <p class="view-subtitle">Administra tu clan, miembros y recursos</p>
      </div>
      <div class="header-actions">
        <button class="btn-icon" @click="abrirNotificaciones" title="Notificaciones">
          🔔 <span v-if="notifCount > 0" class="badge">{{ notifCount }}</span>
        </button>
        <button class="btn-icon" @click="abrirInventario" title="Inventario">🎒</button>
        <button class="btn-icon" @click="abrirPool" title="Pool de Canje DKP">💎</button>
        <button class="btn-icon" @click="abrirRanking" title="Ranking">🏆</button>
      </div>
    </div>

    <!-- Alertas -->
    <div v-if="error" class="alert alert-error" @click="error = ''">{{ error }}</div>
    <div v-if="success" class="alert alert-success" @click="success = ''">{{ success }}</div>

    <!-- Info del personaje -->
    <div class="info-bar">
      <div class="info-chip"><strong>{{ props.character.nombrePersonaje }}</strong></div>
      <div class="info-chip">{{ props.character.clase }}</div>
      <div class="info-chip">Nivel {{ props.character.nivel }}</div>
      <div class="info-chip">iLvl {{ props.character.itemLevel }}</div>
      <div class="info-chip dkp">{{ props.character.puntosDkpActuales }} DKP</div>
    </div>

    <!-- Sin clan -->
    <div v-if="!tieneClan" class="section">
      <div class="empty-state">
        <div class="empty-icon">⚔️</div>
        <h3>No perteneces a ningún clan</h3>
        <p>Funda tu propio clan o únete a uno existente</p>
        <div class="empty-actions">
          <button class="btn-primary" @click="abrirCrear">Fundar Clan</button>
          <button class="btn-secondary" @click="showUnirse = true">Unirse a un Clan</button>
          <button class="btn-secondary" @click="abrirMapa">🗺️ Ver Mapa de Clanes</button>
        </div>
      </div>
    </div>

    <!-- Con clan -->
    <div v-else class="section">
      <div class="clan-header-card">
        <div class="clan-name-row">
          <h2>{{ miClan?.nombreClan || 'Mi Clan' }}</h2>
          <span class="role-badge" :class="esGM ? 'gm' : 'member'">{{ props.character.rolClan }}</span>
        </div>
        <div class="clan-actions">
          <button class="btn-secondary" @click="abrirMapa">🗺️ Mapa</button>
          <button v-if="esGM" class="btn-secondary" @click="abrirTransferir">👑 Transferir Liderazgo</button>
          <button v-if="esGM" class="btn-secondary" @click="showAsignarRol = true">📋 Asignar Rol</button>
          <button class="btn-danger" @click="salirDelClan">Salir del Clan</button>
          <button v-if="esGM" class="btn-danger" @click="disolverClan">Disolver Clan</button>
        </div>
      </div>

      <!-- Miembros -->
      <h3 class="section-title">Miembros del Clan</h3>
      <div class="members-grid">
        <div v-for="m in miembros" :key="m.idPersonaje" class="member-card">
          <div class="member-name">{{ m.nombrePersonaje }}</div>
          <div class="member-info">
            <span>{{ m.clase }}</span>
            <span>Nivel {{ m.nivel }}</span>
            <span class="member-role">{{ m.rolClan }}</span>
          </div>
        </div>
        <div v-if="miembros.length === 0" class="empty-small">No hay miembros registrados</div>
      </div>

      <!-- Lista de todos los clanes -->
      <h3 class="section-title" style="margin-top: 32px;">Todos los Clanes</h3>
      <div class="clanes-list">
        <div v-for="c in clanes" :key="c.idClan" class="clan-list-item" :class="{ 'my-clan': c.idClan === props.character.idClan }">
          <span class="clan-list-name">{{ c.nombreClan }}</span>
          <span class="clan-list-id">ID #{{ c.idClan }}</span>
        </div>
      </div>
    </div>

    <!-- ==================== MODALES ==================== -->

    <!-- Modal: Fundar Clan -->
    <div v-if="showCrear" class="modal-overlay" @click.self="showCrear = false">
      <div class="modal modal-lg">
        <h3>Fundar Nuevo Clan</h3>
        <label>Nombre del Clan</label>
        <input v-model="nombreClan" type="text" placeholder="Nombre épico..." maxlength="50">
        <label>Ubicación de la Sede (haz clic en el mapa)</label>
        <div id="crear-clan-map" class="map-container"></div>
        <p v-if="clanLat !== null" class="coords-display">📍 {{ clanLat }}, {{ clanLng }}</p>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showCrear = false">Cancelar</button>
          <button class="btn-primary" @click="fundarClan">Fundar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Unirse -->
    <div v-if="showUnirse" class="modal-overlay" @click.self="showUnirse = false">
      <div class="modal">
        <h3>Unirse a un Clan</h3>
        <label>Selecciona un Clan</label>
        <select v-model="clanSeleccionado">
          <option :value="null" disabled>-- Elige un clan --</option>
          <option v-for="c in clanesDisponibles" :key="c.idClan" :value="c.idClan">{{ c.nombreClan }}</option>
        </select>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showUnirse = false">Cancelar</button>
          <button class="btn-primary" @click="unirseAClan">Unirse</button>
        </div>
      </div>
    </div>

    <!-- Modal: Transferir Liderazgo -->
    <div v-if="showTransferir" class="modal-overlay" @click.self="showTransferir = false">
      <div class="modal modal-lg">
        <h3>Transferir Liderazgo</h3>
        <label>Nuevo Líder</label>
        <select v-model="nuevoLiderId">
          <option :value="null" disabled>-- Elige un miembro --</option>
          <option v-for="m in miembros.filter(x => x.idPersonaje !== props.character.idPersonaje)" :key="m.idPersonaje" :value="m.idPersonaje">{{ m.nombrePersonaje }} ({{ m.clase }})</option>
        </select>
        <label>Ubicación de la Ceremonia de Traspaso</label>
        <div id="transfer-map" class="map-container"></div>
        <p v-if="transferLat !== null" class="coords-display">📍 {{ transferLat }}, {{ transferLng }}</p>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showTransferir = false">Cancelar</button>
          <button class="btn-primary" @click="transferirLiderazgo">Transferir</button>
        </div>
      </div>
    </div>

    <!-- Modal: Asignar Rol -->
    <div v-if="showAsignarRol" class="modal-overlay" @click.self="showAsignarRol = false">
      <div class="modal">
        <h3>Asignar Rol</h3>
        <label>Miembro</label>
        <select v-model="miembroSeleccionado">
          <option :value="null" disabled>-- Elige --</option>
          <option v-for="m in miembros.filter(x => x.idPersonaje !== props.character.idPersonaje)" :key="m.idPersonaje" :value="m.idPersonaje">{{ m.nombrePersonaje }}</option>
        </select>
        <label>Nuevo Rol</label>
        <select v-model="nuevoRol">
          <option value="" disabled>-- Elige --</option>
          <option v-for="r in roles" :key="r" :value="r">{{ r }}</option>
        </select>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showAsignarRol = false">Cancelar</button>
          <button class="btn-primary" @click="asignarRol">Asignar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Mapa de Clanes -->
    <div v-if="showMapa" class="modal-overlay" @click.self="showMapa = false">
      <div class="modal modal-xl">
        <h3>Mapa de Clanes</h3>
        <div id="vista-clanes-map" class="map-container-lg"></div>
        <div class="modal-actions">
          <button class="btn-secondary" @click="showMapa = false">Cerrar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Inventario -->
    <div v-if="showInventario" class="modal-overlay" @click.self="showInventario = false">
      <div class="modal modal-lg">
        <h3>Inventario de {{ props.character.nombrePersonaje }}</h3>
        <div v-if="inventario" class="equip-grid">
          <div class="equip-slot">
            <span class="equip-label">Armadura</span>
            <span class="equip-name">{{ inventario.nombreArmadura || '— vacío —' }}</span>
            <span v-if="inventario.nivelArmadura" class="equip-lvl">Nivel {{ inventario.nivelArmadura }}</span>
          </div>
          <div class="equip-slot">
            <span class="equip-label">Arma</span>
            <span class="equip-name">{{ inventario.nombreArma || '— vacío —' }}</span>
            <span v-if="inventario.nivelArma" class="equip-lvl">Nivel {{ inventario.nivelArma }}</span>
          </div>
          <div class="equip-slot">
            <span class="equip-label">Accesorio</span>
            <span class="equip-name">{{ inventario.nombreAccesorio || '— vacío —' }}</span>
            <span v-if="inventario.nivelAccesorio" class="equip-lvl">Nivel {{ inventario.nivelAccesorio }}</span>
          </div>
        </div>

        <h4 style="margin-top: 24px; color: var(--text-dim);">Items en Inventario</h4>
        <div class="items-table-wrap">
          <table class="data-table">
            <thead><tr><th>Item</th><th>Rareza</th><th>Tipo</th><th>Nivel</th></tr></thead>
            <tbody>
              <tr v-for="it in inventarioItems" :key="it.idItem">
                <td>{{ it.nombreItem }}</td>
                <td><span class="rarity" :class="it.rareza.toLowerCase()">{{ it.rareza }}</span></td>
                <td>{{ it.tipo }}</td>
                <td>{{ it.nivel }}</td>
              </tr>
              <tr v-if="inventarioItems.length === 0"><td colspan="4" class="empty-cell">Sin items</td></tr>
            </tbody>
          </table>
        </div>

        <h4 style="margin-top: 24px; color: var(--text-dim);">Historial de Botín</h4>
        <div class="items-table-wrap">
          <table class="data-table">
            <thead><tr><th>Item</th><th>Personaje</th><th>Fecha</th></tr></thead>
            <tbody>
              <tr v-for="h in historial" :key="h.idEntrega">
                <td>{{ h.nombreItem }}</td>
                <td>{{ h.nombrePersonaje }}</td>
                <td>{{ new Date(h.fechaEntrega).toLocaleDateString() }}</td>
              </tr>
              <tr v-if="historial.length === 0"><td colspan="3" class="empty-cell">Sin historial</td></tr>
            </tbody>
          </table>
        </div>

        <div class="modal-actions">
          <button class="btn-secondary" @click="showInventario = false">Cerrar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Pool de Canje -->
    <div v-if="showPool" class="modal-overlay" @click.self="showPool = false">
      <div class="modal modal-lg">
        <h3>Pool de Canje DKP</h3>
        <p class="pool-dkp">DKP disponibles: <strong>{{ props.character.puntosDkpActuales }}</strong></p>
        <div class="items-table-wrap">
          <table class="data-table">
            <thead><tr><th>Item</th><th>Rareza</th><th>Costo DKP</th><th></th></tr></thead>
            <tbody>
              <tr v-for="p in poolItems" :key="p.idPool || p.id_pool">
                <td>{{ p.nombreItem || p.nombre_item }}</td>
                <td><span class="rarity" :class="(p.rareza || '').toLowerCase()">{{ p.rareza }}</span></td>
                <td>{{ p.costoDkp || p.costo_dkp }}</td>
                <td><button class="btn-sm" @click="canjearItem(p.idPool || p.id_pool)">Canjear</button></td>
              </tr>
              <tr v-if="poolItems.length === 0"><td colspan="4" class="empty-cell">No hay items disponibles</td></tr>
            </tbody>
          </table>
        </div>
        <div class="modal-actions">
          <button class="btn-secondary" @click="showPool = false">Cerrar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Ranking -->
    <div v-if="showRanking" class="modal-overlay" @click.self="showRanking = false">
      <div class="modal modal-lg">
        <div style="display: flex; justify-content: space-between; align-items: center;">
          <h3>Ranking de Jugadores</h3>
          <button class="btn-sm" @click="refrescarRanking">🔄 Refrescar</button>
        </div>
        <div class="items-table-wrap">
          <table class="data-table">
            <thead><tr><th>#</th><th>Personaje</th><th>Clan</th><th>Asistidas</th><th>Ausencias</th><th>DKP</th><th>Perfecta</th></tr></thead>
            <tbody>
              <tr v-for="(r, i) in ranking" :key="r.id_personaje">
                <td>{{ i + 1 }}</td>
                <td>{{ r.nombre_personaje }}</td>
                <td>{{ r.nombre_clan }}</td>
                <td>{{ r.raids_asistidas }}</td>
                <td>{{ r.ausencias }}</td>
                <td>{{ r.contribucion_dkp }}</td>
                <td>{{ r.asistencia_perfecta ? '✅' : '❌' }}</td>
              </tr>
              <tr v-if="ranking.length === 0"><td colspan="7" class="empty-cell">Sin datos</td></tr>
            </tbody>
          </table>
        </div>
        <div class="modal-actions">
          <button class="btn-secondary" @click="showRanking = false">Cerrar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Notificaciones -->
    <div v-if="showNotificaciones" class="modal-overlay" @click.self="showNotificaciones = false">
      <div class="modal modal-lg">
        <h3>Notificaciones</h3>
        <div class="notif-list">
          <div v-for="n in notificaciones" :key="n.id_notificacion" class="notif-item" :class="{ unread: !n.leida }">
            <div class="notif-content">
              <span class="notif-type">{{ n.tipo }}</span>
              <p>{{ n.mensaje }}</p>
              <span class="notif-date">{{ new Date(n.fecha).toLocaleString() }}</span>
            </div>
            <button v-if="!n.leida" class="btn-sm" @click="marcarLeida(n.id_notificacion)">Marcar leída</button>
          </div>
          <div v-if="notificaciones.length === 0" class="empty-small">Sin notificaciones</div>
        </div>
        <div class="modal-actions">
          <button class="btn-secondary" @click="showNotificaciones = false">Cerrar</button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.clanes-view { padding: 32px; max-width: 1200px; margin: 0 auto; overflow-y: auto; height: 100vh; }

.view-header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 24px; }
.view-header h1 { font-size: 28px; margin-bottom: 4px; }
.view-subtitle { color: var(--text-dim); font-size: 15px; }
.header-actions { display: flex; gap: 8px; }
.btn-icon { background: var(--bg-card); border: 1px solid var(--border); color: var(--text); padding: 10px 14px; border-radius: 10px; cursor: pointer; font-size: 18px; position: relative; transition: all 0.2s; }
.btn-icon:hover { background: rgba(0,0,0,0.1); }
.badge { position: absolute; top: -4px; right: -4px; background: var(--red); color: var(--text); font-size: 11px; width: 20px; height: 20px; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-weight: 700; }

.alert { padding: 12px 16px; border-radius: 10px; margin-bottom: 16px; font-size: 14px; cursor: pointer; font-weight: 500; }
.alert-error { background: rgba(239,68,68,0.1); color: #fca5a5; border: 1px solid rgba(239,68,68,0.2); }
.alert-success { background: rgba(16,185,129,0.1); color: #86efac; border: 1px solid rgba(16,185,129,0.2); }

.info-bar { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 24px; }
.info-chip { background: var(--bg-card); border: 1px solid var(--border); padding: 8px 16px; border-radius: 8px; font-size: 14px; color: var(--text-dim); }
.info-chip.dkp { color: var(--legendary); border-color: rgba(234,179,8,0.3); }

.section { margin-bottom: 32px; }

.empty-state { text-align: center; padding: 60px 20px; background: var(--bg-card); border: 1px solid var(--border); border-radius: 16px; }
.empty-icon { font-size: 56px; margin-bottom: 16px; }
.empty-state h3 { font-size: 22px; margin-bottom: 8px; }
.empty-state p { color: var(--text-dim); margin-bottom: 24px; }
.empty-actions { display: flex; gap: 12px; justify-content: center; flex-wrap: wrap; }

.clan-header-card { background: var(--bg-card); border: 1px solid var(--border); border-radius: 16px; padding: 24px; margin-bottom: 24px; }
.clan-name-row { display: flex; align-items: center; gap: 12px; margin-bottom: 16px; }
.clan-name-row h2 { font-size: 24px; }
.role-badge { padding: 4px 12px; border-radius: 6px; font-size: 12px; font-weight: 700; text-transform: uppercase; }
.role-badge.gm { background: rgba(234,179,8,0.15); color: var(--legendary); border: 1px solid rgba(234,179,8,0.3); }
.role-badge.member { background: rgba(99,102,241,0.15); color: #a5b4fc; border: 1px solid rgba(99,102,241,0.3); }
.clan-actions { display: flex; flex-wrap: wrap; gap: 8px; }

.section-title { font-size: 18px; margin-bottom: 16px; color: var(--text-dim); font-weight: 600; }

.members-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 12px; }
.member-card { background: var(--bg-card); border: 1px solid var(--border); border-radius: 12px; padding: 16px; }
.member-name { font-weight: 600; font-size: 16px; margin-bottom: 8px; }
.member-info { display: flex; flex-wrap: wrap; gap: 8px; font-size: 13px; color: var(--text-dim); }
.member-role { color: var(--primary); font-weight: 600; }
.empty-small { color: var(--text-dim); font-size: 14px; text-align: center; padding: 24px; }

.clanes-list { display: flex; flex-direction: column; gap: 8px; }
.clan-list-item { display: flex; justify-content: space-between; align-items: center; background: var(--bg-card); border: 1px solid var(--border); padding: 14px 20px; border-radius: 10px; }
.clan-list-item.my-clan { border-color: var(--primary); background: rgba(99,102,241,0.05); }
.clan-list-name { font-weight: 600; }
.clan-list-id { color: var(--text-dim); font-size: 13px; }

/* Modales */
.modal-overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.7); display: flex; align-items: center; justify-content: center; z-index: 1000; backdrop-filter: blur(4px); }
.modal { background: var(--bg-dark); border: 1px solid var(--border); border-radius: 16px; padding: 32px; width: 440px; max-height: 90vh; overflow-y: auto; box-shadow: 0 25px 50px -12px rgba(0,0,0,0.5); }
.modal-lg { width: 600px; }
.modal-xl { width: 800px; }
.modal h3 { margin-bottom: 20px; font-size: 22px; }
.modal label { display: block; font-size: 12px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; margin: 16px 0 8px; }
.modal input, .modal select { width: 100%; background: #ffffff; border: 1px solid var(--border); color: var(--text); padding: 12px; border-radius: 8px; font-size: 14px; outline: none; font-family: inherit; }
.modal input:focus, .modal select:focus { border-color: var(--primary); }
.modal select option { background: var(--bg-dark); color: var(--text); }
.modal-actions { display: flex; gap: 12px; margin-top: 24px; }

.map-container { height: 250px; border-radius: 12px; overflow: hidden; border: 1px solid var(--border); margin-top: 4px; }
.map-container-lg { height: 400px; border-radius: 12px; overflow: hidden; border: 1px solid var(--border); }
.coords-display { color: var(--green); font-size: 14px; margin-top: 8px; font-weight: 500; }

.btn-primary { background: var(--gold); color: white; border: none; padding: 10px 20px; border-radius: 8px; font-weight: 700; cursor: pointer; font-size: 14px; font-family: "Nunito", sans-serif; } .btn-primary:hover { background: var(--gold-dim); }
.btn-primary:hover { background: var(--primary-hover); }
.btn-secondary { background: rgba(0,0,0,0.05); color: var(--text); border: 1px solid var(--border); padding: 10px 16px; border-radius: 8px; font-weight: 600; cursor: pointer; transition: all 0.2s; font-size: 14px; }
.btn-secondary:hover { background: rgba(0,0,0,0.1); }
.btn-danger { background: rgba(239,68,68,0.1); color: #fca5a5; border: 1px solid rgba(239,68,68,0.2); padding: 10px 16px; border-radius: 8px; font-weight: 600; cursor: pointer; font-size: 14px; }
.btn-danger:hover { background: rgba(239,68,68,0.2); }
.btn-cancel { flex: 1; padding: 12px; background: transparent; border: 1px solid var(--border); color: var(--text-dim); border-radius: 8px; cursor: pointer; font-size: 14px; font-weight: 600; }
.btn-sm { background: var(--primary); color: var(--text); border: none; padding: 6px 14px; border-radius: 6px; font-size: 13px; font-weight: 600; cursor: pointer; }

/* Tablas */
.items-table-wrap { overflow-x: auto; margin-top: 12px; }
.data-table { width: 100%; border-collapse: collapse; }
.data-table th { text-align: left; padding: 10px 12px; font-size: 12px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; border-bottom: 1px solid var(--border); }
.data-table td { padding: 10px 12px; font-size: 14px; border-bottom: 1px solid rgba(0,0,0,0.05); }
.empty-cell { text-align: center; color: var(--text-dim); }
.rarity { padding: 2px 8px; border-radius: 4px; font-size: 12px; font-weight: 700; text-transform: uppercase; }
.rarity.legendario, .rarity.legendary { color: var(--legendary); background: rgba(234,179,8,0.1); }
.rarity.epico, .rarity.epic { color: var(--epic); background: rgba(168,85,247,0.1); }
.rarity.raro, .rarity.rare { color: var(--rare); background: rgba(59,130,246,0.1); }
.rarity.comun, .rarity.common { color: var(--common); background: rgba(148,163,184,0.1); }

/* Equipamiento */
.equip-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; }
.equip-slot { background: rgba(255,255,255,0.03); border: 1px solid var(--border); border-radius: 12px; padding: 16px; text-align: center; }
.equip-label { display: block; font-size: 11px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; margin-bottom: 8px; }
.equip-name { display: block; font-weight: 600; margin-bottom: 4px; }
.equip-lvl { font-size: 13px; color: var(--primary); }

/* Pool DKP */
.pool-dkp { color: var(--legendary); font-size: 16px; margin-bottom: 16px; }

/* Notificaciones */
.notif-list { display: flex; flex-direction: column; gap: 8px; max-height: 400px; overflow-y: auto; }
.notif-item { display: flex; justify-content: space-between; align-items: flex-start; background: rgba(255,255,255,0.03); border: 1px solid var(--border); border-radius: 10px; padding: 14px; }
.notif-item.unread { border-color: var(--primary); background: rgba(99,102,241,0.05); }
.notif-content { flex: 1; }
.notif-type { font-size: 11px; color: var(--primary); font-weight: 700; text-transform: uppercase; }
.notif-content p { margin: 4px 0; font-size: 14px; }
.notif-date { font-size: 12px; color: var(--text-dim); }
</style>




