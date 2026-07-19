<script setup lang="ts">
import { ref } from 'vue';
import LoginView from './views/LoginView.vue';
import CharacterSelection from './views/CharacterSelection.vue';
import MainDashboard from './views/MainDashboard.vue';

const currentStep = ref<'login' | 'select' | 'main'>('login');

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
    <MainDashboard
      v-else-if="currentStep === 'main'"
      :character="session.character"
      :token="session.token"
      @change-char="onBackToSelect"
      @logout="onLogout"
    />
  </div>
</template>

<style>
@import url('https://fonts.googleapis.com/css2?family=Cinzel:wght@400;700&family=Nunito:wght@400;600;700&display=swap');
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
}
* { box-sizing: border-box; margin: 0; padding: 0; }
body { background: var(--bg-dark); color: var(--text); font-family: 'Nunito', sans-serif; }
h1, h2, h3 { font-family: 'Cinzel', serif; color: var(--gold); }
::-webkit-scrollbar { width: 6px; }
::-webkit-scrollbar-track { background: var(--bg-dark); }
::-webkit-scrollbar-thumb { background: var(--border); border-radius: 3px; }
</style>
