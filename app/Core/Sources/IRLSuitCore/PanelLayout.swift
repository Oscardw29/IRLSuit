import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Reparte la pantalla entre el panel y la cámara: a los lados en horizontal, abajo y arriba en vertical.
public struct SplitLayout: Sendable {
    public let panel: CGRect
    public let viewer: CGRect
    private static let limits = 0.3...0.68

    public init(size: CGSize, ratio: Double) {
        let ratio = min(max(ratio, Self.limits.lowerBound), Self.limits.upperBound)
        if size.width > size.height {
            let width = size.width * ratio
            panel = CGRect(x: 0, y: 0, width: width, height: size.height)
            viewer = CGRect(x: width, y: 0, width: size.width - width, height: size.height)
        } else {
            let height = size.height * ratio
            viewer = CGRect(x: 0, y: 0, width: size.width, height: size.height - height)
            panel = CGRect(x: 0, y: size.height - height, width: size.width, height: height)
        }
    }

    /// Parte del panel cuando el divisor se arrastra hasta `point`.
    public static func ratio(at point: CGPoint, in size: CGSize) -> Double {
        let ratio = size.width > size.height ? point.x / size.width : 1 - point.y / size.height
        return min(max(ratio, limits.lowerBound), limits.upperBound)
    }
}

/// Dónde descansa el círculo del chat: pegado a un borde y a cierta altura.
public struct FloatingSpot: Codable, Equatable, Sendable {
    public var isRight: Bool
    /// De 0 (arriba) a 1 (abajo) dentro de la zona permitida.
    public var height: Double

    public static let diameter = 58.0
    private static let margin = 14.0

    public init(isRight: Bool = true, height: Double = 0.3) {
        self.isRight = isRight
        self.height = height
    }

    /// Borde más cercano a donde se soltó.
    public static func settle(_ point: CGPoint, in area: CGRect) -> FloatingSpot {
        let room = max(area.height - diameter, 1)
        return FloatingSpot(isRight: point.x > area.midX, height: min(max((point.y - area.minY - diameter / 2) / room, 0), 1))
    }

    /// - Parameter bubble: globo abierto; el círculo se aparta para no taparlo.
    public func center(in area: CGRect, avoiding bubble: CGRect? = nil) -> CGPoint {
        let radius = Self.diameter / 2
        func x(_ isRight: Bool) -> Double { isRight ? area.maxX - Self.margin - radius : area.minX + Self.margin + radius }
        var center = CGPoint(x: x(isRight), y: area.minY + radius + max(area.height - Self.diameter, 0) * height)
        guard let bubble else { return center }
        let circle = CGRect(x: center.x - radius, y: center.y - radius, width: Self.diameter, height: Self.diameter)
        guard circle.intersects(bubble.insetBy(dx: -8, dy: -8)) else { return center }
        if area.width > area.height { center.x = x(!isRight) } else { center.y = bubble.minY - 8 - radius }
        return center
    }
}

/// Las pestañas que salen del círculo, en abanico hacia el centro de la pantalla.
public struct FanLayout: Sendable {
    public static let itemSize = 54.0
    public let points: [CGPoint]

    public init(center: CGPoint, size: CGSize, count: Int) {
        guard count > 0 else { points = []; return }
        let radius = max(104, Double(count - 1) * 20.8)
        let edge = Self.itemSize / 2 + 4
        // Ángulos que no se salen por arriba ni por abajo.
        let lowest = max(asin(min(max((edge - center.y) / radius, -1), 1)), -80 * .pi / 180)
        let highest = min(asin(min(max((size.height - edge - center.y) / radius, -1), 1)), 80 * .pi / 180)
        let span = min(52 * .pi / 180 * Double(count - 1), highest - lowest)
        let middle = min(max(0, lowest + span / 2), highest - span / 2)
        let side: Double = center.x > size.width / 2 ? -1 : 1
        points = (0..<count).map { index in
            let angle = middle + (count == 1 ? 0 : span * (Double(index) / Double(count - 1) - 0.5))
            return CGPoint(x: center.x + side * radius * cos(angle), y: center.y + radius * sin(angle))
        }
    }

    /// Pestaña bajo el dedo.
    public func index(at point: CGPoint) -> Int? {
        points.firstIndex { hypot($0.x - point.x, $0.y - point.y) < 40 }
    }
}

public enum TabStrip {
    /// Pestaña más cercana al dedo en una fila centrada en `center`.
    public static func index(x: Double, center: Double, itemWidth: Double, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let first = center - itemWidth * Double(count) / 2
        return min(max(Int(((x - first) / itemWidth).rounded(.down)), 0), count - 1)
    }
}
