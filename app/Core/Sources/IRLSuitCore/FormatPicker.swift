public struct CameraFormat: Equatable, Sendable {
    /// Posición en la lista de formatos de la cámara.
    public let index: Int
    public let width: Int
    public let height: Int
    public let maxFPS: Int
    public init(index: Int, width: Int, height: Int, maxFPS: Int) {
        self.index = index; self.width = width; self.height = height; self.maxFPS = maxFPS
    }
}

public struct FormatChoice: Equatable, Sendable {
    public let format: CameraFormat
    public let fps: Int
    /// `false` si la cámara no da exactamente lo pedido y hay que avisar.
    public let isExact: Bool
}

public enum FormatPicker {
    /// Conserva la resolución y baja los fps; si no existe, toma la resolución más cercana.
    public static func best(from formats: [CameraFormat], resolution: Resolution, fps: Int) -> FormatChoice? {
        let target = resolution.shortSide
        func rank(_ f: CameraFormat) -> (Int, Int, Int) {
            (abs(f.height - target), max(0, fps - f.maxFPS), abs(f.width * 9 - f.height * 16))
        }
        guard let format = formats.min(by: { rank($0) < rank($1) }) else { return nil }
        let actual = min(fps, format.maxFPS)
        return FormatChoice(format: format, fps: actual, isExact: format.height == target && actual == fps)
    }
}
