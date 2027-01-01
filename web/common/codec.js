/**
 * Pone H.264 primero y deja los demás códecs de reserva. El iPhone lo codifica
 * por hardware; VP8 lo hace con el procesador, se calienta y pierde fluidez.
 */
export function h264First(codecs) {
  const isH264 = (codec) => codec.mimeType.toLowerCase() === 'video/h264';
  return [...codecs.filter(isH264), ...codecs.filter((codec) => !isH264(codec))];
}

/** Quien responde elige el orden, así que basta con hacerlo del lado de OBS. */
export function preferH264(RTCPeerConnectionImpl, capabilities) {
  return class extends RTCPeerConnectionImpl {
    createAnswer(...args) {
      for (const transceiver of this.getTransceivers()) {
        if (transceiver.receiver.track?.kind === 'video') transceiver.setCodecPreferences(h264First(capabilities()));
      }
      return super.createAnswer(...args);
    }
  };
}
