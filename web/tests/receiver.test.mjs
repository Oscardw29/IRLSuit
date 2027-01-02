import test from 'node:test';
import assert from 'node:assert/strict';
import { Receiver } from '../common/receiver.js';

const STREAM = 'h8g7f6e5d4c3b2a1';
const flush = () => new Promise((r) => setImmediate(r));

class FakeMediaStream {
  tracks = [];
  getTracks() { return [...this.tracks]; }
  addTrack(track) { this.tracks.push(track); }
  removeTrack(track) { this.tracks = this.tracks.filter((t) => t !== track); }
}

function setup({ playErrors = [] } = {}) {
  const vdo = Object.assign(new EventTarget(), {
    views: 0,
    sent: [],
    async view() { this.views++; },
    sendData(data, uuid) { this.sent.push([data, uuid]); return true; },
  });
  const video = Object.assign(new EventTarget(), {
    muted: false,
    srcObject: null,
    style: { opacity: 0 },
    volume: 1,
    frame: null,
    async play() { const name = playErrors.shift(); if (name) throw Object.assign(new Error(name), { name }); },
    requestVideoFrameCallback(callback) { this.frame = callback; },
  });
  let clock = 0;
  const receiver = new Receiver({ video, stream: STREAM, fadeMs: 500, MediaStreamImpl: FakeMediaStream, now: () => clock });
  receiver.attach(vdo);
  const statuses = [];
  receiver.onstatus = (s) => statuses.push(s);
  const emit = (type, detail) => vdo.dispatchEvent(new CustomEvent(type, { detail }));
  return {
    vdo, video, receiver, statuses, emit,
    opacity: () => Number(video.style.opacity.toFixed(2)),
    advance: (ms) => { clock += ms; },
    drawFrame: () => video.frame?.(),
    /** Deja pasar el tiempo como en la página, con o sin imagen. */
    run(ms, { frames = true } = {}) {
      for (let t = 0; t < ms; t += 50) {
        clock += 50;
        if (frames) video.frame?.();
        receiver.update();
      }
    },
    phoneSends: (uuid) => {
      emit('track', { uuid, streamID: STREAM, track: { kind: 'audio' } });
      emit('track', { uuid, streamID: STREAM, track: { kind: 'video' } });
    },
  };
}

test('no silencia el video si la segunda pista interrumpe la primera reproducción', async () => {
  const s = setup({ playErrors: ['AbortError'] });
  s.phoneSends('tel-1');
  await flush();
  assert.equal(s.video.muted, false);
});

test('se silencia solo si el navegador bloquea el sonido', async () => {
  const s = setup({ playErrors: ['NotAllowedError', 'NotAllowedError'] });
  s.phoneSends('tel-1');
  await flush();
  assert.equal(s.video.muted, true);
});

test('no pide otra vez el video mientras sigue llegando', () => {
  const s = setup();
  s.receiver.view();
  s.phoneSends('tel-1');
  s.drawFrame();
  s.advance(500);
  s.emit('videoaddedtoroom', { streamID: STREAM });
  assert.equal(s.vdo.views, 1);
});

test('lo pide de nuevo si el video quedó congelado y el teléfono vuelve', () => {
  const s = setup();
  s.receiver.view();
  s.phoneSends('tel-1');
  s.drawFrame();
  s.advance(2500);
  s.emit('videoaddedtoroom', { streamID: 'otro' });
  assert.equal(s.vdo.views, 1);
  s.emit('videoaddedtoroom', { streamID: STREAM });
  assert.equal(s.vdo.views, 2);
});

test('el adiós tardío de una conexión vieja no tapa el video nuevo', () => {
  const s = setup();
  s.phoneSends('viejo');
  s.phoneSends('nuevo');
  s.run(1000);
  s.emit('peerDisconnected', { uuid: 'viejo', streamID: STREAM });
  s.run(1000);
  assert.equal(s.opacity(), 1);
  s.emit('peerDisconnected', { uuid: 'nuevo', streamID: STREAM });
  s.run(1000, { frames: false });
  assert.equal(s.opacity(), 0);
  assert.equal(s.video.srcObject, null);
  assert.equal(s.statuses.at(-1), 'Sin señal');
});

test('imagen y sonido entran y salen a la par, y el último fotograma dura lo que el fade', () => {
  const s = setup();
  s.phoneSends('tel');
  s.receiver.update();
  assert.equal(s.opacity(), 0);
  s.run(250);
  assert.ok(s.opacity() > 0.3 && s.opacity() < 0.7, `a mitad: ${s.opacity()}`);
  assert.equal(s.video.volume, Number(s.video.style.opacity));
  s.run(500);
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'bye' } });
  s.emit('peerDisconnected', { uuid: 'tel' });
  s.run(200, { frames: false });
  assert.ok(s.video.srcObject, 'aún se desvanece');
  s.run(500, { frames: false });
  assert.equal(s.video.srcObject, null);
});

test('si la red se cae, sale sola y vuelve sola', () => {
  const s = setup();
  s.phoneSends('tel');
  s.run(1000);
  s.run(1400, { frames: false });
  assert.equal(s.opacity(), 1);
  s.run(1000, { frames: false });
  assert.equal(s.opacity(), 0);
  assert.ok(s.video.srcObject, 'la conexión sigue abierta');
  s.run(1000);
  assert.equal(s.opacity(), 1);
});

test('aplica la espera que pide el teléfono, sin pasar de 4 segundos', () => {
  const s = setup();
  const receivers = [{}, {}];
  s.vdo.connections = new Map([['tel', { viewer: { pc: { getReceivers: () => receivers } } }]]);
  s.phoneSends('tel');
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'buffer', ms: 800 } });
  assert.deepEqual(receivers.map((r) => r.jitterBufferTarget), [800, 800]);
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'buffer', ms: 99999 } });
  assert.equal(receivers[0].jitterBufferTarget, 4000);
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'buffer', ms: 'x' } });
  assert.equal(receivers[0].jitterBufferTarget, 4000);
});

test('apagar la cámara no calla el sonido; cortar o detener, sí', () => {
  const s = setup();
  s.phoneSends('tel');
  s.run(1000);
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'video', on: false } });
  s.run(3000, { frames: false });
  assert.equal(s.opacity(), 0);
  assert.equal(s.video.volume, 1);
  s.emit('dataReceived', { uuid: 'tel', data: { v: 1, type: 'bye' } });
  s.run(1000, { frames: false });
  assert.equal(s.video.volume, 0);
});

test('si el teléfono cambia de red antes de que la imagen se congele, la pide igual', () => {
  const s = setup();
  s.receiver.view();
  s.phoneSends('tel');
  s.run(1000);
  s.run(1500, { frames: false });
  s.emit('videoaddedtoroom', { streamID: STREAM });
  assert.equal(s.vdo.views, 1);
  s.run(3000, { frames: false });
  assert.equal(s.vdo.views, 2);
});

test('si la imagen sigue llegando tras ese aviso, no la pide otra vez', () => {
  const s = setup();
  s.receiver.view();
  s.phoneSends('tel');
  s.run(1000);
  s.emit('videoaddedtoroom', { streamID: STREAM });
  s.run(5000);
  assert.equal(s.vdo.views, 1);
});

test('solo obedece al teléfono que está al aire', () => {
  const s = setup();
  s.phoneSends('tel');
  s.run(1000);
  s.emit('dataReceived', { uuid: 'otro', data: { v: 1, type: 'bye' } });
  s.run(500);
  assert.equal(s.opacity(), 1);
});

test('responde al ping y dice si se oye y a qué nivel', async () => {
  const s = setup();
  s.receiver.soundLevel = async () => 0.25;
  s.phoneSends('tel-1');
  s.emit('dataReceived', { uuid: 'tel-1', data: { type: 'ping', t: 7 } });
  await flush();
  s.video.muted = true;
  s.emit('dataReceived', { uuid: 'tel-1', data: { type: 'ping', t: 8 } });
  await flush();
  assert.deepEqual(s.vdo.sent, [
    [{ type: 'pong', t: 7, sound: true, level: 0.25 }, 'tel-1'],
    [{ type: 'pong', t: 8, sound: false, level: 0.25 }, 'tel-1'],
  ]);
});
