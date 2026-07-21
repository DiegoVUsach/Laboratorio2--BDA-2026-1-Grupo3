<script setup lang="ts">
import { ref, onMounted, computed, nextTick } from 'vue';
import { raidService, inscripcionService, type RaidDTO } from '../services/api';
import * as L from 'leaflet';
import 'leaflet/dist/leaflet.css';

const props = defineProps<{ character: any; token: string }>();

// ── State ──
const raids = ref<RaidDTO[]>([]);
const loading = ref(true);
const error = ref('');
const success = ref('');

// Crear raid
const showCrear = ref(false);
const newRaid = ref({
  idClan: 0,
  nombreRaid: '',
  fechaRaid: '',
  itemLevelMinimo: 0,
  tanques: 0,
  healers: 0,
  dps: 0,
  latitud: null as number | null,
  longitud: null as number | null,
});
let crearMap: L.Map | null = null;
let crearMarker: L.Marker | null = null;

// Inscribirse
const showInscribirse = ref(false);
const raidInscripcion = ref<RaidDTO | null>(null);
const rolEnRaid = ref('');
const rolesRaid = ['Tanque', 'Healer', 'DPS'];

// Detalle raid
const showDetalle = ref(false);
const raidDetalle = ref<RaidDTO | null>(null);
const inscripciones = ref<any[]>([]);

// Mapa de raids
const showMapaRaids = ref(false);
let raidsMap: L.Map | null = null;

const esGM = computed(() => props.character.rolClan === 'Guild Master');
const tieneClan = computed(() => props.character.idClan !== null && props.character.idClan !== undefined);

// ── Cargar raids ──
onMounted(async () => {
  await cargarRaids();
});

async function cargarRaids() {
  loading.value = true;
  error.value = '';
  try {
    raids.value = await raidService.getCalendario();
  } catch (e: any) { error.value = e.message; }
  finally { loading.value = false; }
}

// ── Crear Raid ──
async function abrirCrear() {
  showCrear.value = true;
  newRaid.value = {
    idClan: props.character.idClan || 0,
    nombreRaid: '',
    fechaRaid: '',
    itemLevelMinimo: 0,
    tanques: 1,
    healers: 1,
    dps: 3,
    latitud: null,
    longitud: null,
  };
  await nextTick();
  setTimeout(() => initCrearMap(), 200);
}

function initCrearMap() {
  const el = document.getElementById('crear-raid-map');
  if (!el) return;
  if (crearMap) { crearMap.remove(); crearMap = null; }
  crearMap = L.map(el).setView([-33.45, -70.65], 12);
  L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '© OpenStreetMap'
  }).addTo(crearMap);
  setTimeout(() => crearMap?.invalidateSize(), 300);
  crearMap.on('click', (e: L.LeafletMouseEvent) => {
    newRaid.value.latitud = parseFloat(e.latlng.lat.toFixed(6));
    newRaid.value.longitud = parseFloat(e.latlng.lng.toFixed(6));
    if (crearMarker) crearMap!.removeLayer(crearMarker);
    // Círculo de 50 unidades de radio (proximidad loot)
    L.circle(e.latlng, { radius: 50, color: '#ef4444', fillColor: '#ef4444', fillOpacity: 0.15, weight: 2 }).addTo(crearMap!);
    const raidSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="28" height="34" viewBox="0 0 28 34"><path d="M14 0C8.5 0 4 4.5 4 10c0 8 10 20 10 20s10-12 10-20C24 4.5 19.5 0 14 0z" fill="#ef4444" stroke="#fff" stroke-width="2"/><circle cx="14" cy="10" r="4" fill="#fff"/></svg>`;
    crearMarker = L.marker(e.latlng, { icon: L.divIcon({ html: raidSvg, className: '', iconSize: [28, 34], iconAnchor: [14, 34] }) }).addTo(crearMap!).bindPopup('Ubicaci\u00f3n de la Raid').openPopup();
  });
}

async function crearRaid() {
  if (!newRaid.value.nombreRaid || !newRaid.value.fechaRaid) { error.value = 'Completa nombre y fecha de la raid'; return; }
  if (newRaid.value.latitud === null || newRaid.value.longitud === null) { error.value = 'Haz clic en el mapa para ubicar la raid'; return; }
  error.value = ''; success.value = '';
  try {
    // Construir payload con fecha en formato LocalDateTime y sin campos extra
    const payload = {
      idClan: newRaid.value.idClan,
      nombreRaid: newRaid.value.nombreRaid,
      fechaRaid: newRaid.value.fechaRaid.includes('T') ? newRaid.value.fechaRaid : newRaid.value.fechaRaid + 'T00:00:00',
      itemLevelMinimo: newRaid.value.itemLevelMinimo,
      tanques: newRaid.value.tanques,
      healers: newRaid.value.healers,
      dps: newRaid.value.dps,
    };
    await raidService.create(payload);
    success.value = 'Raid creada exitosamente';
    showCrear.value = false;
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Inscribirse ──
function abrirInscribirse(raid: RaidDTO) {
  raidInscripcion.value = raid;
  rolEnRaid.value = '';
  showInscribirse.value = true;
}

async function inscribirse() {
  if (!rolEnRaid.value || !raidInscripcion.value) { error.value = 'Selecciona un rol'; return; }
  error.value = ''; success.value = '';
  try {
    await raidService.inscribirse(raidInscripcion.value.raid.idRaid, props.character.idPersonaje, rolEnRaid.value);
    success.value = 'Inscrito en la raid exitosamente';
    showInscribirse.value = false;
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Desinscribirse ──
async function desinscribirse(idRaid: number) {
  if (!confirm('¿Seguro que quieres salir de la raid?')) return;
  error.value = ''; success.value = '';
  try {
    await raidService.desinscribirse(idRaid, props.character.idPersonaje);
    success.value = 'Te has salido de la raid';
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Detalle ──
async function verDetalle(raid: RaidDTO) {
  raidDetalle.value = raid;
  showDetalle.value = true;
  try {
    inscripciones.value = await inscripcionService.getByRaid(raid.raid.idRaid);
  } catch { inscripciones.value = []; }
}

// ── Confirmar asistencia ──
async function confirmarAsistencia(idInscripcion: number) {
  error.value = ''; success.value = '';
  try {
    await inscripcionService.confirmarAsistencia(idInscripcion, props.character.idPersonaje);
    success.value = 'Asistencia confirmada';
    if (raidDetalle.value) {
      inscripciones.value = await inscripcionService.getByRaid(raidDetalle.value.raid.idRaid);
    }
  } catch (e: any) { error.value = e.message; }
}

// ── Invitar raiders ──
async function invitarRaiders(idRaid: number) {
  if (!props.character.idClan) return;
  error.value = ''; success.value = '';
  try {
    await raidService.invitarRaiders(idRaid, props.character.idClan);
    success.value = 'Raiders invitados';
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Finalizar raid ──
async function finalizarRaid(idRaid: number) {
  if (!confirm('¿Finalizar esta raid?')) return;
  error.value = ''; success.value = '';
  try {
    await raidService.finalizar(idRaid);
    success.value = 'Raid finalizada';
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Eliminar raid ──
async function eliminarRaid(idRaid: number) {
  if (!confirm('¿Eliminar esta raid?')) return;
  error.value = ''; success.value = '';
  try {
    await raidService.remove(idRaid);
    success.value = 'Raid eliminada';
    await cargarRaids();
  } catch (e: any) { error.value = e.message; }
}

// ── Mapa general de raids ──
async function abrirMapaRaids() {
  showMapaRaids.value = true;
  await nextTick();
  setTimeout(() => {
    const el = document.getElementById('raids-general-map');
    if (!el) return;
    if (raidsMap) { raidsMap.remove(); raidsMap = null; }
    raidsMap = L.map(el).setView([-33.45, -70.65], 10);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(raidsMap);
    
    setTimeout(() => raidsMap?.invalidateSize(), 300);

    raids.value.forEach((rd, i) => {
      const lat = -33.42 + (i * 0.02);
      const lng = -70.62 + (i * 0.015);
      const color = rd.raid.estado === 'Activa' ? '#10b981' : rd.raid.estado === 'Finalizada' ? '#6b7280' : '#eab308';
      L.circle([lat, lng], { radius: 50, color, fillColor: color, fillOpacity: 0.2, weight: 2 }).addTo(raidsMap!);
      const mkSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="28" height="34" viewBox="0 0 28 34"><path d="M14 0C8.5 0 4 4.5 4 10c0 8 10 20 10 20s10-12 10-20C24 4.5 19.5 0 14 0z" fill="${color}" stroke="#fff" stroke-width="2"/><circle cx="14" cy="10" r="4" fill="#fff"/></svg>`;
      L.marker([lat, lng], { icon: L.divIcon({ html: mkSvg, className: '', iconSize: [28, 34], iconAnchor: [14, 34] }) }).addTo(raidsMap!).bindPopup(`<b>${rd.raid.nombreRaid}</b><br>Estado: ${rd.raid.estado}<br>iLvl m\u00edn: ${rd.raid.itemLevelMinimo}<br><em>Radio de proximidad: 50m</em>`);
    });
  }, 100);
}

function getEstadoClass(estado: string) {
  if (estado === 'Activa' || estado === 'Programada') return 'estado-active';
  if (estado === 'Finalizada') return 'estado-done';
  return 'estado-other';
}

function estaInscrito(raid: RaidDTO) {
  return raid.idsParticipantes?.includes(props.character.idPersonaje);
}
</script>

<template>
  <div class="raids-view">
    <!-- Header -->
    <div class="view-header">
      <div>
        <h1>Raids Activas</h1>
        <p class="view-subtitle">Gestiona y participa en raids del mundo</p>
      </div>
      <div class="header-actions">
        <button class="btn-secondary" @click="abrirMapaRaids">🗺️ Mapa de Raids</button>
        <button v-if="esGM && tieneClan" class="btn-primary" @click="abrirCrear">+ Nueva Raid</button>
      </div>
    </div>

    <!-- Alertas -->
    <div v-if="error" class="alert alert-error" @click="error = ''">{{ error }}</div>
    <div v-if="success" class="alert alert-success" @click="success = ''">{{ success }}</div>

    <!-- Loader -->
    <div v-if="loading" class="loader">Cargando raids...</div>

    <!-- Lista de raids -->
    <div v-else class="raids-grid">
      <div v-for="rd in raids" :key="rd.raid.idRaid" class="raid-card">
        <div class="raid-header">
          <h3>{{ rd.raid.nombreRaid }}</h3>
          <span class="estado-badge" :class="getEstadoClass(rd.raid.estado)">{{ rd.raid.estado }}</span>
        </div>

        <div class="raid-meta">
          <div class="meta-item"><span class="meta-label">Fecha</span><span>{{ new Date(rd.raid.fechaRaid).toLocaleDateString() }}</span></div>
          <div class="meta-item"><span class="meta-label">iLvl Mín</span><span>{{ rd.raid.itemLevelMinimo }}</span></div>
        </div>

        <div class="raid-slots">
          <div class="slot" :class="{ full: rd.cuposTanqueLibres <= 0 }">
            <span class="slot-label">🛡️ Tanques</span>
            <span>{{ rd.cuposTanqueLibres }} libres</span>
          </div>
          <div class="slot" :class="{ full: rd.cuposHealerLibres <= 0 }">
            <span class="slot-label">💚 Healers</span>
            <span>{{ rd.cuposHealerLibres }} libres</span>
          </div>
          <div class="slot" :class="{ full: rd.cuposDpsLibres <= 0 }">
            <span class="slot-label">⚔️ DPS</span>
            <span>{{ rd.cuposDpsLibres }} libres</span>
          </div>
        </div>

        <div class="raid-actions">
          <button class="btn-sm-secondary" @click="verDetalle(rd)">Ver Detalle</button>
          <button v-if="!estaInscrito(rd) && rd.raid.estado !== 'Finalizada'" class="btn-sm-primary" @click="abrirInscribirse(rd)">Inscribirse</button>
          <button v-if="estaInscrito(rd) && rd.raid.estado !== 'Finalizada'" class="btn-sm-danger" @click="desinscribirse(rd.raid.idRaid)">Salir</button>
          <button v-if="esGM && rd.raid.estado !== 'Finalizada'" class="btn-sm-secondary" @click="invitarRaiders(rd.raid.idRaid)">Invitar</button>
          <button v-if="esGM && rd.raid.estado !== 'Finalizada'" class="btn-sm-primary" @click="finalizarRaid(rd.raid.idRaid)">Finalizar</button>
          <button v-if="esGM" class="btn-sm-danger" @click="eliminarRaid(rd.raid.idRaid)">🗑️</button>
        </div>
      </div>

      <div v-if="raids.length === 0" class="empty-state">
        <div class="empty-icon">🐉</div>
        <h3>No hay raids programadas</h3>
        <p>Cuando se creen raids, aparecerán aquí</p>
      </div>
    </div>

    <!-- ==================== MODALES ==================== -->

    <!-- Modal: Crear Raid -->
    <div v-if="showCrear" class="modal-overlay" @click.self="showCrear = false">
      <div class="modal modal-lg">
        <h3>Crear Nueva Raid</h3>
        <div class="form-grid">
          <div>
            <label>Nombre de la Raid</label>
            <input v-model="newRaid.nombreRaid" type="text" placeholder="Ej: Raid al Dragón de Fuego">
          </div>
          <div>
            <label>Fecha</label>
            <input v-model="newRaid.fechaRaid" type="date">
          </div>
          <div>
            <label>Item Level Mínimo</label>
            <input v-model.number="newRaid.itemLevelMinimo" type="number" min="0">
          </div>
          <div>
            <label>Tanques</label>
            <input v-model.number="newRaid.tanques" type="number" min="0">
          </div>
          <div>
            <label>Healers</label>
            <input v-model.number="newRaid.healers" type="number" min="0">
          </div>
          <div>
            <label>DPS</label>
            <input v-model.number="newRaid.dps" type="number" min="0">
          </div>
        </div>
        <label>Ubicación de la Raid (radio rojo = 50m de proximidad para loot)</label>
        <div id="crear-raid-map" class="map-container"></div>
        <p v-if="newRaid.latitud !== null" class="coords-display">📍 {{ newRaid.latitud }}, {{ newRaid.longitud }}</p>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showCrear = false">Cancelar</button>
          <button class="btn-primary" @click="crearRaid">Crear Raid</button>
        </div>
      </div>
    </div>

    <!-- Modal: Inscribirse -->
    <div v-if="showInscribirse" class="modal-overlay" @click.self="showInscribirse = false">
      <div class="modal">
        <h3>Inscribirse en {{ raidInscripcion?.raid.nombreRaid }}</h3>
        <label>Rol en la Raid</label>
        <div class="role-options">
          <button v-for="r in rolesRaid" :key="r" :class="{ selected: rolEnRaid === r }" @click="rolEnRaid = r">
            {{ r === 'Tanque' ? '🛡️' : r === 'Healer' ? '💚' : '⚔️' }} {{ r }}
          </button>
        </div>
        <div class="modal-actions">
          <button class="btn-cancel" @click="showInscribirse = false">Cancelar</button>
          <button class="btn-primary" @click="inscribirse">Inscribirme</button>
        </div>
      </div>
    </div>

    <!-- Modal: Detalle -->
    <div v-if="showDetalle" class="modal-overlay" @click.self="showDetalle = false">
      <div class="modal modal-lg">
        <h3>{{ raidDetalle?.raid.nombreRaid }}</h3>
        <div class="detail-grid">
          <div class="detail-item"><span class="detail-label">Estado</span><span class="estado-badge" :class="getEstadoClass(raidDetalle?.raid.estado || '')">{{ raidDetalle?.raid.estado }}</span></div>
          <div class="detail-item"><span class="detail-label">Fecha</span><span>{{ new Date(raidDetalle?.raid.fechaRaid || '').toLocaleDateString() }}</span></div>
          <div class="detail-item"><span class="detail-label">iLvl Mín</span><span>{{ raidDetalle?.raid.itemLevelMinimo }}</span></div>
        </div>

        <h4 style="margin-top: 24px; color: var(--text-dim);">Inscritos</h4>
        <div class="items-table-wrap">
          <table class="data-table">
            <thead><tr><th>Personaje</th><th>Rol</th><th>Estado</th><th v-if="esGM"></th></tr></thead>
            <tbody>
              <tr v-for="ins in inscripciones" :key="ins.idInscripcion || ins.id_inscripcion">
                <td>{{ ins.nombrePersonaje || ins.nombre_personaje || 'Personaje #' + (ins.idPersonaje || ins.id_personaje) }}</td>
                <td>{{ ins.rolEnRaid || ins.rol_en_raid || ins.rol }}</td>
                <td>{{ ins.estadoInscripcion || ins.estado_inscripcion || ins.estado || 'Inscrito' }}</td>
                <td v-if="esGM">
                  <button class="btn-sm" @click="confirmarAsistencia(ins.idInscripcion || ins.id_inscripcion)">✅ Confirmar</button>
                </td>
              </tr>
              <tr v-if="inscripciones.length === 0"><td :colspan="esGM ? 4 : 3" class="empty-cell">Sin inscritos</td></tr>
            </tbody>
          </table>
        </div>

        <div class="modal-actions">
          <button class="btn-secondary" @click="showDetalle = false">Cerrar</button>
        </div>
      </div>
    </div>

    <!-- Modal: Mapa de raids -->
    <div v-if="showMapaRaids" class="modal-overlay" @click.self="showMapaRaids = false">
      <div class="modal modal-xl">
        <h3>Mapa de Raids</h3>
        <p class="map-legend">
          <span class="legend-dot green"></span> Activa
          <span class="legend-dot yellow"></span> Programada
          <span class="legend-dot gray"></span> Finalizada
          — El círculo rojo representa el radio de <strong>50m de proximidad</strong> para el loot
        </p>
        <div id="raids-general-map" class="map-container-lg"></div>
        <div class="modal-actions">
          <button class="btn-secondary" @click="showMapaRaids = false">Cerrar</button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.raids-view { padding: 32px; max-width: 1200px; margin: 0 auto; overflow-y: auto; height: 100vh; }

.view-header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 24px; }
.view-header h1 { font-size: 28px; margin-bottom: 4px; }
.view-subtitle { color: var(--text-dim); font-size: 15px; }
.header-actions { display: flex; gap: 8px; }

.alert { padding: 12px 16px; border-radius: 10px; margin-bottom: 16px; font-size: 14px; cursor: pointer; font-weight: 500; }
.alert-error { background: rgba(239,68,68,0.1); color: #fca5a5; border: 1px solid rgba(239,68,68,0.2); }
.alert-success { background: rgba(16,185,129,0.1); color: #86efac; border: 1px solid rgba(16,185,129,0.2); }

.loader { text-align: center; color: var(--text-dim); padding: 60px; font-size: 16px; font-weight: 500; }

.raids-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: 16px; }
.raid-card { background: var(--bg-card); border: 1px solid var(--border); border-radius: 14px; padding: 24px; transition: all 0.2s; }
.raid-card:hover { border-color: rgba(0,0,0,0.2); }

.raid-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px; }
.raid-header h3 { font-size: 18px; font-weight: 600; }
.estado-badge { padding: 4px 12px; border-radius: 6px; font-size: 12px; font-weight: 700; text-transform: uppercase; }
.estado-active { background: rgba(16,185,129,0.15); color: #86efac; }
.estado-done { background: rgba(107,114,128,0.15); color: #9ca3af; }
.estado-other { background: rgba(234,179,8,0.15); color: #fde047; }

.raid-meta { display: flex; gap: 16px; margin-bottom: 16px; }
.meta-item { display: flex; flex-direction: column; }
.meta-label { font-size: 11px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; margin-bottom: 2px; }

.raid-slots { display: flex; gap: 10px; margin-bottom: 16px; }
.slot { flex: 1; background: rgba(255,255,255,0.03); border: 1px solid var(--border); border-radius: 8px; padding: 10px; text-align: center; font-size: 13px; }
.slot.full { border-color: rgba(239,68,68,0.3); color: #fca5a5; }
.slot-label { display: block; font-size: 12px; margin-bottom: 4px; }

.raid-actions { display: flex; flex-wrap: wrap; gap: 6px; }
.btn-sm-primary { background: var(--gold); color: white; border: none; padding: 6px 14px; border-radius: 6px; font-size: 13px; font-weight: 700; cursor: pointer; font-family: "Nunito", sans-serif; }
.btn-sm-secondary { background: rgba(0,0,0,0.05); color: var(--text); border: 1px solid var(--border); padding: 6px 14px; border-radius: 6px; font-size: 13px; font-weight: 600; cursor: pointer; }
.btn-sm-danger { background: rgba(239,68,68,0.1); color: #fca5a5; border: 1px solid rgba(239,68,68,0.2); padding: 6px 14px; border-radius: 6px; font-size: 13px; font-weight: 600; cursor: pointer; }

.empty-state { text-align: center; padding: 60px 20px; background: var(--bg-card); border: 1px solid var(--border); border-radius: 16px; grid-column: 1 / -1; }
.empty-icon { font-size: 56px; margin-bottom: 16px; }
.empty-state h3 { font-size: 22px; margin-bottom: 8px; }
.empty-state p { color: var(--text-dim); }

/* Modales */
.modal-overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.7); display: flex; align-items: center; justify-content: center; z-index: 1000; backdrop-filter: blur(4px); }
.modal { background: var(--bg-dark); border: 1px solid var(--border); border-radius: 16px; padding: 32px; width: 440px; max-height: 90vh; overflow-y: auto; box-shadow: 0 25px 50px -12px rgba(0,0,0,0.5); }
.modal-lg { width: 600px; }
.modal-xl { width: 800px; }
.modal h3 { margin-bottom: 20px; font-size: 22px; }
.modal label { display: block; font-size: 12px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; margin: 16px 0 8px; }
.modal input, .modal select { width: 100%; background: #ffffff; border: 1px solid var(--border); color: var(--text); padding: 12px; border-radius: 8px; font-size: 14px; outline: none; font-family: inherit; }
.modal input:focus, .modal select:focus { border-color: var(--primary); }
.modal-actions { display: flex; gap: 12px; margin-top: 24px; }

.form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 0 16px; }

.role-options { display: flex; gap: 8px; margin-top: 4px; }
.role-options button { flex: 1; background: #ffffff; border: 1px solid var(--border); color: var(--text-dim); padding: 12px; border-radius: 8px; cursor: pointer; font-size: 14px; font-weight: 600; transition: all 0.2s; }
.role-options button.selected { border-color: var(--primary); color: var(--text); background: var(--primary); }

.map-container { height: 250px; border-radius: 12px; overflow: hidden; border: 1px solid var(--border); margin-top: 4px; }
.map-container-lg { height: 400px; border-radius: 12px; overflow: hidden; border: 1px solid var(--border); }
.coords-display { color: var(--green); font-size: 14px; margin-top: 8px; font-weight: 500; }

.map-legend { font-size: 13px; color: var(--text-dim); margin-bottom: 12px; display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.legend-dot { width: 10px; height: 10px; border-radius: 50%; display: inline-block; }
.legend-dot.green { background: #10b981; }
.legend-dot.yellow { background: #eab308; }
.legend-dot.gray { background: #6b7280; }

.detail-grid { display: flex; gap: 20px; flex-wrap: wrap; }
.detail-item { display: flex; flex-direction: column; gap: 4px; }
.detail-label { font-size: 11px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; }

.btn-primary { background: var(--gold); color: white; border: none; padding: 10px 20px; border-radius: 8px; font-weight: 700; cursor: pointer; font-size: 14px; font-family: "Nunito", sans-serif; } .btn-primary:hover { background: var(--gold-dim); }
.btn-primary:hover { background: var(--primary-hover); }
.btn-secondary { background: rgba(0,0,0,0.05); color: var(--text); border: 1px solid var(--border); padding: 10px 16px; border-radius: 8px; font-weight: 600; cursor: pointer; font-size: 14px; }
.btn-cancel { flex: 1; padding: 12px; background: transparent; border: 1px solid var(--border); color: var(--text-dim); border-radius: 8px; cursor: pointer; font-size: 14px; font-weight: 600; }
.btn-sm { background: var(--primary); color: var(--text); border: none; padding: 6px 14px; border-radius: 6px; font-size: 13px; font-weight: 600; cursor: pointer; }

.items-table-wrap { overflow-x: auto; margin-top: 12px; }
.data-table { width: 100%; border-collapse: collapse; }
.data-table th { text-align: left; padding: 10px 12px; font-size: 12px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; border-bottom: 1px solid var(--border); }
.data-table td { padding: 10px 12px; font-size: 14px; border-bottom: 1px solid rgba(0,0,0,0.05); }
.empty-cell { text-align: center; color: var(--text-dim); }
</style>



