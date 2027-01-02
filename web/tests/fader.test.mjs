import test from 'node:test';
import assert from 'node:assert/strict';
import { Fader, retryForever } from '../common/fader.js';

test('no se ve nada antes del primer fotograma', () => {
  const f = new Fader();
  assert.equal(f.tick(0), false);
  f.frame(10);
  assert.equal(f.tick(10), true);
});

test('sin fotogramas durante 1,5 s da por perdida la señal', () => {
  const f = new Fader();
  f.frame(1000);
  assert.equal(f.tick(2499), true);
  assert.equal(f.tick(2501), false);
  f.frame(3000);
  assert.equal(f.tick(3000), true);
});

test('apagar la cámara la oculta al instante y volver a encenderla espera imagen', () => {
  const f = new Fader();
  f.frame(0);
  f.message({ v: 1, type: 'video', on: false });
  assert.equal(f.tick(1), false);
  f.frame(2);
  assert.equal(f.tick(2), false);
  f.message({ v: 1, type: 'video', on: true });
  assert.equal(f.tick(3), false);
  f.frame(4);
  assert.equal(f.tick(4), true);
});

test('tras detener, un fotograma tardío no la revive; una conexión nueva sí', () => {
  const f = new Fader();
  f.frame(0);
  f.message({ v: 1, type: 'bye' });
  f.frame(5);
  assert.equal(f.tick(5), false);
  f.connected();
  f.frame(10);
  assert.equal(f.tick(10), true);
});

test('ignora mensajes que no conoce', () => {
  const f = new Fader();
  f.frame(0);
  for (const m of [null, 'x', { v: 2, type: 'bye' }, { v: 1, type: 'otro' }]) f.message(m);
  assert.equal(f.tick(1), true);
});

test('reintenta sin límite esperando 1, 2, 4 y luego 8 segundos', async () => {
  const waits = [];
  let attempts = 0;
  const result = await retryForever(async () => {
    attempts++;
    if (attempts < 6) throw new Error('sin red');
    return 'listo';
  }, { wait: async (ms) => { waits.push(ms); } });
  assert.equal(result, 'listo');
  assert.deepEqual(waits, [1000, 2000, 4000, 8000, 8000]);
});
