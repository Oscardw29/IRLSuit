import Foundation

/// Mide la fluidez real de un video a partir del momento en que llega cada fotograma.
struct FrameMeter {
    private static let window: TimeInterval = 5

    private(set) var size: (width: Int, height: Int)?
    private(set) var count = 0
    private var first: TimeInterval?
    private var recent: [TimeInterval] = []
    private var longestClosedGap: TimeInterval = 0

    mutating func add(time: TimeInterval, width: Int, height: Int) {
        if let last = recent.last { longestClosedGap = max(longestClosedGap, time - last) }
        first = first ?? time
        count += 1
        size = (width, height)
        recent.append(time)
        recent.removeAll { $0 < time - Self.window }
    }

    /// Fotogramas por segundo en los últimos 5 segundos.
    func fps(now: TimeInterval) -> Double {
        Double(recent.count { $0 > now - Self.window }) / Self.window
    }

    /// Promedio desde el primer fotograma hasta ahora: un video congelado lo baja.
    func averageFPS(now: TimeInterval) -> Double {
        guard let first, now > first else { return 0 }
        return Double(count - 1) / (now - first)
    }

    /// La pausa más larga entre fotogramas, contando la que siga abierta.
    func longestGap(now: TimeInterval) -> TimeInterval {
        guard let last = recent.last else { return 0 }
        return max(longestClosedGap, now - last)
    }
}
