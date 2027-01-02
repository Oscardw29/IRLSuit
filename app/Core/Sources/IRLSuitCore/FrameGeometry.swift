public struct PixelSize: Equatable, Sendable {
    public var width: Int
    public var height: Int
    public init(_ width: Int, _ height: Int) { self.width = width; self.height = height }
}

public struct PixelRect: Equatable, Sendable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int
    public init(x: Int, y: Int, width: Int, height: Int) { self.x = x; self.y = y; self.width = width; self.height = height }
}

public enum Aspect: Sendable { case landscape, portrait }

/// Qué parte del sensor se usa y de qué tamaño sale la imagen.
public struct FrameCrop: Equatable, Sendable {
    /// Recorte medido sobre la imagen ya girada a su posición derecha.
    public let source: PixelRect
    public let output: PixelSize
}

public enum FrameGeometry {
    /// Cuánto falta girar la imagen para que quede derecha: 0, 90, 180 o 270.
    /// - Parameters:
    ///   - horizon: giro que pide la cámara, medido desde el sensor.
    ///   - applied: giro que iOS ya aplicó a la imagen. No es cero en la frontal del iPhone 17.
    public static func rotation(horizon: Double, applied: Double) -> Int {
        let quarters = Int(((horizon - applied) / 90).rounded()) % 4
        return (quarters + 4) % 4 * 90
    }

    /// Recorta el mayor rectángulo 16:9 o 9:16 centrado que cabe en la imagen derecha.
    /// - Parameter rotation: grados que hay que girar el sensor para que la imagen quede derecha.
    public static func crop(sensor: PixelSize, rotation: Int, aspect: Aspect, shortSide: Int) -> FrameCrop {
        let upright = rotation % 180 == 0 ? sensor : PixelSize(sensor.height, sensor.width)
        let ratio = aspect == .landscape ? PixelSize(16, 9) : PixelSize(9, 16)
        // Multiplicar en vez de dividir evita errores de redondeo.
        let isWide = upright.width * ratio.height >= upright.height * ratio.width
        let width = even(isWide ? upright.height * ratio.width / ratio.height : upright.width)
        let height = even(isWide ? upright.height : upright.width * ratio.height / ratio.width)
        let source = PixelRect(x: (upright.width - width) / 2, y: (upright.height - height) / 2, width: width, height: height)
        let long = even(shortSide * 16 / 9)
        return FrameCrop(source: source, output: aspect == .landscape ? PixelSize(long, even(shortSide)) : PixelSize(even(shortSide), long))
    }

    /// Los codificadores de video piden medidas pares.
    private static func even(_ value: Int) -> Int { value - value % 2 }
}
