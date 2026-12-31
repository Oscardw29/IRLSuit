import AVFoundation
import Observation

/// Captura con el micrófono del iPhone mientras las gafas dan la imagen.
/// Nunca abre el de las gafas: por Bluetooth, eso corta su cámara.
@MainActor @Observable
final class PhoneMicrophone {
    enum State: Equatable { case off, on(input: String), denied, failed(String) }

    private(set) var state = State.off
    /// Volumen reciente, de 0 a 1.
    private(set) var level: Float = 0

    @ObservationIgnored private var engine: AVAudioEngine?

    func start() async {
        guard engine == nil else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .denied
            return
        }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playAndRecord, mode: .videoRecording, options: [.mixWithOthers])
            try audio.setActive(true)
            try audio.setPreferredInput(audio.availableInputs?.first { $0.portType == .builtInMic })

            let engine = AVAudioEngine()
            let format = engine.inputNode.inputFormat(forBus: 0)
            // Con un formato vacío, installTap cierra la app.
            guard format.sampleRate > 0, format.channelCount > 0 else {
                state = .failed("iOS no entrega sonido del micrófono.")
                return
            }
            engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                let level = Self.level(of: buffer)
                Task { @MainActor in self?.level = level }
            }
            try engine.start()
            self.engine = engine
            state = .on(input: audio.currentRoute.inputs.first?.portName ?? "desconocido")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func stop() {
        guard let engine else {
            state = .off
            return
        }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
        level = 0
        state = .off
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private nonisolated static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var peak: Float = 0
        for i in 0..<Int(buffer.frameLength) { peak = max(peak, abs(samples[i])) }
        return min(peak, 1)
    }
}
