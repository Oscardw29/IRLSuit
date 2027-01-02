import Foundation

/// Zoom con inercia: arranca despacio, toma velocidad y frena sin rebotar.
public struct ZoomSpring: Sendable {
    public private(set) var value: Double
    /// Dobleces por segundo.
    private var speed = 0.0
    /// Más bajo es más lento.
    private static let stiffness = 5.2

    public init(_ value: Double) { self.value = value }

    /// Trabaja por dobleces (1×, 2×, 4×), que es como el ojo percibe el zoom.
    public mutating func step(to target: Double, seconds: Double) {
        let goal = log2(target), w = Self.stiffness
        var position = log2(value)
        // Resorte con amortiguación crítica, resuelto exacto para cualquier intervalo.
        let offset = position - goal
        let pull = (speed + w * offset) * seconds
        let fade = exp(-w * seconds)
        position = goal + (offset + pull) * fade
        speed = (speed - w * pull) * fade
        if abs(position - goal) < 0.0025, abs(speed) < 0.03 {
            value = target
            speed = 0
        } else {
            value = exp2(position)
        }
    }
}
