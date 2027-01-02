import AVFoundation
import IRLSuitCore

struct CameraDescriptor: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let detail: String
    let symbol: String
    let isFront: Bool
}

/// Lo que una cámara permite ajustar a mano; `nil` si no lo admite.
struct CameraLimits: Equatable, Sendable {
    var naturalZoom = 1.0
    var zoom: ClosedRange<Double> = 1...1
    var iso: ClosedRange<Double>?
    var exposure: ClosedRange<Double>?
    var hasFocus = false
    var hasWhiteBalance = false
}

/// Valores que la cámara usa ahora, para mostrarlos mientras manda un preset.
struct CameraReading: Equatable, Sendable {
    var iso: Double
    var exposure: Double
    var kelvin: Double

    var isValid: Bool { [iso, exposure, kelvin].allSatisfy { $0.isFinite && $0 > 0 } }
}

enum CameraCatalog {
    static let syntheticID = "sintetica"

    static let all: [CameraDescriptor] = {
        #if targetEnvironment(simulator)
        return [
            CameraDescriptor(id: syntheticID, name: "Trasera 1×", detail: "Principal", symbol: "camera.fill", isFront: false),
            CameraDescriptor(id: syntheticID + "-gran", name: "Trasera 0,5×", detail: "Gran angular", symbol: "arrow.up.left.and.arrow.down.right", isFront: false),
            CameraDescriptor(id: syntheticID + "-frontal", name: "Frontal", detail: "Te ves tú", symbol: "person.fill", isFront: true),
        ]
        #else
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera, .builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera,
        ]
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified).devices
        return found.map {
            let text = describe($0)
            return CameraDescriptor(id: $0.uniqueID, name: text.name, detail: text.detail, symbol: text.symbol, isFront: $0.position == .front)
        }
        #endif
    }()

    /// Trasera y frontal, para que el botón de intercambiar sirva desde el primer uso.
    static var defaultPair: (a: String?, b: String?) {
        (all.first { !$0.isFront }?.id, all.first(where: \.isFront)?.id)
    }

    private static func describe(_ device: AVCaptureDevice) -> (name: String, detail: String, symbol: String) {
        if device.position == .front {
            return device.deviceType == .builtInUltraWideCamera
                ? ("Frontal ancha", "Cabe más gente", "person.2.fill") : ("Frontal", "Te ves tú", "person.fill")
        }
        return switch device.deviceType {
        case .builtInTripleCamera: ("Trasera automática", "Cambia de lente con el zoom", "camera.aperture")
        case .builtInWideAngleCamera: ("Trasera 1×", "Principal", "camera.fill")
        case .builtInUltraWideCamera: ("Trasera 0,5×", "Gran angular", "arrow.up.left.and.arrow.down.right")
        case .builtInTelephotoCamera: ("Trasera teleobjetivo", "Para lo lejano", "plus.magnifyingglass")
        default: (device.localizedName, "", "camera.fill")
        }
    }
}

extension CameraReading {
    /// Valores de muestra donde no hay cámara real, como el simulador.
    static func example(_ preset: CameraPreset?, fps: Int) -> CameraReading? {
        preset?.look(fps: fps).map { CameraReading(iso: 200, exposure: $0.maxSeconds, kelvin: $0.kelvin) }
    }
}
