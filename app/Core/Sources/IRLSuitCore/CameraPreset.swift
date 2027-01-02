import Foundation

/// Ajustes de cámara para una situación. La exposición automática de iOS sigue trabajando dentro de estos límites.
public enum CameraPreset: String, Codable, CaseIterable, Sendable {
    case auto, beach, sunset, night, indoor, concert, sport

    /// `nil` en automático.
    public func look(fps: Int) -> CameraLook? {
        let frame = 1 / Double(fps)
        func look(_ seconds: Double, _ bias: Double, _ kelvin: Double) -> CameraLook {
            CameraLook(maxSeconds: min(seconds, frame), bias: bias, kelvin: kelvin)
        }
        return switch self {
        case .auto: nil
        case .beach: look(1.0 / 1000, -0.4, 5600) // arena y agua reflejan mucho: se baja un poco
        case .sunset: look(1.0 / 125, -0.5, 6800) // conserva el color del cielo
        case .night: look(frame, 0.7, 4000)
        case .indoor: look(1.0 / 60, 0.2, 4000) // 1/60 evita el parpadeo de las luces
        case .concert: look(1.0 / 120, -0.8, 4600) // los focos no se queman
        case .sport: look(1.0 / 1000, 0, 5200)
        }
    }
}

/// Lo que un preset le pide a la cámara.
public struct CameraLook: Equatable, Sendable {
    /// Tiempo máximo por fotograma: corto congela el movimiento, largo deja entrar más luz.
    public var maxSeconds: Double
    /// Compensación de exposición, en pasos.
    public var bias: Double
    /// Temperatura de color, en kelvin.
    public var kelvin: Double

    public static let transition = 1.4

    public init(maxSeconds: Double, bias: Double, kelvin: Double) {
        self.maxSeconds = maxSeconds
        self.bias = bias
        self.kelvin = kelvin
    }

    /// Aspecto a mitad de camino, `time` segundos después de empezar. Arranca y frena suave.
    public static func blend(from start: CameraLook, to goal: CameraLook, at time: Double) -> CameraLook {
        let t = min(max(time / transition, 0), 1)
        guard t > 0 else { return start }
        guard t < 1 else { return goal }
        let amount = t * t * (3 - 2 * t)
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * amount }
        // El ojo nota proporciones, no diferencias: el tiempo cambia por pasos de luz.
        return CameraLook(maxSeconds: exp2(mix(log2(start.maxSeconds), log2(goal.maxSeconds))),
                          bias: mix(start.bias, goal.bias), kelvin: mix(start.kelvin, goal.kelvin))
    }
}
