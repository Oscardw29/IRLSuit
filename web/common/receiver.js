/** Sin fotogramas nuevos durante este tiempo, el video se da por congelado. */
const FROZEN_MS = 2000;

/**
 * Muestra en un <video> lo que envía un teléfono por VDO.Ninja.
 * `vdo` es una instancia del SDK ya creada con la clave de la sesión.
 */
export class Receiver {
  onstatus = () => {};
  /** uuid del teléfono que está enviando, o null. */
  publisher = null;

  #vdo;
  #video;
  #stream;
  #MediaStream;
  #now;
  #lastFrame = 0;

  constructor({ vdo, video, stream, MediaStreamImpl = globalThis.MediaStream, now = () => performance.now() }) {
    this.#vdo = vdo;
    this.#video = video;
    this.#stream = stream;
    this.#MediaStream = MediaStreamImpl;
    this.#now = now;

    const drawn = () => {
      this.#lastFrame = this.#now();
      video.requestVideoFrameCallback(drawn);
    };
    video.requestVideoFrameCallback(drawn);

    video.addEventListener('playing', () => {
      video.classList.add('live');
      this.onstatus('En vivo');
    });
    vdo.addEventListener('track', ({ detail }) => {
      this.publisher = detail.uuid;
      this.#show(detail.track);
    });
    vdo.addEventListener('peerDisconnected', ({ detail }) => {
      // Solo por uuid: tras reabrir la app, la conexión vieja se despide tarde con el mismo streamID.
      if (this.publisher && detail?.uuid === this.publisher) this.#hide();
    });
    vdo.addEventListener('videoaddedtoroom', ({ detail }) => {
      // El SDK ya atiende el primer inicio. Pedirlo con el video en marcha crea un segundo envío.
      const frozen = this.publisher && this.#now() - this.#lastFrame > FROZEN_MS;
      if (detail?.streamID === stream && frozen) this.view();
    });
    vdo.addEventListener('dataReceived', async ({ detail }) => {
      if (detail.data?.type !== 'ping') return;
      const sound = this.hasSound;
      const level = await this.soundLevel().catch(() => 0);
      vdo.sendData({ type: 'pong', t: detail.data.t, sound, level }, detail.uuid);
    });
  }

  view() {
    this.#vdo.view(this.#stream, { audio: true, video: true, label: 'OBS' }).catch(() => {});
  }

  /** Nivel del sonido que llega, de 0 a 1. */
  async soundLevel() {
    const pc = this.#vdo.connections.get(this.publisher)?.viewer?.pc;
    const stats = pc ? [...(await pc.getStats()).values()] : [];
    return stats.find((s) => s.type === 'inbound-rtp' && s.kind === 'audio')?.audioLevel ?? 0;
  }

  get hasSound() {
    return !this.#video.muted && (this.#video.srcObject?.getTracks() ?? []).some((t) => t.kind === 'audio');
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

  #hide() {
    this.#video.classList.remove('live');
    this.#video.srcObject = null;
    this.publisher = null;
    this.onstatus('Sin señal');
  }
}
