import { preferH264 } from '../common/codec.js';
import { retryForever } from '../common/fader.js';
import { parseSessionLink } from '../common/link.js';
import { Receiver } from '../common/receiver.js';

window.RTCPeerConnection = preferH264(window.RTCPeerConnection, () => RTCRtpReceiver.getCapabilities('video').codecs);

const video = document.querySelector('video');
const diag = document.querySelector('#diag');
const link = parseSessionLink(location.hash);
const showDiag = link?.diag || /[#&]diag=1/.test(location.hash);

// La publicación añade ?v=<versión> a cada archivo; así se ve si OBS cargó la última.
const version = new URL(import.meta.url).searchParams.get('v') ?? 'local';
let status = 'Conectando';

function setStatus(text) {
  status = text;
  render();
}

function render(details = []) {
  diag.hidden = !showDiag;
  diag.textContent = [status, ...details, `Página ${version}`].join('\n');
}

let vdo = null;
let receiver = null;

function start(link) {
  receiver = new Receiver({ video, stream: link.stream, fadeMs: link.fade });
  receiver.onstatus = setStatus;
  setInterval(() => receiver.update(), 33);
  if (showDiag) setInterval(measure, 1000);
  connect(link);
}

/** Conecta con la red de VDO.Ninja y, si se pierde del todo, vuelve a empezar. */
async function connect(link) {
  vdo = await retryForever(async () => {
    setStatus('Conectando');
    const next = new VDONinjaSDK({ password: link.key, salt: 'vdo.ninja', label: 'OBS' });
    try {
      await next.connect();
      await next.joinRoom({ room: link.room });
      return next;
    } catch (error) {
      await next.disconnect().catch(() => {});
      throw error;
    }
  });
  // El SDK deja de reintentar a los pocos intentos; un directo no puede rendirse.
  vdo.addEventListener('reconnectFailed', () => {
    vdo.disconnect().catch(() => {});
    connect(link);
  }, { once: true });
  receiver.attach(vdo);
  receiver.view();
  setStatus('Esperando al teléfono');
}

async function measure() {
  const pc = receiver.publisher && vdo.connections.get(receiver.publisher)?.viewer?.pc;
  if (!pc) return render();
  const stats = [...(await pc.getStats()).values()];
  const inbound = (kind) => stats.find((s) => s.type === 'inbound-rtp' && s.kind === kind) ?? {};
  const picture = inbound('video');
  const codec = stats.find((s) => s.id === picture.codecId)?.mimeType?.replace('video/', '') ?? '?';
  const pair = stats.find((s) => s.type === 'candidate-pair' && s.nominated && s.state === 'succeeded') ?? {};
  const local = stats.find((s) => s.id === pair.localCandidateId)?.candidateType;
  const remote = stats.find((s) => s.id === pair.remoteCandidateId)?.candidateType;
  render([
    `${picture.frameWidth ?? 0}×${picture.frameHeight ?? 0} a ${Math.round(picture.framesPerSecond ?? 0)} fps · ${codec}`,
    `Ruta: ${local === 'relay' || remote === 'relay' ? 'retransmisor' : 'directa'} (${local ?? '?'}/${remote ?? '?'})`,
    `Latencia de red: ${Math.round((pair.currentRoundTripTime ?? 0) * 1000)} ms · perdidos: ${picture.packetsLost ?? 0}`,
    receiver.hasSound ? `Sonido: nivel ${Math.round((inbound('audio').audioLevel ?? 0) * 100)} %` : 'Sonido: no llega',
  ]);
}

if (link) start(link);
else setStatus('Enlace incompleto. Cópialo de nuevo desde la app.');
