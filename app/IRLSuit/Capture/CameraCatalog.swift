import AVFoundation

struct CameraDescriptor: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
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

enum CameraCatalog {
    static let syntheticID = "sintetica"

    static let all: [CameraDescriptor] = {
        #if targetEnvironment(simulator)
        return [
            CameraDescriptor(id: syntheticID, name: "Trasera", isFront: false),
            CameraDescriptor(id: syntheticID + "-gran", name: "Trasera 0,5×", isFront: false),
            CameraDescriptor(id: syntheticID + "-frontal", name: "Frontal", isFront: true),
        ]
        #else
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera, .builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera,
        ]
        let found = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified).devices
        return found.map { CameraDescriptor(id: $0.uniqueID, name: name(of: $0), isFront: $0.position == .front) }
        #endif
    }()

    /// Trasera y frontal, para que el botón de intercambiar sirva desde el primer uso.
    static var defaultPair: (a: String?, b: String?) {
        (all.first { !$0.isFront }?.id, all.first(where: \.isFront)?.id)
    }

    private static func name(of device: AVCaptureDevice) -> String {
        if device.position == .front { return device.deviceType == .builtInUltraWideCamera ? "Frontal ancha" : "Frontal" }
        return switch device.deviceType {
        case .builtInTripleCamera: "Trasera automática"
        case .builtInWideAngleCamera: "Trasera 1×"
        case .builtInUltraWideCamera: "Trasera 0,5×"
        case .builtInTelephotoCamera: "Trasera teleobjetivo"
        default: device.localizedName
        }
    }
}
