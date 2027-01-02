import CoreImage
import CoreVideo
import IRLSuitCore
import Metal

/// Gira y recorta cada fotograma a la forma exacta que se envía. Se usa desde una sola cola.
final class FrameRenderer {
    private let context = MTLCreateSystemDefaultDevice().map { CIContext(mtlDevice: $0, options: [.cacheIntermediates: false]) } ?? CIContext()
    private var pool: CVPixelBufferPool?
    private var poolSize = PixelSize(0, 0)

    func render(_ input: CVPixelBuffer, rotation: Int, aspect: Aspect, shortSide: Int) -> CVPixelBuffer? {
        let sensor = PixelSize(CVPixelBufferGetWidth(input), CVPixelBufferGetHeight(input))
        let crop = FrameGeometry.crop(sensor: sensor, rotation: rotation, aspect: aspect, shortSide: shortSide)
        if rotation == 0, crop.output == sensor { return input }

        let orientation: CGImagePropertyOrientation = switch rotation {
        case 90: .right
        case 180: .down
        case 270: .left
        default: .up
        }
        let upright = CIImage(cvPixelBuffer: input).oriented(orientation)
        let source = crop.source
        // Core Image mide desde abajo.
        let rect = CGRect(x: source.x, y: Int(upright.extent.height) - source.y - source.height, width: source.width, height: source.height)
        let scale = CGFloat(crop.output.width) / CGFloat(source.width)
        let image = upright.cropped(to: rect)
            .transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: CGFloat(crop.output.height) / CGFloat(source.height)))
        guard let output = makeBuffer(crop.output) else { return nil }
        CVBufferPropagateAttachments(input, output) // conserva el espacio de color
        context.render(image, to: output)
        return output
    }

    private func makeBuffer(_ size: PixelSize) -> CVPixelBuffer? {
        if pool == nil || size != poolSize {
            let attributes: [CFString: Any] = [
                kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                kCVPixelBufferWidthKey: size.width, kCVPixelBufferHeightKey: size.height,
                kCVPixelBufferMetalCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [String: Any](),
            ]
            pool = nil
            CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
            poolSize = size
        }
        guard let pool else { return nil }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        return buffer
    }
}
