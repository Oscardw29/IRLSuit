import test from 'node:test';
import assert from 'node:assert/strict';
import { h264First, preferH264, raiseH264Level } from '../common/codec.js';

const codecs = [{ mimeType: 'video/VP8' }, { mimeType: 'video/rtx' }, { mimeType: 'video/H264', sdpFmtpLine: 'a' }, { mimeType: 'video/H264', sdpFmtpLine: 'b' }];

test('H.264 va primero y los demás quedan de reserva en su orden', () => {
  assert.deepEqual(h264First(codecs).map((c) => c.mimeType), ['video/H264', 'video/H264', 'video/VP8', 'video/rtx']);
});

test('sube el nivel de H.264 a 5.2 sin tocar el perfil ni otros códecs', () => {
  const sdp = ['a=fmtp:102 level-asymmetry-allowed=1;packetization-mode=1;profile-level-id=42e01f', 'a=fmtp:98 profile-id=0', 'a=fmtp:112 profile-level-id=64001F'].join('\r\n');
  assert.equal(raiseH264Level(sdp),
    ['a=fmtp:102 level-asymmetry-allowed=1;packetization-mode=1;profile-level-id=42e034', 'a=fmtp:98 profile-id=0', 'a=fmtp:112 profile-level-id=640034'].join('\r\n'));
});

test('se aplica al video, no al audio, antes de responder', async () => {
  const order = [];
  const transceiver = (kind) => ({ receiver: { track: { kind } }, setCodecPreferences: (list) => order.push(`${kind}:${list[0].mimeType}`) });
  class Fake {
    getTransceivers() { return [transceiver('audio'), transceiver('video')]; }
    async createAnswer() { order.push('respuesta'); return { type: 'answer', sdp: 'a=fmtp:1 profile-level-id=42e01f' }; }
  }
  const answer = await new (preferH264(Fake, () => codecs))().createAnswer();
  assert.deepEqual(answer, { type: 'answer', sdp: 'a=fmtp:1 profile-level-id=42e034' });
  assert.deepEqual(order, ['video:video/H264', 'respuesta']);
});
