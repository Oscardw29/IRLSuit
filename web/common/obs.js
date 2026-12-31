// Cliente mínimo de OBS WebSocket 5.
// Protocolo: https://github.com/obsproject/obs-websocket/blob/master/docs/generated/protocol.md

const RETRY_MS = 3000;
const WRONG_PASSWORD = 4009;

async function sha256Base64(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return btoa(String.fromCharCode(...new Uint8Array(digest)));
}

export async function computeAuth(password, salt, challenge) {
  return sha256Base64((await sha256Base64(password + salt)) + challenge);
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
