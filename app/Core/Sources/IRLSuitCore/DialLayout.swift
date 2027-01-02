import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Geometría del selector circular: un arco que asoma por la derecha y opciones que lo siguen.
public struct DialLayout: Sendable {
    public let radius: Double
    public let center: CGPoint
    /// Distancia entre opciones. También es lo que hay que deslizar para pasar a la siguiente.
    public let spacing: Double
    private let gap = 28.0

    public init(size: CGSize) {
        radius = max(230, size.height * 0.36)
        center = CGPoint(x: size.width - 88 + radius, y: size.height / 2)
        spacing = min(104, max(60, size.height * 0.185))
    }

    /// Punto del arco donde va la marca.
    public var mark: CGPoint { CGPoint(x: center.x - radius, y: center.y) }

    /// Borde derecho de la opción que está a `offset` puestos de la elegida.
    public func point(offset: Double) -> CGPoint {
        let reach = radius + gap
        let angle = min(max(offset * spacing / reach, -.pi / 2), .pi / 2)
        return CGPoint(x: center.x - reach * cos(angle), y: center.y + reach * sin(angle))
    }

    public func opacity(offset: Double) -> Double { max(0, 1 - abs(offset) * 0.27) }

    public static func settle(_ position: Double, count: Int) -> Int { max(0, min(count - 1, Int(position.rounded()))) }
}
