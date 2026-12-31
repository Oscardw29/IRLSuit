import test from 'node:test';
import assert from 'node:assert/strict';
import { parseSessionLink } from '../common/link.js';

const room = 'a1b2c3d4e5f6g7h8';
const stream = 'h8g7f6e5d4c3b2a1';
const key = 'k'.repeat(31) + '9';
const good = `#v=1&r=${room}&s=${stream}&k=${key}`;

test('lee un enlace completo', () => {
  assert.deepEqual(parseSessionLink(good), { room, stream, key, diag: false });
  assert.equal(parseSessionLink(good + '&diag=1').diag, true);
});

test('ignora espacios pegados por accidente', () => {
  assert.deepEqual(parseSessionLink(` ${good} \n`), { room, stream, key, diag: false });
  assert.deepEqual(parseSessionLink(good + '%20'), { room, stream, key, diag: false });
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
