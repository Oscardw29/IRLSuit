// Prueba 2, sin iPhone: Chrome hace de teléfono y la página fuente recibe dentro de OBS.
import { chromium } from 'playwright';
import { addBrowserSource, connectObs, report, screenshot, sleep } from './lib.mjs';

const random = (length) => Array.from(crypto.getRandomValues(new Uint8Array(length)), (b) => (b % 36).toString(36)).join('');
const obs = await connectObs();
await obs.request('CreateScene', { sceneName: 'Video' }).catch(() => {});
await obs.request('SetCurrentProgramScene', { sceneName: 'Video' });

const browser = await chromium.launch({
  channel: 'chrome',
  args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'],
});
const phone = await browser.newPage();
await phone.goto('http://localhost:8099/fuente/index.html');

/** Parte de la imagen que no es transparente, de 0 a 1. */
const opaque = async (name, file) => phone.evaluate(async (data) => {
  const image = new Image();
  image.src = data;
  await image.decode();
  const canvas = new OffscreenCanvas(image.width, image.height);
  const context = canvas.getContext('2d');
  context.drawImage(image, 0, 0);
  const { data: pixels } = context.getImageData(0, 0, image.width, image.height);
  let count = 0;
  for (let i = 3; i < pixels.length; i += 4) if (pixels[i] > 200) count++;
  return count / (pixels.length / 4);
}, await screenshot(obs, name, file));

async function waitFor(check, seconds) {
  for (let i = 0; i < seconds; i++) {
    if (await check()) return true;
    await sleep(1000);
  }
  return false;
}

let ok = true;
// Con h264 el teléfono llega 25 s después de abrir OBS, como en la vida real.
for (const [codec, wait] of [['h264', 25_000], ['vp8', 4_000]]) {
  const session = { room: random(16), stream: random(16), key: random(32) };
  const name = `fuente-${codec}`;
  const hash = `#v=1&r=${session.room}&s=${session.stream}&k=${session.key}`;
  await addBrowserSource(obs, 'Video', name, `http://localhost:8099/fuente/index.html${hash}`);
  await sleep(wait);
  const before = await opaque(name);

  await phone.evaluate(async ({ session, codec }) => {
    const media = await navigator.mediaDevices.getUserMedia({ video: { width: 1280, height: 720 }, audio: true });
    window.pong = null;
    window.vdo = new VDONinjaSDK({ password: session.key, salt: 'vdo.ninja', label: 'prueba' });
    vdo.addEventListener('dataReceived', ({ detail }) => { if (detail.data?.type === 'pong') window.pong = detail.data; });
    await vdo.connect();
    await vdo.joinRoom({ room: session.room });
    await vdo.publish(media, { room: session.room, streamID: session.stream, media: { video: { codec } } });
  }, { session, codec });

  const appeared = await waitFor(async () => (await opaque(name, `${name}-en-vivo`)) > 0.9, 40);
  await phone.evaluate(() => vdo.sendData({ type: 'ping', t: Date.now() }));
  const ponged = await waitFor(() => phone.evaluate(() => window.pong !== null), 5);
  const sound = await phone.evaluate(() => window.pong?.sound === true);
  // El tono de prueba de Chrome es intermitente: se pregunta varias veces.
  const level = await phone.evaluate(async () => {
    let max = 0;
    for (let i = 0; i < 15; i++) {
      vdo.sendData({ type: 'ping', t: Date.now() });
      await new Promise((r) => setTimeout(r, 200));
      max = Math.max(max, window.pong?.level ?? 0);
    }
    return max;
  });
  const used = await phone.evaluate(async () => {
    for (const { publisher } of vdo.connections.values()) {
      const stats = [...(await publisher.pc.getStats()).values()];
      const out = stats.find((s) => s.type === 'outbound-rtp' && s.kind === 'video');
      return `${stats.find((s) => s.id === out.codecId)?.mimeType} ${out.frameWidth}×${out.frameHeight}`;
    }
  });
  await phone.evaluate(() => vdo.disconnect());
  const vanished = await waitFor(async () => (await opaque(name, `${name}-al-cortar`)) === 0, 40);

  report(`Video ${codec} (${used}): antes ${before === 0 ? 'transparente' : 'NO transparente'}, ` +
    `${appeared ? 'aparece' : 'NO aparece'}, ping ${ponged ? 'responde' : 'NO responde'}, sonido ${sound ? 'activo' : 'INACTIVO'} (nivel ${Math.round(level * 100)} %), ` +
    `al cortar ${vanished ? 'transparente' : 'NO transparente'}`);
  ok &&= before === 0 && appeared && ponged && sound && level > 0 && vanished;
  await obs.request('RemoveInput', { inputName: name });
}
await browser.close();
process.exit(ok ? 0 : 1);
