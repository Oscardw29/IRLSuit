import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Ayudas sobre el visor. Solo las ve quien transmite; OBS nunca las recibe.
public struct Guides: Codable, Equatable, Sendable {
    public enum Grid: String, Codable, CaseIterable, Sendable { case none, thirds, golden, center }

    public var grid: Grid
    public var showsLevel: Bool
    /// Datos técnicos de la transmisión.
    public var showsInfo: Bool

    public init(grid: Grid = .none, showsLevel: Bool = false, showsInfo: Bool = false) {
        self.grid = grid
        self.showsLevel = showsLevel
        self.showsInfo = showsInfo
    }

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        grid = (try? c.decodeIfPresent(String.self, forKey: .grid)).flatMap { $0 }.flatMap(Grid.init) ?? grid
        showsLevel = try c.value(.showsLevel, or: showsLevel)
        showsInfo = try c.value(.showsInfo, or: showsInfo)
    }

    /// Zona que ocupa la imagen dentro del visor, sin las bandas negras.
    public static func imageFrame(aspect: Double, in size: CGSize) -> CGRect {
        let width = min(size.width, size.height * aspect)
        let height = width / aspect
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }
}

/// Inclinación del teléfono respecto al horizonte, de pie o acostado.
public struct Level: Equatable, Sendable {
    /// Grados; 0 es derecho.
    public let degrees: Double
    public var isLevel: Bool { abs(degrees) < 0.7 }

    /// - Parameters: gravedad en los ejes del teléfono. `nil` si está muy inclinado o mirando al suelo o al cielo.
    public init?(x: Double, y: Double, z: Double) {
        guard abs(z) < 0.85 else { return nil }
        let turn = atan2(x, -y) * 180 / .pi
        let tilt = turn - (turn / 90).rounded() * 90
        guard abs(tilt) <= 15 else { return nil }
        degrees = tilt
    }
}

/// Cuánto dura la batería transmitiendo, según lo que gastaste de verdad.
public enum BatteryForecast {
    /// Parte de la batería que se va por hora. `nil` si la muestra no sirve.
    public static func drain(from start: Double, to end: Double, seconds: Double) -> Double? {
        guard seconds >= 600, start - end >= 0.01 else { return nil }
        return (start - end) / (seconds / 3600)
    }

    public static func average(_ old: Double?, _ new: Double) -> Double { old.map { ($0 + new) / 2 } ?? new }

    public static func hours(level: Double, drain: Double?) -> Double? {
        guard let drain, drain > 0, level >= 0 else { return nil }
        return level / drain
    }

    public static func text(hours: Double) -> String {
        let minutes = Int((hours * 60).rounded())
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60 / 5 * 5
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }
}
