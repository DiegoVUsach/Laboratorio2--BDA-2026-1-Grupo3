<script setup lang="ts">
import { ref } from 'vue';
import LoginView from './views/LoginView.vue';
import CharacterSelection from './views/CharacterSelection.vue';
import ClanesView from './views/ClanesView.vue';
import RaidsView from './views/RaidsView.vue';
import StatsView from './views/StatsView.vue';

const currentStep = ref<'login' | 'select' | 'main'>('login');
const currentView = ref<'clanes' | 'raids' | 'stats'>('clanes');

const session = ref({
  token: '',
  username: '',
  rol: '',
  character: null as any
});

const onLogin = (data: { token: string; user: string; rol: string }) => {
  session.value.token = data.token;
  session.value.username = data.user;
  session.value.rol = data.rol;
  currentStep.value = 'select';
  localStorage.setItem('auth_token', data.token);
};

const onCharacterActive = (char: any) => {
  session.value.character = char;
  currentStep.value = 'main';
};

const onBackToSelect = () => {
  currentStep.value = 'select';
};

const onLogout = () => {
  localStorage.removeItem('auth_token');
  session.value = { token: '', username: '', rol: '', character: null };
  currentStep.value = 'login';
};
</script>

<template>
  <div id="app-wrapper">
    <LoginView
      v-if="currentStep === 'login'"
      @auth-success="onLogin"
    />
    
    <CharacterSelection
      v-else-if="currentStep === 'select'"
      :token="session.token"
      :username="session.username"
      @char-selected="onCharacterActive"
      @logout="onLogout"
    />
    
    <div v-else-if="currentStep === 'main'" class="dashboard-layout">
      <!-- Sidebar -->
      <aside class="sidebar">
        <div class="sidebar-header">
          <div class="logo">
            <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><polygon points="12 2 2 7 12 12 22 7 12 2"></polygon><polyline points="2 17 12 22 22 17"></polyline><polyline points="2 12 12 17 22 12"></polyline></svg>
          </div>
          <h2>MMORPG</h2>
        </div>
        
        <nav class="sidebar-nav">
          <button :class="{ active: currentView === 'clanes' }" @click="currentView = 'clanes'">Gestión de Clanes</button>
          <button :class="{ active: currentView === 'raids' }" @click="currentView = 'raids'">Raids Activas</button>
          <button :class="{ active: currentView === 'stats' }" @click="currentView = 'stats'">Mapa de Poder</button>
        </nav>

        <div class="sidebar-footer">
          <div class="user-info">
            <span>{{ session.character?.nombre || session.username }}</span>
          </div>
          <button class="btn-logout" @click="onBackToSelect" style="margin-bottom: 8px;">Cambiar Personaje</button>
          <button class="btn-logout" @click="onLogout">Cerrar Sesión</button>
        </div>
      </aside>

      <!-- Main Content -->
      <main class="main-content">
        <ClanesView v-if="currentView === 'clanes'" :character="session.character" :token="session.token" />
        <RaidsView v-else-if="currentView === 'raids'" :character="session.character" :token="session.token" />
        <StatsView v-else-if="currentView === 'stats'" :token="session.token" />
      </main>
    </div>
  </div>
</template>

<style>
@import url('https://fonts.googleapis.com/css2?family=Cinzel:wght@400;700&family=Nunito:wght@400;600;700&display=swap');
@import url('https://unpkg.com/leaflet@1.9.4/dist/leaflet.css');

:root {
  --gold: #a9791f;
  --gold-dim: #8a5f16;
  --bg-dark: #f4f1ea;
  --bg-main: #efe9dd;
  --bg-card: #ffffff;
  --border: #ddd6c8;
  --text: #2b2b28;
  --text-dim: #6f6c64;
  --purple: #6a3fd0;
  --red: #c62828;
  --green: #2f8f3e;
  --blue: #1f6feb;
  --legendary: #cc7a00;
  --epic: #8a2be2;
  --rare: #0059b3;
  --common: #6b6b6b;
  
  --primary: var(--gold);
  --primary-hover: var(--gold-dim);
}

* { box-sizing: border-box; margin: 0; padding: 0; }

body { 
  background: var(--bg-dark); 
  color: var(--text); 
  font-family: 'Nunito', sans-serif;
  height: 100vh;
  overflow: hidden;
}

h1, h2, h3 { font-family: 'Cinzel', serif; color: var(--gold); font-weight: 700; }

::-webkit-scrollbar { width: 6px; }
::-webkit-scrollbar-track { background: var(--bg-dark); }
::-webkit-scrollbar-thumb { background: var(--border); border-radius: 3px; }

#app-wrapper { height: 100vh; }

.dashboard-layout {
  display: flex;
  height: 100vh;
  background: var(--bg-dark);
}

.sidebar {
  width: 260px;
  background: var(--bg-card);
  border-right: 1px solid var(--border);
  display: flex;
  flex-direction: column;
}

.sidebar-header {
  padding: 24px;
  display: flex;
  align-items: center;
  gap: 12px;
  border-bottom: 1px solid var(--border);
}

.sidebar-header .logo {
  background: var(--gold);
  width: 32px; height: 32px; border-radius: 8px;
  display: flex; align-items: center; justify-content: center; color: white;
}
.sidebar-header h2 { font-size: 20px; }

.sidebar-nav {
  padding: 24px 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  flex-grow: 1;
}

.sidebar-nav button {
  background: transparent;
  color: var(--text-dim);
  border: none;
  padding: 12px 16px;
  border-radius: 8px;
  text-align: left;
  font-size: 15px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  font-family: 'Nunito', sans-serif;
}

.sidebar-nav button:hover:not(.active) { background: var(--bg-main); color: var(--text); }
.sidebar-nav button.active { background: var(--gold); color: white; box-shadow: 0 4px 12px rgba(169, 121, 31, 0.3); }

.sidebar-footer {
  padding: 24px 16px;
  border-top: 1px solid var(--border);
}

.user-info { margin-bottom: 12px; font-size: 14px; color: var(--text-dim); text-align: center; font-weight: 700; }

.btn-logout {
  width: 100%;
  background: rgba(198, 40, 40, 0.1);
  color: var(--red);
  border: 1px solid rgba(198, 40, 40, 0.2);
  padding: 10px;
  border-radius: 8px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  font-family: 'Nunito', sans-serif;
}
.btn-logout:hover { background: rgba(198, 40, 40, 0.2); }

.main-content {
  flex-grow: 1;
  overflow-y: auto;
  padding: 0;
  position: relative;
  background: var(--bg-main);
}

/* Utils shared */
.btn-primary { background: var(--gold); color: white; border: none; padding: 10px 20px; border-radius: 8px; font-weight: 700; cursor: pointer; transition: background 0.2s; font-family: 'Nunito', sans-serif;}
.btn-primary:hover { background: var(--gold-dim); }
.btn-secondary { background: var(--bg-card); color: var(--text); border: 1px solid var(--border); padding: 10px 20px; border-radius: 8px; font-weight: 700; cursor: pointer; transition: background 0.2s; font-family: 'Nunito', sans-serif;}
.btn-secondary:hover { background: var(--bg-main); }


</style>
