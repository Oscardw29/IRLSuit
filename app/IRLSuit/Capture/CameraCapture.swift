import AVFoundation
import IRLSuitCore
import UIKit

/// Captura de la cámara elegida. Entrega fotogramas ya derechos y con la forma de salida,
/// los mismos para el visor y para OBS. Todo el estado vive en `queue`.
final class CameraCapture: NSObject, @unchecked Sendable {
    struct Result: Sendable {
        var limits = CameraLimits()
        /// Aviso para el usuario si la cámara no da lo que pidió.
        var notice: String?
    }

    enum Failure: LocalizedError {
        case unavailable, denied
        var errorDescription: String? {
            switch self {
            case .unavailable: "Esta cámara no está disponible. Elige otra."
            case .denied: "Sin permiso de cámara. Actívalo en Ajustes del iPhone"
            }
        }
    }

    /// Se llama en la cola de la cámara con cada fotograma listo.
    var onFrame: (@Sendable (CVPixelBuffer, CMTime) -> Void)?

    /// Avisa de que iOS quitó la cámara (`true`) o la devolvió (`false`).
    var onInterruption: (@Sendable (Bool) -> Void)?

    private let queue = DispatchQueue(label: "com.irlsuit.camera", qos: .userInteractive)
    private let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let renderer = FrameRenderer()
    private var device: AVCaptureDevice?
    private var wantsRunning = false
    private var fps = 30
    private var shortSide = 1080
    private var rotation = 0
    /// Giro que pide la cámara en uso; `nil` mientras se abre, para no enviar una imagen torcida.
    private var horizon: Double?
    private var lockedAspect: Aspect?
    private var coordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationWatch: NSKeyValueObservation?
    #if targetEnvironment(simulator)
    private var synthetic: SyntheticCamera?
    #endif

    override init() {
        super.init()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        // El audio lo maneja WebRTC; que la cámara no lo toque.
        session.automaticallyConfiguresApplicationAudioSession = false
        session.usesApplicationAudioSession = true
        observe()
    }

    private func observe() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] _ in
            self?.queue.asyncAfter(deadline: .now() + 0.5) { self?.resume() }
        }
        center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in
            self?.onInterruption?(true)
        }
        center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { [weak self] _ in
            self?.onInterruption?(false)
            self?.queue.async { self?.resume() }
        }
    }

    private func resume() { if wantsRunning, !session.isRunning { session.startRunning() } }

    /// Cambia de cámara o de calidad sin dejar de transmitir.
    func select(cameraID: String, video: VideoSettings, settings: CameraSettings, locked: Bool) async throws -> Result {
        #if !targetEnvironment(simulator)
        guard await AVCaptureDevice.requestAccess(for: .video) else { throw Failure.denied }
        #endif
        return try await onQueue { [self] in
            shortSide = video.resolution.shortSide
            #if targetEnvironment(simulator)
            synthetic = synthetic ?? SyntheticCamera(queue: queue) { [weak self] in self?.deliver($0, rotation: $1, time: $2) }
            return Result(limits: CameraLimits(zoom: 1...10, iso: 50...3000, exposure: 0.0001...0.03, hasFocus: true, hasWhiteBalance: true))
            #else
            guard let device = AVCaptureDevice(uniqueID: cameraID) else { throw Failure.unavailable }
            let input = try AVCaptureDeviceInput(device: device)
            let previous = session.inputs
            session.beginConfiguration()
            session.sessionPreset = .inputPriority
            previous.forEach(session.removeInput)
            guard session.canAddInput(input) else {
                previous.forEach(session.addInput) // mejor la cámara anterior que ninguna
                session.commitConfiguration()
                throw Failure.unavailable
            }
            session.addInput(input)
            if session.outputs.isEmpty, session.canAddOutput(output) { session.addOutput(output) }

            // Con la forma bloqueada se recorta mucho al girar: se captura en 4K para no perder nitidez.
            let normal = choose(device, resolution: video.resolution, fps: video.fps)
            let sharper = locked ? choose(device, resolution: .p2160, fps: video.fps) : nil
            let choice = sharper?.isExact == true ? sharper : normal
            fps = choice?.fps ?? video.fps
            if let choice, (try? device.lockForConfiguration()) != nil {
                device.activeFormat = device.formats[choice.format.index]
                let duration = CMTime(value: 1, timescale: CMTimeScale(choice.fps))
                device.activeVideoMinFrameDuration = duration
                device.activeVideoMaxFrameDuration = duration
                device.unlockForConfiguration()
            }
            output.connection(with: .video)?.preferredVideoStabilizationMode = video.stabilization ? stabilization(for: device) : .off
            session.commitConfiguration()
            if self.device != device { horizon = nil }
            self.device = device
            watchRotation(of: device)
            apply(settings, to: device)
            wantsRunning = true
            resume()

            var result = Result(limits: limits(of: device))
            if let choice = normal, !choice.isExact {
                result.notice = "Esta cámara llega a \(choice.format.height)p a \(choice.fps) fps."
            }
            return result
            #endif
        }
    }

    func apply(_ settings: CameraSettings) {
        queue.async { [self] in if let device { apply(settings, to: device) } }
    }

    /// Con `aspect`, la forma se mantiene aunque se gire el teléfono; con `nil`, lo sigue.
    func lock(aspect: Aspect?) { queue.async { self.lockedAspect = aspect } }

    /// Forma con la que está saliendo la imagen ahora.
    func currentAspect() async -> Aspect { await withCheckedContinuation { c in queue.async { c.resume(returning: self.aspect) } } }

    func stop() {
        queue.async { [self] in
            wantsRunning = false
            if session.isRunning { session.stopRunning() }
            #if targetEnvironment(simulator)
            synthetic = nil
            #endif
        }
    }

    private var aspect: Aspect { lockedAspect ?? (rotation % 180 == 0 ? .landscape : .portrait) }

    private func deliver(_ buffer: CVPixelBuffer, rotation: Int, time: CMTime) {
        self.rotation = rotation
        guard let frame = renderer.render(buffer, rotation: rotation, aspect: aspect, shortSide: shortSide) else { return }
        onFrame?(frame, time)
    }

    private func onQueue<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Swift.Result { try work() }) }
        }
    }

    // MARK: - Dispositivo

    private func choose(_ device: AVCaptureDevice, resolution: Resolution, fps: Int) -> FormatChoice? {
        let formats = device.formats.enumerated().compactMap { index, format -> CameraFormat? in
            // Solo 8 bits: los formatos HDR no sirven para H.264.
            let type = CMFormatDescriptionGetMediaSubType(format.formatDescription)
            guard type == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange || type == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                  let top = format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() else { return nil }
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return CameraFormat(index: index, width: Int(size.width), height: Int(size.height), maxFPS: Int(top))
        }
        return FormatPicker.best(from: formats, resolution: resolution, fps: fps)
    }

    /// El modo automático puede retrasar la imagen cerca de un segundo; estos no.
    private func stabilization(for device: AVCaptureDevice) -> AVCaptureVideoStabilizationMode {
        let modes: [AVCaptureVideoStabilizationMode] = [.lowLatency, .standard]
        return modes.first { device.activeFormat.isVideoStabilizationModeSupported($0) } ?? .off
    }

    private func limits(of device: AVCaptureDevice) -> CameraLimits {
        let format = device.activeFormat
        let scale = device.displayVideoZoomFactorMultiplier
        let top = min(device.maxAvailableVideoZoomFactor * scale, 15)
        let custom = device.isExposureModeSupported(.custom)
        return CameraLimits(
            naturalZoom: device.isVirtualDevice ? 1 : device.minAvailableVideoZoomFactor * scale,
            zoom: (device.minAvailableVideoZoomFactor * scale)...max(top, device.minAvailableVideoZoomFactor * scale),
            iso: custom ? Double(format.minISO)...Double(format.maxISO) : nil,
            exposure: custom ? format.minExposureDuration.seconds...min(format.maxExposureDuration.seconds, 1 / Double(fps)) : nil,
            hasFocus: device.isLockingFocusWithCustomLensPositionSupported,
            hasWhiteBalance: device.isLockingWhiteBalanceWithCustomDeviceGainsSupported
        )
    }

    private func apply(_ settings: CameraSettings, to device: AVCaptureDevice) {
        guard (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        let format = device.activeFormat

        let scale = device.displayVideoZoomFactorMultiplier
        // Sin elección: 1× en la cámara combinada y el ángulo completo en cada lente suelto.
        let natural = device.isVirtualDevice ? 1 / scale : device.minAvailableVideoZoomFactor
        device.videoZoomFactor = min(max(settings.zoom.map { $0 / scale } ?? natural, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)

        if (settings.iso != nil || settings.exposure != nil), device.isExposureModeSupported(.custom) {
            let seconds = settings.exposure ?? device.exposureDuration.seconds
            let duration = CMTime(seconds: min(max(seconds, format.minExposureDuration.seconds), format.maxExposureDuration.seconds), preferredTimescale: 1_000_000)
            let iso = min(max(settings.iso.map(Float.init) ?? device.iso, format.minISO), format.maxISO)
            device.setExposureModeCustom(duration: duration, iso: iso)
        } else if device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposureMode = .continuousAutoExposure
        }

        if let focus = settings.focus, device.isLockingFocusWithCustomLensPositionSupported {
            device.setFocusModeLocked(lensPosition: Float(min(max(focus, 0), 1)))
        } else if device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusMode = .continuousAutoFocus
        }

        if let kelvin = settings.whiteBalance, device.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
            var gains = device.deviceWhiteBalanceGains(for: .init(temperature: Float(kelvin), tint: 0))
            let top = device.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1), top)
            gains.greenGain = min(max(gains.greenGain, 1), top)
            gains.blueGain = min(max(gains.blueGain, 1), top)
            device.setWhiteBalanceModeLocked(with: gains)
        } else if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
    }

    private func watchRotation(of device: AVCaptureDevice) {
        DispatchQueue.main.async { [self] in
            let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
            self.coordinator = coordinator
            rotationWatch = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) { [weak self] coordinator, _ in
                let angle = Double(coordinator.videoRotationAngleForHorizonLevelCapture)
                self?.queue.async { if self?.device == device { self?.horizon = angle } }
            }
        }
    }
}

extension CameraCapture: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let horizon, let buffer = CMSampleBufferGetImageBuffer(sample) else { return }
        let rotation = FrameGeometry.rotation(horizon: horizon, applied: Double(connection.videoRotationAngle))
        deliver(buffer, rotation: rotation, time: CMSampleBufferGetPresentationTimeStamp(sample))
    }
}
