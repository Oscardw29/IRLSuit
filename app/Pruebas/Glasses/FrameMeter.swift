import Foundation

/// Mide la fluidez real de un video a partir del momento en que llega cada fotograma.
struct FrameMeter {
    private static let window: TimeInterval = 5

    private(set) var longestGap: TimeInterval = 0
    private(set) var size: (width: Int, height: Int)?
    private(set) var count = 0
    private var first: TimeInterval?
    private var recent: [TimeInterval] = []

    mutating func add(time: TimeInterval, width: Int, height: Int) {
        if let last = recent.last { longestGap = max(longestGap, time - last) }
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

    /// Promedio desde el primer fotograma.
    var averageFPS: Double {
        guard let first, let last = recent.last, last > first else { return 0 }
        return Double(count - 1) / (last - first)
    }
}
