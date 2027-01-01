import Foundation
import WebRTC

/// Cómo está saliendo el video del iPhone en un instante, y qué lo frena.
struct SendingSample: Equatable {
    let date: Date
    let fps: Double
    let size: String
    let codec: String
    let encoder: String
    /// Lo que WebRTC calcula que aguanta la red, en kbps.
    let availableKbps: Int?
    let limitation: String
    let temperature: String

    init?(report: RTCStatisticsReport) {
        let all = report.statistics.values
        guard let out = all.first(where: { $0.type == "outbound-rtp" && $0.values["kind"] as? String == "video" }) else { return nil }
        func number(_ stat: RTCStatistics, _ key: String) -> Double? { (stat.values[key] as? NSNumber)?.doubleValue }
        date = .now
        fps = number(out, "framesPerSecond") ?? 0
        size = "\(Int(number(out, "frameWidth") ?? 0))×\(Int(number(out, "frameHeight") ?? 0))"
        codec = (out.values["codecId"] as? String)
            .flatMap { report.statistics[$0]?.values["mimeType"] as? String }?
            .replacingOccurrences(of: "video/", with: "") ?? "?"
        encoder = out.values["encoderImplementation"] as? String ?? "?"
        availableKbps = all.first { $0.type == "candidate-pair" && number($0, "availableOutgoingBitrate") != nil }
            .flatMap { number($0, "availableOutgoingBitrate") }.map { Int($0 / 1000) }
        limitation = out.values["qualityLimitationReason"] as? String ?? "none"
        temperature = switch ProcessInfo.processInfo.thermalState {
        case .nominal: "normal"
        case .fair: "tibio"
        case .serious: "caliente"
        case .critical: "muy caliente"
        @unknown default: "desconocida"
        }
    }

    var summary: String {
        "\(Int(fps)) fps · \(size) · \(codec) (\(encoder))" + (availableKbps.map { " · red \($0) kbps" } ?? "")
    }

    var reasonText: String {
        switch limitation {
        case "bandwidth": "la red"
        case "cpu": "el procesador"
        case "none": "ninguno"
        default: limitation
        }
    }
}
