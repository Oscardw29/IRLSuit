import test from 'node:test';
import assert from 'node:assert/strict';
import { h264First, preferH264 } from '../common/codec.js';

const codecs = [{ mimeType: 'video/VP8' }, { mimeType: 'video/rtx' }, { mimeType: 'video/H264', sdpFmtpLine: 'a' }, { mimeType: 'video/H264', sdpFmtpLine: 'b' }];

test('H.264 va primero y los demás quedan de reserva en su orden', () => {
  assert.deepEqual(h264First(codecs).map((c) => c.mimeType), ['video/H264', 'video/H264', 'video/VP8', 'video/rtx']);
});

test('se aplica al video, no al audio, antes de responder', () => {
  const order = [];
  const transceiver = (kind) => ({ receiver: { track: { kind } }, setCodecPreferences: (list) => order.push(`${kind}:${list[0].mimeType}`) });
  class Fake {
    getTransceivers() { return [transceiver('audio'), transceiver('video')]; }
    createAnswer() { order.push('respuesta'); return 'sdp'; }
  }
  assert.equal(new (preferH264(Fake, () => codecs))().createAnswer(), 'sdp');
  assert.deepEqual(order, ['video:video/H264', 'respuesta']);
});
