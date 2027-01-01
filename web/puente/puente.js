import { ObsClient } from '../common/obs.js';

const URL_OBS = 'ws://127.0.0.1:4455';
const STORAGE_KEY = 'irlsuit.obs.password';
const MESSAGES = {
  connecting: 'Conectando con OBS…',
  ready: 'Conectado a OBS',
  'wrong-password': 'Contraseña incorrecta',
  unreachable: 'OBS no responde. Reintentando…',
};

const status = document.querySelector('#status');
const form = document.querySelector('form');
const password = document.querySelector('#password');
const scenes = document.querySelector('#scenes');
const hint = document.querySelector('#hint');
const change = document.querySelector('#change');
const params = new URLSearchParams(location.hash.slice(1));
const autoScene = params.get('auto'); // solo para la prueba automática de tests/obs

let client = null;

function showForm(visible) {
  form.hidden = !visible;
  change.hidden = visible;
}

function connect(secret) {
  client?.close();
  client = new ObsClient({ url: URL_OBS, password: secret });
  client.onstate = (state) => {
    status.textContent = MESSAGES[state];
    showForm(state === 'wrong-password');
    scenes.hidden = state !== 'ready';
    if (state !== 'connecting') hint.hidden = state !== 'unreachable'; // sin parpadeo entre reintentos
    if (state === 'ready') ready().catch((error) => { status.textContent = `Error: ${error.message}`; });
  };
  client.connect().catch(() => localStorage.removeItem(STORAGE_KEY));
}

async function ready() {
  if (autoScene) await client.request('SetCurrentProgramScene', { sceneName: autoScene });
  await refresh();
}

async function refresh() {
  const list = await client.request('GetSceneList');
  // OBS entrega las escenas de abajo hacia arriba.
  scenes.replaceChildren(...list.scenes.toReversed().map(({ sceneName }) => {
    const button = document.createElement('button');
    button.textContent = sceneName;
    button.setAttribute('aria-pressed', sceneName === list.currentProgramSceneName);
    button.onclick = async () => {
      await client.request('SetCurrentProgramScene', { sceneName });
      await refresh();
    };
    return button;
  }));
}

change.onclick = () => {
  client?.close(); // deja de reintentar mientras se escribe
  localStorage.removeItem(STORAGE_KEY);
  scenes.hidden = true;
  hint.hidden = true;
  showForm(true);
  status.textContent = 'Escribe la contraseña de OBS WebSocket';
  password.value = '';
  password.focus();
};

form.onsubmit = (event) => {
  event.preventDefault();
  localStorage.setItem(STORAGE_KEY, password.value);
  connect(password.value);
};

const saved = params.get('p') ?? localStorage.getItem(STORAGE_KEY);
if (saved !== null) connect(saved);
