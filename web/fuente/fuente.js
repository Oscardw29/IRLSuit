import { parseSessionLink } from '../common/link.js';

const video = document.querySelector('video');
const diag = document.querySelector('#diag');
const link = parseSessionLink(location.hash);
const showDiag = link?.diag || /[#&]diag=1/.test(location.hash);

let status = 'Conectando';
let publisher = null; // uuid del teléfono que está enviando

function setStatus(text) {
  status = text;
  render();
}

function render(details = []) {
  diag.hidden = !showDiag;
  diag.textContent = [status, ...details].join('\n');
}

function show(track) {
  const stream = video.srcObject ?? new MediaStream();
  for (const old of stream.getTracks()) if (old.kind === track.kind) stream.removeTrack(old);
  stream.addTrack(track);
  video.srcObject = stream;
  // OBS deja sonar sin permiso; un navegador normal solo reproduce en silencio.
  video.play().catch(() => { video.muted = true; return video.play(); }).catch(() => {});
}

function hide(text) {
  video.classList.remove('live');
  video.srcObject = null;
  publisher = null;
  setStatus(text);
}

async function start({ room, stream, key }) {
  const vdo = new VDONinjaSDK({ password: key, salt: 'vdo.ninja', label: 'OBS' });
  const view = () => vdo.view(stream, { audio: true, video: true, label: 'OBS' }).catch(() => {});
  const isOurs = (detail) => detail?.uuid === publisher || detail?.streamID === stream;

  video.addEventListener('playing', () => {
    video.classList.add('live');
    setStatus('En vivo');
  });
  vdo.addEventListener('track', ({ detail }) => {
    publisher = detail.uuid;
    show(detail.track);
  });
  vdo.addEventListener('peerDisconnected', ({ detail }) => {
    if (isOurs(detail)) hide('Sin señal');
  });
  // El teléfono puede empezar después de que OBS haya abierto la página.
  vdo.addEventListener('videoaddedtoroom', ({ detail }) => {
    if (detail?.streamID === stream) view();
  });
  vdo.addEventListener('dataReceived', ({ detail }) => {
    if (detail.data?.type === 'ping') vdo.sendData({ type: 'pong', t: detail.data.t }, detail.uuid);
  });

  setStatus('Conectando');
  await vdo.connect();
  await vdo.joinRoom({ room });
  setStatus('Esperando al teléfono');
  view();
  if (showDiag) setInterval(() => measure(vdo), 1000);
}

async function measure(vdo) {
  const pc = publisher && vdo.connections.get(publisher)?.viewer?.pc;
  if (!pc) return render();
  const stats = [...(await pc.getStats()).values()];
  const inbound = stats.find((s) => s.type === 'inbound-rtp' && s.kind === 'video') ?? {};
  const codec = stats.find((s) => s.id === inbound.codecId)?.mimeType?.replace('video/', '') ?? '?';
  const pair = stats.find((s) => s.type === 'candidate-pair' && s.nominated && s.state === 'succeeded') ?? {};
  const local = stats.find((s) => s.id === pair.localCandidateId)?.candidateType;
  const remote = stats.find((s) => s.id === pair.remoteCandidateId)?.candidateType;
  render([
    `${inbound.frameWidth ?? 0}×${inbound.frameHeight ?? 0} a ${Math.round(inbound.framesPerSecond ?? 0)} fps · ${codec}`,
    `Ruta: ${local === 'relay' || remote === 'relay' ? 'retransmisor' : 'directa'} (${local ?? '?'}/${remote ?? '?'})`,
    `Latencia de red: ${Math.round((pair.currentRoundTripTime ?? 0) * 1000)} ms · perdidos: ${inbound.packetsLost ?? 0}`,
  ]);
}

if (link) start(link).catch((error) => setStatus(`Error: ${error.message}`));
else setStatus('Enlace incompleto. Cópialo de nuevo desde la app.');
