import test from 'node:test';
import assert from 'node:assert/strict';
import { parseSessionLink } from '../common/link.js';

const room = 'a1b2c3d4e5f6g7h8';
const stream = 'h8g7f6e5d4c3b2a1';
const key = 'k'.repeat(31) + '9';
const good = `#v=1&r=${room}&s=${stream}&k=${key}`;

test('lee un enlace completo', () => {
  assert.deepEqual(parseSessionLink(good), { room, stream, key, diag: false, fade: 500 });
  assert.equal(parseSessionLink(good + '&diag=1').diag, true);
});

test('ignora espacios pegados por accidente', () => {
  assert.deepEqual(parseSessionLink(` ${good} \n`), { room, stream, key, diag: false, fade: 500 });
  assert.deepEqual(parseSessionLink(good + '%20'), { room, stream, key, diag: false, fade: 500 });
});

test('rechaza enlaces incompletos o ajenos', () => {
  for (const bad of [
    '', '#', '#diag=1',
    `#v=1&r=${room}&s=${stream}`,                     // sin clave
    good.slice(0, -5),                                // clave cortada al copiar
    good.replace(room, 'a1b2-c3d4e5f6g7h'),           // el SDK cambiaría el guion
    good.replace('v=1', 'v=2'),
  ]) assert.equal(parseSessionLink(bad), null, bad);
});

test('lee la duración del fade y descarta valores absurdos', () => {
  assert.equal(parseSessionLink(good + '&f=1200').fade, 1200);
  assert.equal(parseSessionLink(good + '&f=0').fade, 0);
  for (const bad of ['-5', 'x', '99999']) assert.equal(parseSessionLink(`${good}&f=${bad}`).fade, 500);
});
