import AVFoundation
import WebRTC

/// Prepara el audio de iOS para transmitir y cuenta en qué estado quedó.
@MainActor
enum AudioDiagnostics {
    /// Deja el micrófono abierto antes de publicar, sin depender de los valores por defecto del SDK.
    static func activate() throws {
        let configuration = RTCAudioSessionConfiguration.webRTC()
        configuration.category = AVAudioSession.Category.playAndRecord.rawValue
        configuration.mode = AVAudioSession.Mode.videoChat.rawValue
        configuration.categoryOptions = [.defaultToSpeaker]
        RTCAudioSessionConfiguration.setWebRTC(configuration)

        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        defer { session.unlockForConfiguration() }
        try session.setConfiguration(configuration, active: true)
        session.isAudioEnabled = true // sin esto, WebRTC no abre el micrófono en modo manual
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
