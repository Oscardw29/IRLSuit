import Foundation
import WebRTC

/// Cómo está saliendo el video en un instante y qué lo frena.
struct StreamHealth: Equatable {
    enum Limit: Equatable { case none, network, processor }
    enum Quality { case good, fair, poor }

    var fps = 0.0
    var width = 0
    var height = 0
    var codec = "?"
    var availableKbps: Int?
    var sentBytes: Int64 = 0
    /// Lo que se envía de verdad, medido entre dos lecturas.
    var sentKbps: Int?
    var targetKbps: Int?
    /// Paquetes que OBS no recibió, en porcentaje.
    var lossPercent: Double?
    var limit = Limit.none
    var microphoneLevel: Double?
    /// Ida y vuelta hasta OBS, en milisegundos.
    var roundTrip = 0
    var levelInOBS: Double?

    init() {}

    init?(report: RTCStatisticsReport) {
        let all = report.statistics.values
        func number(_ stat: RTCStatistics, _ key: String) -> Double? { (stat.values[key] as? NSNumber)?.doubleValue }
        guard let out = all.first(where: { $0.type == "outbound-rtp" && $0.values["kind"] as? String == "video" }) else { return nil }
        fps = number(out, "framesPerSecond") ?? 0
        width = Int(number(out, "frameWidth") ?? 0)
        height = Int(number(out, "frameHeight") ?? 0)
        sentBytes = Int64(number(out, "bytesSent") ?? 0)
        codec = (out.values["codecId"] as? String)
            .flatMap { report.statistics[$0]?.values["mimeType"] as? String }?
            .replacingOccurrences(of: "video/", with: "") ?? "?"
        targetKbps = number(out, "targetBitrate").map { Int($0 / 1000) }
        lossPercent = all.first { $0.type == "remote-inbound-rtp" && $0.values["kind"] as? String == "video" }
            .flatMap { number($0, "fractionLost") }.map { $0 * 100 }
        availableKbps = all.lazy.filter { $0.type == "candidate-pair" }
            .compactMap { number($0, "availableOutgoingBitrate") }.first.map { Int($0 / 1000) }
        limit = switch out.values["qualityLimitationReason"] as? String {
        case "bandwidth": .network
        case "cpu": .processor
        default: .none
        }
        microphoneLevel = all.first { $0.type == "media-source" && $0.values["kind"] as? String == "audio" }
            .flatMap { number($0, "audioLevel") }
    }

    func quality(targetFPS: Int) -> Quality {
        if fps < Double(targetFPS) * 0.5 { return .poor }
        if fps < Double(targetFPS) * 0.85 || limit != .none { return .fair }
        return .good
    }
}
