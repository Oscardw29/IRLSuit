import Foundation

/// Distingue tocar, arrastrar y mantener presionado con un solo gesto.
public struct Press: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable { case none, tap, drag, hold }
    private enum Phase: Equatable { case idle, down, dragging, holding }

    /// Segundos que hay que mantener el dedo.
    public static let holdDelay = 0.33
    private static let slop = 9.0
    private var phase = Phase.idle

    public init() {}

    public var isDown: Bool { phase != .idle }
    public var isHolding: Bool { phase == .holding }
    public var isDragging: Bool { phase == .dragging }

    public mutating func begin() { phase = .down }

    /// `true` en el momento en que empieza a arrastrarse.
    public mutating func move(distance: Double) -> Bool {
        guard phase == .down, distance > Self.slop else { return false }
        phase = .dragging
        return true
    }

    /// `true` si el dedo seguía quieto.
    public mutating func holdElapsed() -> Bool {
        guard phase == .down else { return false }
        phase = .holding
        return true
    }

    public mutating func end() -> Outcome {
        defer { phase = .idle }
        return switch phase {
        case .idle: .none
        case .down: .tap
        case .dragging: .drag
        case .holding: .hold
        }
    }
}

public enum ZoomDrag {
    /// Cada 95 puntos a la derecha se duplica el aumento.
    public static func value(from start: Double, translation: Double, range: ClosedRange<Double>) -> Double {
        min(max(start * pow(2, translation / 95), range.lowerBound), range.upperBound)
    }
}
