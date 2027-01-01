/**
 * Pone H.264 primero y deja los demás códecs de reserva. El iPhone lo codifica
 * por hardware; VP8 lo hace con el procesador, se calienta y pierde fluidez.
 */
export function h264First(codecs) {
  const isH264 = (codec) => codec.mimeType.toLowerCase() === 'video/h264';
  return [...codecs.filter(isH264), ...codecs.filter((codec) => !isH264(codec))];
}

/**
 * Chromium anuncia H.264 de nivel 3.1, que solo cubre 1280×720 a 30 fps. Con 1080p,
 * el iPhone respeta ese tope, pierde fotogramas o abandona H.264. Decodifica sin
 * problema niveles mayores, así que se anuncia 5.2 (0x34). El perfil no cambia.
 */
export function raiseH264Level(sdp) {
  return sdp.replace(/(profile-level-id=[0-9a-f]{4})[0-9a-f]{2}/gi, (_, profile) => `${profile}34`);
}

/** Quien responde elige el orden, así que basta con hacerlo del lado de OBS. */
export function preferH264(RTCPeerConnectionImpl, capabilities) {
  return class extends RTCPeerConnectionImpl {
    async createAnswer(...args) {
      for (const transceiver of this.getTransceivers()) {
        if (transceiver.receiver.track?.kind === 'video') transceiver.setCodecPreferences(h264First(capabilities()));
      }
      const { type, sdp } = await super.createAnswer(...args);
      return { type, sdp: raiseH264Level(sdp) };
    }
  };
}
