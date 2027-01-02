#if targetEnvironment(simulator)
import CoreImage
import CoreMedia
import UIKit

/// Cámara de mentira para el simulador: un paisaje con un punto que se mueve.
final class SyntheticCamera {
    private let timer: DispatchSourceTimer
    private let context = CIContext()

    init(queue: DispatchQueue, deliver: @escaping (CVPixelBuffer, Int, CMTime) -> Void) {
        timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(66))
        timer.setEventHandler { [context] in
            let isPortrait = DispatchQueue.main.sync {
                let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                return window?.effectiveGeometry.interfaceOrientation.isPortrait ?? true
            }
            let size = isPortrait ? CGSize(width: 1080, height: 1920) : CGSize(width: 1920, height: 1080)
            var buffer: CVPixelBuffer?
            let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [String: Any]()] as CFDictionary
            CVPixelBufferCreate(nil, 1920, 1080, kCVPixelFormatType_32BGRA, attributes, &buffer)
            guard let buffer else { return }
            let sky = CIFilter(name: "CILinearGradient", parameters: [
                "inputPoint0": CIVector(x: 0, y: size.height), "inputPoint1": CIVector(x: 0, y: size.height * 0.3),
                "inputColor0": CIColor(red: 0.20, green: 0.45, blue: 0.80), "inputColor1": CIColor(red: 0.98, green: 0.72, blue: 0.50),
            ])!.outputImage!
            let ground = CIImage(color: CIColor(red: 0.16, green: 0.24, blue: 0.22)).cropped(to: CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.3))
            let time = CACurrentMediaTime()
            let center = CIVector(x: size.width * (0.5 + 0.3 * cos(time / 2)), y: size.height * 0.55)
            let sun = CIFilter(name: "CIRadialGradient", parameters: [
                "inputCenter": center, "inputRadius0": 70, "inputRadius1": 76,
                "inputColor0": CIColor(red: 1, green: 0.95, blue: 0.8), "inputColor1": CIColor(red: 1, green: 0.95, blue: 0.8, alpha: 0),
            ])!.outputImage!
            let scene = ground.composited(over: sun).composited(over: sky).cropped(to: CGRect(origin: .zero, size: size))
            // Como el sensor real: siempre apaisado, y en vertical la imagen llega girada.
            context.render(isPortrait ? scene.oriented(.left) : scene, to: buffer,
                           bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080), colorSpace: CGColorSpaceCreateDeviceRGB())
            deliver(buffer, isPortrait ? 90 : 0, CMTime(seconds: time, preferredTimescale: 1_000_000))
        }
        timer.resume()
    }

    deinit { timer.cancel() }
}
#endif
