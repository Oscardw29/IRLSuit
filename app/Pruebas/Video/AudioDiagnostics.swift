import AVFoundation
import WebRTC

/// Prepara el audio de iOS para transmitir y cuenta en qué estado quedó.
@MainActor
enum AudioDiagnostics {
    /// Deja el micrófono abierto antes de publicar. Devuelve `nil` si quedó listo, o el
    /// motivo de cada intento fallido. Nunca impide transmitir el video.
    static func activate() async -> String? {
        // Compartir el audio evita el rechazo cuando otra app lo tiene tomado.
        let attempts: [(name: String, mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions)] = [
            ("normal", .videoChat, [.defaultToSpeaker]),
            ("compartido", .videoChat, [.defaultToSpeaker, .mixWithOthers]),
            ("básico", .default, [.defaultToSpeaker, .mixWithOthers]),
        ]
        var failures: [String] = []
        for attempt in attempts {
            do {
                try activate(mode: attempt.mode, options: attempt.options)
                return nil
            } catch {
                failures.append("\(attempt.name): \(code(of: error))")
                try? await Task.sleep(for: .milliseconds(400))
            }
        }
        let others = AVAudioSession.sharedInstance().isOtherAudioPlaying ? " Otra app está usando el audio." : ""
        return failures.joined(separator: ", ") + "." + others
    }

    private static func activate(mode: AVAudioSession.Mode, options: AVAudioSession.CategoryOptions) throws {
        let configuration = RTCAudioSessionConfiguration.webRTC()
        configuration.category = AVAudioSession.Category.playAndRecord.rawValue
        configuration.mode = mode.rawValue
        configuration.categoryOptions = options
        RTCAudioSessionConfiguration.setWebRTC(configuration)

        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        defer { session.unlockForConfiguration() }
        try session.setConfiguration(configuration, active: true)
        session.isAudioEnabled = true // sin esto, WebRTC no abre el micrófono en modo manual
    }

    /// iOS da sus errores de audio como cuatro letras, por ejemplo "!int".
    private static func code(of error: Error) -> String {
        let code = (error as NSError).code
        let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: code >> $0) }
        guard bytes.allSatisfy({ (32..<127).contains($0) }) else { return String(code) }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func deactivate() {
        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        defer { session.unlockForConfiguration() }
        try? session.setActive(false)
    }

    /// Entrada en uso, por ejemplo "Micrófono del iPhone".
    static var input: String {
        AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName ?? "ninguna"
    }

    /// Nivel que WebRTC recibe del micrófono, de 0 a 1; `nil` si no hay micrófono en el envío.
    nonisolated static func microphoneLevel(in report: RTCStatisticsReport) -> Double? {
        report.statistics.values.first {
            $0.type == "media-source" && $0.values["kind"] as? String == "audio"
        }.flatMap { ($0.values["audioLevel"] as? NSNumber)?.doubleValue }
    }
}
