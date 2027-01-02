/// Cuántos datos por segundo puede usar el video.
public struct SendingPolicy: Equatable, Sendable {
    public let startKbps: Int
    public let maxKbps: Int

    init(startKbps: Int, maxKbps: Int) { self.startKbps = startKbps; self.maxKbps = maxKbps }

    public init(_ video: VideoSettings) {
        var (start, top) = switch video.resolution {
        case .p720: (2500, 4000)
        case .p1080: (4000, 8000)
        case .p2160: (10000, 20000)
        }
        if video.fps > 30 { (start, top) = (start * 3 / 2, top * 3 / 2) }
        let limit = video.maxKbps ?? top
        self.init(startKbps: min(start, limit), maxKbps: limit)
    }
}
