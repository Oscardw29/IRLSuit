// Cliente mínimo de OBS WebSocket 5.
// Protocolo: https://github.com/obsproject/obs-websocket/blob/master/docs/generated/protocol.md

const RETRY_MS = 3000;
const WRONG_PASSWORD = 4009;

// SHA-256 propio porque crypto.subtle no existe en las páginas locales de OBS
// (http://absolute/…), que Chromium no considera un origen seguro.
const PRIMES = [];
for (let n = 2; PRIMES.length < 64; n++) if (PRIMES.every((p) => n % p)) PRIMES.push(n);
const fraction = (x) => ((x - Math.floor(x)) * 2 ** 32) | 0;
const K = PRIMES.map((p) => fraction(Math.cbrt(p)));
const H = PRIMES.slice(0, 8).map((p) => fraction(Math.sqrt(p)));
const rotr = (x, n) => (x >>> n) | (x << (32 - n));

function sha256(bytes) {
  const padded = new Uint8Array(((bytes.length + 8) >> 6) * 64 + 64);
  padded.set(bytes);
  padded[bytes.length] = 0x80;
  const view = new DataView(padded.buffer);
  view.setUint32(padded.length - 8, Math.floor(bytes.length / 2 ** 29));
  view.setUint32(padded.length - 4, bytes.length << 3);

  const hash = Int32Array.from(H);
  const w = new Int32Array(64);
  for (let offset = 0; offset < padded.length; offset += 64) {
    let [a, b, c, d, e, f, g, h] = hash;
    for (let i = 0; i < 64; i++) {
      if (i < 16) w[i] = view.getInt32(offset + i * 4);
      else {
        const x = w[i - 15];
        const y = w[i - 2];
        w[i] = w[i - 16] + (rotr(x, 7) ^ rotr(x, 18) ^ (x >>> 3)) + w[i - 7] + (rotr(y, 17) ^ rotr(y, 19) ^ (y >>> 10));
      }
      const t1 = (h + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g)) + K[i] + w[i]) | 0;
      const t2 = ((rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
      [a, b, c, d, e, f, g, h] = [(t1 + t2) | 0, a, b, c, (d + t1) | 0, e, f, g];
    }
    [a, b, c, d, e, f, g, h].forEach((value, i) => { hash[i] += value; });
  }
  const out = new DataView(new ArrayBuffer(32));
  hash.forEach((value, i) => out.setInt32(i * 4, value));
  return new Uint8Array(out.buffer);
}

function sha256Base64(text) {
  return btoa(String.fromCharCode(...sha256(new TextEncoder().encode(text))));
}

export async function computeAuth(password, salt, challenge) {
  return sha256Base64(sha256Base64(password + salt) + challenge);
}

export class ObsClient {
  /** Recibe 'connecting' | 'ready' | 'wrong-password' | 'unreachable'. */
  onstate = () => {};

  #options;
  #socket = null;
  #ready = false;
  #retry = null;
  #nextId = 1;
  #pending = new Map();
  #resolveConnect = null;
  #rejectConnect = null;

  constructor({ url, password, WebSocketImpl = globalThis.WebSocket }) {
    this.#options = { url, password, WebSocketImpl };
  }

  /** Se cumple en la primera conexión; reintenta mientras OBS no responda. */
  connect() {
    return new Promise((resolve, reject) => {
      this.#resolveConnect = resolve;
      this.#rejectConnect = reject;
      this.#open();
    });
  }

  request(requestType, requestData) {
    if (!this.#ready) return Promise.reject(new Error('OBS no está conectado'));
    const requestId = String(this.#nextId++);
    return new Promise((resolve, reject) => {
      this.#pending.set(requestId, { resolve, reject });
      this.#send(6, { requestType, requestId, requestData });
    });
  }

  close() {
    clearTimeout(this.#retry);
    const socket = this.#socket;
    this.#socket = null;
    socket?.close();
    this.#failPending();
  }

  #open() {
    const { url, WebSocketImpl } = this.#options;
    this.onstate('connecting');
    const socket = new WebSocketImpl(url);
    this.#socket = socket;
    socket.onmessage = ({ data }) => this.#receive(socket, JSON.parse(data));
    socket.onclose = ({ code }) => this.#closed(socket, code);
  }

  #send(op, d) {
    this.#socket.send(JSON.stringify({ op, d }));
  }

  async #receive(socket, { op, d }) {
    if (socket !== this.#socket) return; // llegó después de close()
    if (op === 0) {
      const identify = { rpcVersion: 1, eventSubscriptions: 0 };
      if (d.authentication) {
        const { salt, challenge } = d.authentication;
        identify.authentication = await computeAuth(this.#options.password, salt, challenge);
      }
      if (socket === this.#socket) this.#send(1, identify);
    } else if (op === 2) {
      this.#ready = true;
      this.onstate('ready');
      this.#resolveConnect();
    } else if (op === 7) {
      const pending = this.#pending.get(d.requestId);
      this.#pending.delete(d.requestId);
      if (d.requestStatus.result) pending?.resolve(d.responseData ?? {});
      else pending?.reject(new Error(d.requestStatus.comment ?? `OBS rechazó la orden (${d.requestStatus.code})`));
    }
  }

  #closed(socket, code) {
    if (socket !== this.#socket) return;
    this.#socket = null;
    this.#failPending();
    if (code === WRONG_PASSWORD) {
      this.onstate('wrong-password');
      this.#rejectConnect(new Error('Contraseña incorrecta'));
      return;
    }
    this.onstate('unreachable');
    this.#retry = setTimeout(() => this.#open(), RETRY_MS);
  }

  #failPending() {
    this.#ready = false;
    for (const { reject } of this.#pending.values()) reject(new Error('Se perdió la conexión con OBS'));
    this.#pending.clear();
  }
}
