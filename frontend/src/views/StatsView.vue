<script setup lang="ts">
import { ref, onMounted, nextTick } from 'vue';
import { itemService, type RankingEntry } from '../services/api';
import * as L from 'leaflet';
import 'leaflet/dist/leaflet.css';

const props = defineProps<{ token: string }>();

const ranking = ref<RankingEntry[]>([]);
const loading = ref(true);
const error = ref('');
const success = ref('');

let heatMap: L.Map | null = null;

onMounted(async () => {
  await cargarRanking();
  await nextTick();
  setTimeout(() => initHeatMap(), 300);
});

async function cargarRanking() {
  loading.value = true;
  error.value = '';
  try {
    ranking.value = await itemService.getRanking();
  } catch (e: any) { error.value = e.message; }
  finally { loading.value = false; }
}

async function refrescar() {
  error.value = ''; success.value = '';
  try {
    await itemService.refrescarRanking();
    ranking.value = await itemService.getRanking();
    success.value = 'Vista materializada actualizada';
    if (heatMap) { heatMap.remove(); heatMap = null; }
    await nextTick();
    setTimeout(() => initHeatMap(), 300);
  } catch (e: any) { error.value = e.message; }
}

function initHeatMap() {
  const el = document.getElementById('heatmap-container');
  if (!el || heatMap) return;

  heatMap = L.map(el).setView([-33.45, -70.65], 11);
  L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
    attribution: '© OpenStreetMap'
  }).addTo(heatMap);
  setTimeout(() => heatMap?.invalidateSize(), 300);

  // Simular heatmap con círculos con gradiente basados en el ranking
  ranking.value.forEach((r, i) => {
    // Distribuir puntos de forma representativa 
    const lat = -33.38 + (Math.sin(i * 1.5) * 0.08);
    const lng = -70.58 + (Math.cos(i * 1.2) * 0.1);
    const intensity = Math.max(10, r.contribucion_dkp || r.raids_asistidas * 10 || 20);
    const radius = Math.min(800, Math.max(200, intensity * 5));
    
    // Intensidad visual basada en contribución
    const opacity = Math.min(0.6, Math.max(0.15, intensity / 200));
    
    L.circle([lat, lng], {
      radius: radius,
      color: 'transparent',
      fillColor: getHeatColor(i, ranking.value.length),
      fillOpacity: opacity,
      weight: 0,
    }).addTo(heatMap!);

    // Marcador central
    const icon = L.divIcon({
      html: `<div style="background:${getHeatColor(i, ranking.value.length)};width:12px;height:12px;border-radius:50%;border:2px solid rgba(255,255,255,0.5);"></div>`,
      iconSize: [12, 12],
      className: ''
    });
    L.marker([lat, lng], { icon }).addTo(heatMap!).bindPopup(
      `<b>${r.nombre_personaje}</b><br>Clan: ${r.nombre_clan}<br>DKP: ${r.contribucion_dkp}<br>Raids: ${r.raids_asistidas}`
    );
  });
}

function getHeatColor(index: number, total: number): string {
  const ratio = index / Math.max(1, total - 1);
  if (ratio < 0.2) return '#ef4444'; // Top = rojo intenso
  if (ratio < 0.4) return '#f97316'; // Naranja
  if (ratio < 0.6) return '#eab308'; // Amarillo
  if (ratio < 0.8) return '#22c55e'; // Verde
  return '#3b82f6'; // Azul (menor intensidad)
}
</script>

<template>
  <div class="stats-view">
    <!-- Header -->
    <div class="view-header">
      <div>
        <h1>Mapa de Poder</h1>
        <p class="view-subtitle">Vista materializada: concentración territorial de los clanes más fuertes</p>
      </div>
      <div class="header-actions">
        <button class="btn-primary" @click="refrescar">🔄 Refrescar Vista Materializada</button>
      </div>
    </div>

    <!-- Alertas -->
    <div v-if="error" class="alert alert-error" @click="error = ''">{{ error }}</div>
    <div v-if="success" class="alert alert-success" @click="success = ''">{{ success }}</div>

    <!-- Heatmap -->
    <div class="heatmap-section">
      <div class="heatmap-header">
        <h3>Mapa de Calor — Dominio Territorial</h3>
        <div class="legend">
          <div class="legend-item"><span class="dot" style="background:#ef4444;"></span> Mayor poder</div>
          <div class="legend-item"><span class="dot" style="background:#f97316;"></span> Alto</div>
          <div class="legend-item"><span class="dot" style="background:#eab308;"></span> Medio</div>
          <div class="legend-item"><span class="dot" style="background:#22c55e;"></span> Bajo</div>
          <div class="legend-item"><span class="dot" style="background:#3b82f6;"></span> Menor poder</div>
        </div>
      </div>
      <div id="heatmap-container" class="heatmap-map"></div>
    </div>

    <!-- Ranking Table -->
    <div class="ranking-section">
      <h3>Ranking de Jugadores (Vista Materializada)</h3>
      <div v-if="loading" class="loader">Cargando ranking...</div>
      <div v-else class="items-table-wrap">
        <table class="data-table">
          <thead>
            <tr>
              <th>#</th>
              <th>Personaje</th>
              <th>Clan</th>
              <th>Raids Invitado</th>
              <th>Raids Asistidas</th>
              <th>Ausencias</th>
              <th>Contribución DKP</th>
              <th>Asistencia Perfecta</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(r, i) in ranking" :key="r.id_personaje" :class="{ 'top-row': i < 3 }">
              <td>
                <span v-if="i === 0" class="medal">🥇</span>
                <span v-else-if="i === 1" class="medal">🥈</span>
                <span v-else-if="i === 2" class="medal">🥉</span>
                <span v-else>{{ i + 1 }}</span>
              </td>
              <td class="player-name">{{ r.nombre_personaje }}</td>
              <td>{{ r.nombre_clan }}</td>
              <td>{{ r.raids_invitado }}</td>
              <td>{{ r.raids_asistidas }}</td>
              <td>{{ r.ausencias }}</td>
              <td class="dkp-val">{{ r.contribucion_dkp }}</td>
              <td>{{ r.asistencia_perfecta ? '✅' : '❌' }}</td>
            </tr>
            <tr v-if="ranking.length === 0"><td colspan="8" class="empty-cell">Sin datos de ranking</td></tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<style scoped>
.stats-view { padding: 32px; max-width: 1200px; margin: 0 auto; overflow-y: auto; height: 100vh; }

.view-header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 24px; }
.view-header h1 { font-size: 28px; margin-bottom: 4px; }
.view-subtitle { color: var(--text-dim); font-size: 15px; }
.header-actions { display: flex; gap: 8px; }

.alert { padding: 12px 16px; border-radius: 10px; margin-bottom: 16px; font-size: 14px; cursor: pointer; font-weight: 500; }
.alert-error { background: rgba(239,68,68,0.1); color: #fca5a5; border: 1px solid rgba(239,68,68,0.2); }
.alert-success { background: rgba(16,185,129,0.1); color: #86efac; border: 1px solid rgba(16,185,129,0.2); }

.heatmap-section { background: var(--bg-card); border: 1px solid var(--border); border-radius: 16px; padding: 24px; margin-bottom: 32px; }
.heatmap-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px; flex-wrap: wrap; gap: 12px; }
.heatmap-header h3 { font-size: 18px; font-weight: 600; }
.legend { display: flex; gap: 16px; flex-wrap: wrap; }
.legend-item { display: flex; align-items: center; gap: 6px; font-size: 13px; color: var(--text-dim); }
.dot { width: 10px; height: 10px; border-radius: 50%; }
.heatmap-map { height: 400px; border-radius: 12px; overflow: hidden; border: 1px solid var(--border); }

.ranking-section { background: var(--bg-card); border: 1px solid var(--border); border-radius: 16px; padding: 24px; }
.ranking-section h3 { font-size: 18px; font-weight: 600; margin-bottom: 16px; }

.loader { text-align: center; color: var(--text-dim); padding: 40px; font-size: 16px; font-weight: 500; }

.items-table-wrap { overflow-x: auto; }
.data-table { width: 100%; border-collapse: collapse; }
.data-table th { text-align: left; padding: 12px 14px; font-size: 12px; color: var(--text-dim); text-transform: uppercase; font-weight: 600; border-bottom: 1px solid var(--border); }
.data-table td { padding: 12px 14px; font-size: 14px; border-bottom: 1px solid rgba(0,0,0,0.05); }
.top-row { background: rgba(234,179,8,0.03); }
.medal { font-size: 18px; }
.player-name { font-weight: 600; }
.dkp-val { color: var(--legendary); font-weight: 700; }
.empty-cell { text-align: center; color: var(--text-dim); }

.btn-primary { background: var(--gold); color: white; border: none; padding: 10px 20px; border-radius: 8px; font-weight: 700; cursor: pointer; font-size: 14px; font-family: "Nunito", sans-serif; } .btn-primary:hover { background: var(--gold-dim); }
.btn-primary:hover { background: var(--primary-hover); }
</style>


