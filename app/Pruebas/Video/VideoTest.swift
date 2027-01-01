import AVFoundation
import Observation
import UIKit
import VDONinja
import WebRTC

/// Prueba 2: manda la cámara trasera a la página de OBS por la red de VDO.Ninja.
@MainActor @Observable
final class VideoTest {
    enum State: Equatable { case idle, connecting, live, denied, failed(String) }

    private(set) var state = State.idle
    private(set) var pingMilliseconds: Int?
    /// Lo que dice la página de OBS sobre el sonido; `nil` hasta el primer ping.
    private(set) var isHeardInOBS: Bool?
    private(set) var captureFormat = ""
    /// Entrada de audio en uso y nivel que capta, para saber de qué lado se pierde el sonido.
    private(set) var audioInput = ""
    private(set) var audioError: String?
    private(set) var microphoneLevel: Double?
    private(set) var levelInOBS: Double?
    private(set) var sending: SendingSample?
    /// El momento con menos fotogramas por segundo desde que se inició.
    private(set) var worst: SendingSample?
    private(set) var captureSession: AVCaptureSession?

    @ObservationIgnored private var vdo: VDONinja?
    @ObservationIgnored private var startedAt: Date?
    @ObservationIgnored private var capturer: RTCCameraVideoCapturer?

    func start(link: SessionLink) async {
        guard state != .connecting, state != .live else { return }
        guard await AVCaptureDevice.requestAccess(for: .video), await AVCaptureDevice.requestAccess(for: .audio) else {
            state = .denied
            return
        }
        state = .connecting
        pingMilliseconds = nil
        isHeardInOBS = nil
        microphoneLevel = nil
        levelInOBS = nil
        sending = nil
        worst = nil

        var options = VDONinjaOptions(password: link.key, label: "IRLSuit")
        options.salt = "vdo.ninja"
        let vdo = VDONinja(options: options)
        self.vdo = vdo
        vdo.on(.dataReceived) { [weak self] event in
            guard let message = event.data as? [String: Any], message["type"] as? String == "pong",
                  let sent = (message["t"] as? NSNumber)?.doubleValue else { return }
            let elapsed = Int(Date().timeIntervalSince1970 * 1000 - sent)
            let sound = message["sound"] as? Bool
            let level = (message["level"] as? NSNumber)?.doubleValue
            let peer = event.uuid
            Task { @MainActor in
                self?.pingMilliseconds = elapsed
                self?.isHeardInOBS = sound
                self?.levelInOBS = level
                self?.measure(peer: peer)
            }
        }

        audioError = await AudioDiagnostics.activate()
        guard self.vdo === vdo else { return }
        do {
            let source = vdo.factory.videoSource()
            let capturer = RTCCameraVideoCapturer(delegate: source)
            self.capturer = capturer
            captureSession = capturer.captureSession
            try await startCamera(capturer)

            let video = vdo.factory.videoTrack(with: source, trackId: "cam")
            let audio = vdo.factory.audioTrack(with: vdo.factory.audioSource(with: nil), trackId: "mic")
            try await vdo.connect()
            _ = try await vdo.publish(tracks: [audio, video], streamId: link.stream, room: link.room)
            guard self.vdo === vdo else { return } // se pulsó Detener mientras conectaba
            state = .live
            startedAt = .now
            audioInput = AudioDiagnostics.input
            watch(vdo)
            UIApplication.shared.isIdleTimerDisabled = true
        } catch {
            guard self.vdo === vdo else { return }
            await stop()
            state = .failed(error.localizedDescription)
        }
    }

    func stop() async {
        await capturer?.stopCapture()
        capturer = nil
        captureSession = nil
        await vdo?.disconnect()
        await vdo?.dispose()
        vdo = nil
        AudioDiagnostics.deactivate()
        UIApplication.shared.isIdleTimerDisabled = false
        state = .idle
    }

    func ping() {
        vdo?.sendData(["type": "ping", "t": (Date().timeIntervalSince1970 * 1000).rounded()])
    }

    /// Mide cada 2 segundos mientras se transmite; la respuesta de OBS dispara la medición.
    private func watch(_ vdo: VDONinja) {
        Task { [weak self] in
            while let self, self.vdo === vdo {
                self.ping()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func record(_ sample: SendingSample?) {
        guard state == .live, let sample else { return }
        sending = sample
        // Los primeros segundos siempre son lentos: no cuentan como peor momento.
        guard let startedAt, Date.now.timeIntervalSince(startedAt) > 10 else { return }
        if sample.fps < (worst?.fps ?? .infinity) { worst = sample }
    }

    private func measure(peer: String?) {
        audioInput = AudioDiagnostics.input
        guard let peer, let pc = vdo?.connection(peer)?.pc else { return }
        pc.statistics { [weak self] report in
            let level = AudioDiagnostics.microphoneLevel(in: report)
            let sample = SendingSample(report: report)
            Task { @MainActor in
                self?.microphoneLevel = level
                self?.record(sample)
            }
        }
    }

    private struct NoCamera: LocalizedError {
        var errorDescription: String? { "Este dispositivo no tiene cámara trasera." }
    }

    /// Cámara trasera principal, en el formato más cercano a 1920×1080 a 30 fps.
    private func startCamera(_ capturer: RTCCameraVideoCapturer) async throws {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else { throw NoCamera() }
        let candidates = RTCCameraVideoCapturer.supportedFormats(for: camera).filter { format in
            format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 }
        }
        func distance(_ format: AVCaptureDevice.Format) -> Int {
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return abs(Int(size.width) - 1920) + abs(Int(size.height) - 1080)
        }
        guard let format = candidates.min(by: { distance($0) < distance($1) }) else { throw NoCamera() }
        try await capturer.startCapture(with: camera, format: format, fps: 30)
        let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        captureFormat = "\(size.width)×\(size.height) a 30 fps"
    }
}
