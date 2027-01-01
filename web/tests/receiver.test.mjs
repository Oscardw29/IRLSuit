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
  const classes = new Set();
  const video = Object.assign(new EventTarget(), {
    muted: false,
    srcObject: null,
    classList: { add: (c) => classes.add(c), remove: (c) => classes.delete(c) },
    frame: null,
    async play() { const name = playErrors.shift(); if (name) throw Object.assign(new Error(name), { name }); },
    requestVideoFrameCallback(callback) { this.frame = callback; },
  });
  let clock = 0;
  const receiver = new Receiver({ vdo, video, stream: STREAM, MediaStreamImpl: FakeMediaStream, now: () => clock });
  const statuses = [];
  receiver.onstatus = (s) => statuses.push(s);
  const emit = (type, detail) => vdo.dispatchEvent(new CustomEvent(type, { detail }));
  return {
    vdo, video, receiver, statuses, emit,
    isLive: () => classes.has('live'),
    advance: (ms) => { clock += ms; },
    drawFrame: () => video.frame?.(),
    phoneSends: (uuid) => {
      emit('track', { uuid, streamID: STREAM, track: { kind: 'audio' } });
      emit('track', { uuid, streamID: STREAM, track: { kind: 'video' } });
      video.dispatchEvent(new Event('playing'));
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
  s.emit('peerDisconnected', { uuid: 'viejo', streamID: STREAM });
  assert.equal(s.isLive(), true);
  s.emit('peerDisconnected', { uuid: 'nuevo', streamID: STREAM });
  assert.equal(s.isLive(), false);
  assert.equal(s.video.srcObject, null);
  assert.equal(s.statuses.at(-1), 'Sin señal');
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
