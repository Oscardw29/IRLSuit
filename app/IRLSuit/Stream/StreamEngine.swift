import Foundation
import IRLSuitCore
import Observation
import VDONinja
import WebRTC

/// Envía video y sonido a OBS por la red de VDO.Ninja y se recupera solo de los cortes.
@MainActor @Observable
final class StreamEngine {
    enum State: Equatable {
        case idle
        case connecting
        /// Publicando, pero OBS todavía no está recibiendo.
        case waitingForOBS
        case live(since: Date)
        case reconnecting(since: Date)
    }

    private(set) var state = State.idle
    private(set) var health: StreamHealth?
    private(set) var isMuted = false

    var isRunning: Bool { state != .idle }

    private let sink: FrameSink
    private let microphone: MicrophoneDevice
    /// Una sola para todas las conexiones: cerrar una vieja no debe cerrar el micrófono de la nueva.
    @ObservationIgnored private lazy var factory = {
        RTCInitializeSSL()
        return RTCPeerConnectionFactory(encoderFactory: RTCDefaultVideoEncoderFactory(),
                                        decoderFactory: RTCDefaultVideoDecoderFactory(), audioDevice: microphone)
    }()
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var repeater: Task<Void, Never>?
    @ObservationIgnored private var vdo: VDONinja?
    @ObservationIgnored private var audioTrack: RTCAudioTrack?
    @ObservationIgnored private var video = VideoSettings()
    @ObservationIgnored private var audio = AudioSettings()
    @ObservationIgnored private var isVideoOn = true
    /// Cuándo empezó a recibir OBS esta transmisión.
    @ObservationIgnored private(set) var liveSince: Date?
    @ObservationIgnored private var needsRestart = false
    /// Última respuesta de cada página de OBS conectada.
    @ObservationIgnored private var peers: [String: Date] = [:]

    init(sink: FrameSink, microphone: MicrophoneDevice) {
        self.sink = sink
        self.microphone = microphone
    }

    func start(link: SessionLink, video: VideoSettings, audio: AudioSettings) {
        guard run == nil else { return }
        self.video = video
        self.audio = audio
        liveSince = nil
        state = .connecting
        repeater = Task { [sink] in
            while !Task.isCancelled {
                sink.repeatLastIfStalled()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        run = Task { [weak self] in
            var delay = 1.0
            while !Task.isCancelled {
                guard let self else { return }
                do {
                    try await self.publish(link)
                    delay = 1
                    await self.watch()
                } catch {}
                await self.close()
                guard !Task.isCancelled else { return }
                self.state = self.liveSince.map { .reconnecting(since: $0) } ?? .connecting
                try? await Task.sleep(for: .seconds(delay))
                delay = min(delay * 2, 8)
            }
        }
    }

    func stop() async {
        guard let run else { return }
        send(.bye)
        // Da tiempo a que salga la despedida: OBS empieza el fade al instante.
        try? await Task.sleep(for: .milliseconds(200))
        run.cancel()
        repeater?.cancel()
        await run.value
        self.run = nil
        await close()
        health = nil
        liveSince = nil
        state = .idle
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
        audioTrack?.isEnabled = !muted
    }

    func setVideo(on: Bool) {
        isVideoOn = on
        sink.setSending(on)
        send(.video(on: on))
    }

    func update(_ video: VideoSettings) {
        self.video = video
        peers.keys.forEach(applyQuality)
    }

    func update(_ audio: AudioSettings) {
        let old = self.audio
        self.audio = audio
        send(.buffer(milliseconds: audio.latency.bufferMilliseconds))
        guard let vdo, audio.noiseSuppression != old.noiseSuppression else { return }
        vdo.replaceTrack(makeAudioTrack(vdo.factory))
    }

    // MARK: - Conexión

    private func makeAudioTrack(_ factory: RTCPeerConnectionFactory) -> RTCAudioTrack {
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: [
            "googEchoCancellation": "false", // la app no reproduce sonido: no hay eco que cancelar
            "googNoiseSuppression": audio.noiseSuppression ? "true" : "false",
            "googAutoGainControl": "false", // la ganancia la decide el usuario
            "googHighpassFilter": audio.noiseSuppression ? "true" : "false",
        ])
        let track = factory.audioTrack(with: factory.audioSource(with: constraints), trackId: "mic")
        track.isEnabled = !isMuted
        audioTrack = track
        return track
    }

    private func publish(_ link: SessionLink) async throws {
        var options = VDONinjaOptions(password: link.key, label: "IRLSuit")
        options.salt = "vdo.ninja"
        let vdo = VDONinja(options: options, factory: factory)
        self.vdo = vdo
        peers = [:]
        needsRestart = false
        // El SDK se rinde tras unos intentos, o si otro teléfono usa el mismo enlace: se empieza de cero.
        for type in [VDOEventType.reconnectFailed, .alert] {
            vdo.on(type) { [weak self, weak vdo] event in
                guard event.message != "connection approved" else { return }
                Task { @MainActor in if let vdo, self?.vdo === vdo { self?.needsRestart = true } }
            }
        }
        // Una conexión nueva de la misma página necesita otra vez la calidad y la espera.
        vdo.on(.dataChannelOpen) { [weak self] event in
            guard let peer = event.uuid else { return }
            Task { @MainActor in self?.peers[peer] = nil }
        }
        vdo.on(.dataReceived) { [weak self] event in
            guard let peer = event.uuid, let message = event.data as? [String: Any], message["type"] as? String == "pong" else { return }
            let sent = (message["t"] as? NSNumber)?.doubleValue ?? 0
            let level = (message["level"] as? NSNumber)?.doubleValue
            Task { @MainActor in self?.answered(peer, sentAt: sent, level: level) }
        }
        try await vdo.connect()
        let source = vdo.factory.videoSource()
        let videoTrack = vdo.factory.videoTrack(with: source, trackId: "cam")
        let audioTrack = makeAudioTrack(vdo.factory)
        sink.connect(source)
        _ = try await vdo.publish(tracks: [audioTrack, videoTrack], streamId: link.ids.stream, room: link.ids.room)
        try Task.checkCancellation()
    }

    private func close() async {
        sink.connect(nil)
        audioTrack = nil
        let old = vdo
        vdo = nil
        await old?.disconnect()
        await old?.dispose()
    }

    /// Vigila la conexión. Vuelve cuando hay que empezar de nuevo.
    private func watch() async {
        let startedAt = Date.now
        var offline = 0
        while !Task.isCancelled {
            send(.ping(t: (Date.now.timeIntervalSince1970 * 1000).rounded()))
            let newest = peers.values.max()
            let silence = Date.now.timeIntervalSince(newest ?? startedAt)
            if newest != nil, silence < 6 {
                let since = liveSince ?? .now
                liveSince = since
                state = .live(since: since)
            } else if let liveSince {
                state = .reconnecting(since: liveSince)
            } else {
                state = .waitingForOBS
            }
            // El SDK intenta recuperarse solo; si no lo logra, se empieza de cero.
            if needsRestart || (newest != nil && silence > 25) { return }
            offline = vdo?.connected == true ? 0 : offline + 1
            if offline > 40, silence > 6 { return }
            try? await Task.sleep(for: .milliseconds(newest == nil ? 500 : 1000))
        }
    }

    private func answered(_ peer: String, sentAt: Double, level: Double?) {
        let isNew = peers[peer] == nil
        peers[peer] = .now
        if isNew {
            applyQuality(to: peer)
            send(.buffer(milliseconds: audio.latency.bufferMilliseconds))
            if !isVideoOn { send(.video(on: false)) }
        }
        let roundTrip = Int(Date.now.timeIntervalSince1970 * 1000 - sentAt)
        vdo?.connection(peer)?.pc.statistics { [weak self] report in
            guard var health = StreamHealth(report: report) else { return }
            health.roundTrip = roundTrip
            health.levelInOBS = level
            Task { @MainActor in if self?.isRunning == true { self?.health = health } }
        }
    }

    private func applyQuality(to peer: String) {
        guard let pc = vdo?.connection(peer)?.pc else { return }
        let policy = SendingPolicy(video)
        for sender in pc.senders where sender.track?.kind == "video" {
            let parameters = sender.parameters
            parameters.encodings.forEach {
                $0.maxBitrateBps = NSNumber(value: policy.maxKbps * 1000)
                $0.maxFramerate = NSNumber(value: video.fps)
            }
            let preference: RTCDegradationPreference = video.priority == .smooth ? .maintainFramerate : .maintainResolution
            parameters.degradationPreference = NSNumber(value: preference.rawValue)
            sender.parameters = parameters
        }
        _ = pc.setBweMinBitrateBps(nil, currentBitrateBps: NSNumber(value: policy.startKbps * 1000),
                                   maxBitrateBps: NSNumber(value: (policy.maxKbps + 200) * 1000))
    }

    private func send(_ message: PeerMessage) {
        guard let data = try? JSONEncoder().encode(message),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        _ = vdo?.sendData(object)
    }
}

#if targetEnvironment(simulator)
extension StreamEngine {
    /// Estado de ejemplo para las capturas.
    func pretendLive() {
        var sample = StreamHealth()
        (sample.width, sample.height, sample.fps, sample.availableKbps, sample.roundTrip, sample.sentBytes) = (1080, 1920, 30, 7800, 48, 812_000_000)
        health = sample
        state = .live(since: .now.addingTimeInterval(-754))
    }
}
#endif
