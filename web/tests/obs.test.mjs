import test from 'node:test';
import assert from 'node:assert/strict';
import { computeAuth, ObsClient } from '../common/obs.js';

const SALT = 'lM1GncleQOaCu9lT1yeUZhFYnqhsLLP1G5lAGo3ixaI=';
const CHALLENGE = '+IxH4CnCiqpX1rM9scsNynZzbOe4KhDeYcTNS3PDaeY=';
const HELLO = { op: 0, d: { rpcVersion: 1, authentication: { challenge: CHALLENGE, salt: SALT } } };

const flush = () => new Promise((r) => setImmediate(r));
async function until(check) {
  for (let i = 0; i < 200; i++) { if (check()) return; await flush(); }
  assert.fail('no se cumplió la condición');
}

/** OBS de mentira: guarda lo que recibe y deja responder a mano. */
function fakeObs() {
  const sockets = [];
  class FakeWebSocket {
    constructor(url) { this.url = url; this.sent = []; sockets.push(this); }
    send(text) { this.sent.push(JSON.parse(text)); }
    close() { this.closed = true; this.onclose?.({ code: 1000 }); }
    receive(message) { this.onmessage?.({ data: JSON.stringify(message) }); }
    drop(code) { this.onclose?.({ code }); }
  }
  return { sockets, FakeWebSocket };
}

async function connected(password = 'supersecretpassword') {
  const { sockets, FakeWebSocket } = fakeObs();
  const states = [];
  const client = new ObsClient({ url: 'ws://127.0.0.1:4455', password, WebSocketImpl: FakeWebSocket });
  client.onstate = (s) => states.push(s);
  const ready = client.connect();
  sockets[0].receive(HELLO);
  await until(() => sockets[0].sent.length === 1);
  sockets[0].receive({ op: 2, d: { negotiatedRpcVersion: 1 } });
  await ready;
  return { client, sockets, states };
}

test('calcula la autenticación de OBS WebSocket 5', async () => {
  assert.equal(await computeAuth('supersecretpassword', SALT, CHALLENGE),
    '1Ct943GAT+6YQUUX47Ia/ncufilbe6+oD6lY+5kaCu4=');
});

test('calcula la autenticación sin crypto.subtle, como en una página local de OBS', async (t) => {
  const original = Object.getOwnPropertyDescriptor(globalThis, 'crypto');
  Object.defineProperty(globalThis, 'crypto', { value: {}, configurable: true });
  t.after(() => Object.defineProperty(globalThis, 'crypto', original));
  assert.equal(await computeAuth('supersecretpassword', SALT, CHALLENGE),
    '1Ct943GAT+6YQUUX47Ia/ncufilbe6+oD6lY+5kaCu4=');
});

test('calcula igual con contraseñas largas o con acentos', async () => {
  // Valores de referencia calculados con hashlib de Python.
  assert.equal(await computeAuth('contraseña muy larga ñandú '.repeat(5), 'sal', 'reto'), '4/bZhayF2WHswID39CvnzAEpZcREB8Vlfc1khcHnJ8Q=');
  assert.equal(await computeAuth('', '', ''), 'XEB0z23rR/W2r5xf4+C70OQrlZb+iKxU1ca275h+DyA=');
});

test('se identifica al recibir el saludo', async () => {
  const { sockets, states } = await connected();
  assert.deepEqual(sockets[0].sent[0], {
    op: 1, d: { rpcVersion: 1, eventSubscriptions: 0, authentication: '1Ct943GAT+6YQUUX47Ia/ncufilbe6+oD6lY+5kaCu4=' },
  });
  assert.deepEqual(states, ['connecting', 'ready']);
});

test('se identifica sin clave si OBS no la pide', async () => {
  const { sockets, FakeWebSocket } = fakeObs();
  const client = new ObsClient({ url: 'ws://x', password: '', WebSocketImpl: FakeWebSocket });
  client.connect();
  sockets[0].receive({ op: 0, d: { rpcVersion: 1 } });
  await until(() => sockets[0].sent.length === 1);
  assert.equal('authentication' in sockets[0].sent[0].d, false);
});

test('con la contraseña equivocada avisa y no reintenta', async (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const { sockets, FakeWebSocket } = fakeObs();
  const states = [];
  const client = new ObsClient({ url: 'ws://x', password: 'mala', WebSocketImpl: FakeWebSocket });
  client.onstate = (s) => states.push(s);
  const ready = client.connect();
  sockets[0].receive(HELLO);
  sockets[0].drop(4009);
  await assert.rejects(ready, /Contraseña incorrecta/);
  t.mock.timers.tick(60_000);
  assert.equal(sockets.length, 1);
  assert.deepEqual(states, ['connecting', 'wrong-password']);
});

test('si OBS no responde, reintenta cada 3 segundos', async (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const { sockets, FakeWebSocket } = fakeObs();
  const states = [];
  const client = new ObsClient({ url: 'ws://x', password: 'p', WebSocketImpl: FakeWebSocket });
  client.onstate = (s) => states.push(s);
  client.connect();
  sockets[0].drop(1006);
  assert.deepEqual(states, ['connecting', 'unreachable']);
  t.mock.timers.tick(2_999);
  assert.equal(sockets.length, 1);
  t.mock.timers.tick(1);
  assert.equal(sockets.length, 2);
});

test('empareja respuestas simultáneas por requestId', async () => {
  const { client, sockets } = await connected();
  const a = client.request('GetSceneList');
  const b = client.request('SetCurrentProgramScene', { sceneName: 'B' });
  const [ra, rb] = sockets[0].sent.slice(1);
  assert.equal(ra.op, 6);
  assert.deepEqual([rb.d.requestType, rb.d.requestData], ['SetCurrentProgramScene', { sceneName: 'B' }]);
  const reply = (r, result, responseData) =>
    sockets[0].receive({ op: 7, d: { requestType: r.d.requestType, requestId: r.d.requestId, requestStatus: result, responseData } });
  reply(rb, { result: true, code: 100 });
  reply(ra, { result: true, code: 100 }, { scenes: [{ sceneName: 'A' }] });
  assert.deepEqual(await a, { scenes: [{ sceneName: 'A' }] });
  assert.deepEqual(await b, {});
});

test('una petición rechazada o cortada falla en vez de quedarse esperando', async () => {
  const { client, sockets } = await connected();
  const bad = client.request('SetCurrentProgramScene', { sceneName: 'X' });
  sockets[0].receive({ op: 7, d: { requestId: sockets[0].sent[1].d.requestId, requestStatus: { result: false, code: 600, comment: 'No existe' } } });
  await assert.rejects(bad, /No existe/);
  const cut = client.request('GetSceneList');
  sockets[0].drop(1006);
  await assert.rejects(cut, /OBS/);
  await assert.rejects(client.request('GetSceneList'), /OBS/);
  client.close();
});

test('tras close() ignora los mensajes que lleguen tarde', async () => {
  const { sockets, FakeWebSocket } = fakeObs();
  const states = [];
  const client = new ObsClient({ url: 'ws://x', password: '', WebSocketImpl: FakeWebSocket });
  client.onstate = (s) => states.push(s);
  client.connect();
  client.close();
  sockets[0].receive({ op: 2, d: {} });
  await flush();
  assert.deepEqual(states, ['connecting']);
  await assert.rejects(client.request('GetSceneList'), /OBS no está conectado/);
});

test('close() detiene los reintentos', async (t) => {
  t.mock.timers.enable({ apis: ['setTimeout'] });
  const { sockets, FakeWebSocket } = fakeObs();
  const client = new ObsClient({ url: 'ws://x', password: 'p', WebSocketImpl: FakeWebSocket });
  client.connect();
  sockets[0].drop(1006);
  client.close();
  t.mock.timers.tick(60_000);
  assert.equal(sockets.length, 1);
});
