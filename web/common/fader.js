/** Decide cuándo debe verse la imagen del teléfono. No anima: solo responde sí o no. */
export class Fader {
  #stallMs;
  #lastFrame = null;
  #cameraOn = true;
  #ended = false;
  #connected = false;

  constructor({ stallMs = 1500 } = {}) { this.#stallMs = stallMs; }

  /** Empieza una conexión nueva: lo que dijo la anterior ya no cuenta. */
  connected() {
    this.#lastFrame = null;
    this.#cameraOn = true;
    this.#ended = false;
    this.#connected = true;
  }

  disconnected() {
    this.#lastFrame = null;
    this.#connected = false;
  }

  frame(now) { if (this.#cameraOn && !this.#ended) this.#lastFrame = now; }

  message(message) {
    if (message?.v !== 1) return;
    if (message.type === 'bye') this.#ended = true;
    if (message.type === 'video') this.#cameraOn = message.on === true;
    if (this.#ended || !this.#cameraOn) this.#lastFrame = null;
  }

  /** El sonido sigue a la imagen, salvo que la cámara se apague a propósito. */
  audible(now) { return this.tick(now) || (this.#connected && !this.#ended && !this.#cameraOn); }

  tick(now) { return this.#lastFrame !== null && now - this.#lastFrame <= this.#stallMs; }
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

/** Repite `attempt` hasta que funcione, esperando 1, 2, 4 y luego 8 segundos. */
export async function retryForever(attempt, { wait = sleep } = {}) {
  for (let delay = 1000; ; delay = Math.min(delay * 2, 8000)) {
    try { return await attempt(); } catch { await wait(delay); }
  }
}
