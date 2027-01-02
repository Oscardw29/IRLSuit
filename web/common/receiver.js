import { Fader } from './fader.js';

/** Sin fotogramas nuevos durante este tiempo, el video se da por congelado. */
const FROZEN_MS = 2000;

/**
 * Muestra en un <video> lo que envía un teléfono por VDO.Ninja, con fade de
 * imagen y sonido al aparecer, al cortar y al perder la señal.
 */
export class Receiver {
  onstatus = () => {};
  /** uuid del teléfono que está enviando, o null. */
  publisher = null;

  #vdo = null;
  #video;
  #stream;
  #fadeMs;
  #MediaStream;
  #now;
  #fader = new Fader();
  #lastFrame = 0;
  #lastUpdate = null;
  #visible = false;
  #level = 0; // avance del fade de la imagen, de 0 a 1
  #volume = 0; // lo mismo, del sonido
  #recheckAt = Infinity;

  constructor({ video, stream, fadeMs = 500, MediaStreamImpl = globalThis.MediaStream, now = () => performance.now() }) {
    this.#video = video;
    this.#stream = stream;
    this.#fadeMs = fadeMs;
    this.#MediaStream = MediaStreamImpl;
    this.#now = now;

    const drawn = () => {
      this.#lastFrame = this.#now();
      this.#fader.frame(this.#lastFrame);
      video.requestVideoFrameCallback(drawn);
    };
    video.requestVideoFrameCallback(drawn);
  }

  /** Empieza a usar una instancia ya conectada del SDK. Los avisos de la anterior se ignoran. */
  attach(vdo) {
    this.#vdo = vdo;
    const on = (type, handler) => vdo.addEventListener(type, ({ detail }) => {
      if (this.#vdo === vdo) handler(detail);
    });
    on('track', (detail) => {
      if (detail.uuid !== this.publisher) this.#fader.connected();
      this.publisher = detail.uuid;
      this.#show(detail.track);
    });
    on('peerDisconnected', (detail) => {
      // Solo por uuid: tras reabrir la app, la conexión vieja se despide tarde con el mismo streamID.
      if (!this.publisher || detail?.uuid !== this.publisher) return;
      this.publisher = null;
      this.#fader.disconnected();
    });
    on('videoaddedtoroom', (detail) => {
      // El SDK ya atiende el primer inicio. Pedirlo con el video en marcha crea un segundo envío.
      // Se comprueba ahora y un momento después: tras un cambio de red la imagen puede no haberse congelado aún.
      if (detail?.streamID !== this.#stream || !this.publisher) return;
      if (this.#isFrozen()) this.view();
      else this.#recheckAt = this.#now() + FROZEN_MS + 500;
    });
    on('dataReceived', (detail) => this.#receive(detail));
  }

  view() {
    this.#vdo.view(this.#stream, { audio: true, video: true, label: 'OBS' }).catch(() => {});
  }

  /** Avanza el fade. Se llama varias veces por segundo. */
  update() {
    const now = this.#now();
    const elapsed = now - (this.#lastUpdate ?? now);
    this.#lastUpdate = now;
    const visible = this.#fader.tick(now);
    const step = this.#fadeMs > 0 ? elapsed / this.#fadeMs : 1;
    const fade = (value, on) => Math.min(1, Math.max(0, value + (on ? step : -step)));
    this.#level = fade(this.#level, visible);
    this.#volume = fade(this.#volume, this.#fader.audible(now));
    this.#video.style.opacity = this.#level;
    this.#video.volume = this.#volume;
    if (now >= this.#recheckAt) {
      this.#recheckAt = Infinity;
      if (this.publisher && this.#isFrozen()) this.view();
    }
    // El último fotograma se conserva hasta que termina de desvanecerse.
    if (this.#level === 0 && this.#volume === 0 && !this.publisher && this.#video.srcObject) this.#video.srcObject = null;
    if (visible !== this.#visible) {
      this.#visible = visible;
      this.onstatus(visible ? 'En vivo' : 'Sin señal');
    }
  }

  #isFrozen() { return this.#now() - this.#lastFrame > FROZEN_MS; }

  /** Nivel del sonido que llega, de 0 a 1. */
  async soundLevel() {
    const pc = this.#vdo?.connections.get(this.publisher)?.viewer?.pc;
    const stats = pc ? [...(await pc.getStats()).values()] : [];
    return stats.find((s) => s.type === 'inbound-rtp' && s.kind === 'audio')?.audioLevel ?? 0;
  }

  get hasSound() {
    return !this.#video.muted && (this.#video.srcObject?.getTracks() ?? []).some((t) => t.kind === 'audio');
  }

  async #receive({ uuid, data }) {
    if (uuid === this.publisher) {
      this.#fader.message(data);
      if (data?.v === 1 && data.type === 'buffer') this.#setBuffer(data.ms);
    }
    if (data?.type !== 'ping') return;
    const vdo = this.#vdo;
    const sound = this.hasSound;
    const level = await this.soundLevel().catch(() => 0);
    vdo.sendData({ type: 'pong', t: data.t, sound, level }, uuid);
  }

  /** Más espera aguanta mejor una red mala; menos espera acerca el directo. */
  #setBuffer(ms) {
    if (!Number.isFinite(ms)) return;
    const receivers = this.#vdo.connections.get(this.publisher)?.viewer?.pc?.getReceivers() ?? [];
    for (const receiver of receivers) receiver.jitterBufferTarget = Math.min(4000, Math.max(0, ms));
  }

  #show(track) {
    const video = this.#video;
    const media = video.srcObject ?? new this.#MediaStream();
    for (const old of media.getTracks()) if (old.kind === track.kind) media.removeTrack(old);
    media.addTrack(track);
    video.srcObject = media;
    this.#lastFrame = this.#now();
    video.play().catch((error) => {
      // AbortError es normal: la segunda pista interrumpe la primera reproducción.
      if (error.name !== 'NotAllowedError') return undefined;
      video.muted = true; // un navegador normal bloquea el sonido; OBS no
      return video.play();
    }).catch(() => {});
  }
}
