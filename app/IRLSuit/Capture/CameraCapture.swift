import AVFoundation
import IRLSuitCore
import QuartzCore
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

    /// Aumento real en cada instante del zoom; `true` cuando llegó.
    var onZoom: (@Sendable (Double, Bool) -> Void)?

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
    /// Ajustes ya puestos en la cámara, para tocar solo lo que cambia.
    private var applied: CameraSettings?
    private var zoomTarget: Double?
    private var zoomSpring = ZoomSpring(1)
    private var isZooming = false
    private var lastTick: CFTimeInterval = 0
    /// `tint` es `nil` al volver al automático: ahí el color ya lo lleva iOS.
    private var transition: (from: CameraLook, to: CameraLook, tint: Float?, start: CFTimeInterval)?
    private var ticker: DispatchSourceTimer?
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
                guarded("formato de cámara") {
                    device.activeFormat = device.formats[choice.format.index]
                    let duration = CMTime(value: 1, timescale: CMTimeScale(choice.fps))
                    device.activeVideoMinFrameDuration = duration
                    device.activeVideoMaxFrameDuration = duration
                }
                device.unlockForConfiguration()
                Diary.note("cámara \(device.localizedName): \(choice.format.width)×\(choice.format.height) a \(choice.fps), pedido \(video.resolution.rawValue) a \(video.fps)")
            }
            output.connection(with: .video)?.preferredVideoStabilizationMode = video.stabilization ? stabilization(for: device) : .off
            session.commitConfiguration()
            if self.device != device { horizon = nil }
            self.device = device
            watchRotation(of: device)
            applied = nil
            zoomTarget = nil
            isZooming = false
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
            zoomTarget = nil
            isZooming = false
            transition = nil
            tickIfNeeded()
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
        guarded("ajustes de cámara") { applyLocked(settings, to: device) }
    }

    private func applyLocked(_ settings: CameraSettings, to device: AVCaptureDevice) {
        let old = applied
        applied = settings

        // Sin elección: 1× en la cámara combinada y el ángulo completo en cada lente suelto.
        let scale = device.displayVideoZoomFactorMultiplier
        let natural = device.isVirtualDevice ? 1 : device.minAvailableVideoZoomFactor * scale
        if old == nil {
            device.videoZoomFactor = factor(settings.zoom ?? natural, for: device)
        } else if old?.zoom != settings.zoom {
            startZoom(from: Double(device.videoZoomFactor) * scale)
            zoomTarget = Double(factor(settings.zoom ?? natural, for: device)) * scale
            tickIfNeeded()
        }

        if old == nil || old?.focus != settings.focus { applyFocus(settings, to: device) }
        if let look = settings.preset?.look(fps: fps) {
            if old?.preset != settings.preset { start(look, on: device) }
        } else if old == nil || old?.preset != settings.preset || old?.iso != settings.iso
                    || old?.exposure != settings.exposure || old?.whiteBalance != settings.whiteBalance {
            let isManual = settings.iso != nil || settings.exposure != nil
            if old?.preset != nil, !isManual { easeBack(on: device) } else { leaveLook(on: device) }
            applyExposure(settings, to: device)
            applyWhiteBalance(settings, to: device)
        }
    }

    private func applyExposure(_ settings: CameraSettings, to device: AVCaptureDevice) {
        let format = device.activeFormat
        if (settings.iso != nil || settings.exposure != nil), device.isExposureModeSupported(.custom) {
            let seconds = settings.exposure ?? device.exposureDuration.seconds
            let iso = min(max(settings.iso.map(Float.init) ?? device.iso, format.minISO), format.maxISO)
            device.setExposureModeCustom(duration: duration(seconds, for: device), iso: iso)
        } else if device.isExposureModeSupported(.continuousAutoExposure) {
            device.exposureMode = .continuousAutoExposure
        }
    }

    private func applyFocus(_ settings: CameraSettings, to device: AVCaptureDevice) {
        if let focus = settings.focus, device.isLockingFocusWithCustomLensPositionSupported {
            device.setFocusModeLocked(lensPosition: Float(min(max(focus, 0), 1)))
        } else if device.isFocusModeSupported(.continuousAutoFocus) {
            device.focusMode = .continuousAutoFocus
        }
    }

    private func applyWhiteBalance(_ settings: CameraSettings, to device: AVCaptureDevice) {
        if let kelvin = settings.whiteBalance, device.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
            lock(kelvin: kelvin, tint: 0, on: device)
        } else if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
            device.whiteBalanceMode = .continuousAutoWhiteBalance
        }
    }

    private func lock(kelvin: Double, tint: Float, on device: AVCaptureDevice) {
        var gains = device.deviceWhiteBalanceGains(for: .init(temperature: Float(kelvin), tint: tint))
        let top = device.maxWhiteBalanceGain
        gains.redGain = min(max(gains.redGain, 1), top)
        gains.greenGain = min(max(gains.greenGain, 1), top)
        gains.blueGain = min(max(gains.blueGain, 1), top)
        device.setWhiteBalanceModeLocked(with: gains)
    }

    private func duration(_ seconds: Double, for device: AVCaptureDevice) -> CMTime {
        let format = device.activeFormat
        let time = CMTime(seconds: seconds, preferredTimescale: 1_000_000_000)
        return CMTimeMaximum(CMTimeMinimum(time, format.maxExposureDuration), format.minExposureDuration)
    }

    private func factor(_ zoom: Double, for device: AVCaptureDevice) -> CGFloat {
        min(max(zoom / device.displayVideoZoomFactorMultiplier, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
    }

    // MARK: - Cambios graduales

    /// Zoom mientras se desliza el dedo. No se guarda: eso lo hace quien llama al soltar.
    func zoom(to zoom: Double, from current: Double) {
        queue.async { [self] in
            applied?.zoom = zoom
            if let device {
                let scale = device.displayVideoZoomFactorMultiplier
                startZoom(from: Double(device.videoZoomFactor) * scale)
                zoomTarget = Double(factor(zoom, for: device)) * scale
            } else {
                startZoom(from: current)
                zoomTarget = zoom
            }
            tickIfNeeded()
        }
    }

    /// Conserva la inercia si ya venía en movimiento.
    private func startZoom(from current: Double) {
        if zoomTarget == nil { zoomSpring = ZoomSpring(max(current, 0.1)) }
        isZooming = true
    }

    /// Lo que la cámara está usando ahora mismo; `nil` si no hay ninguna abierta.
    func reading() async -> CameraReading? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                continuation.resume(returning: device.flatMap {
                    let now = CameraReading(iso: Double($0.iso), exposure: $0.exposureDuration.seconds, kelvin: Double(temperature(of: $0).temperature))
                    return now.isValid ? now : nil
                })
            }
        }
    }

    private func temperature(of device: AVCaptureDevice) -> AVCaptureDevice.WhiteBalanceTemperatureAndTintValues {
        var gains = device.deviceWhiteBalanceGains
        // Recién abierta puede dar ganancias fuera de rango, y convertirlas cerraría la app.
        let top = device.maxWhiteBalanceGain
        gains.redGain = min(max(gains.redGain, 1), top)
        gains.greenGain = min(max(gains.greenGain, 1), top)
        gains.blueGain = min(max(gains.blueGain, 1), top)
        return device.temperatureAndTintValues(for: gains)
    }

    private func start(_ goal: CameraLook, on device: AVCaptureDevice) {
        let now = temperature(of: device)
        // Desde el tiempo que usa ahora: bajar el máximo desde ahí no da un salto de luz.
        let seconds = min(max(device.exposureDuration.seconds, 1.0 / 8000), 1 / Double(fps))
        let from = CameraLook(maxSeconds: max(seconds, goal.maxSeconds), bias: Double(device.exposureTargetBias), kelvin: Double(now.temperature))
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        transition = (from, goal, now.tint, CACurrentMediaTime())
        tickIfNeeded()
    }

    /// Vuelve al automático tan despacio como llegó, y al final suelta los límites.
    private func easeBack(on device: AVCaptureDevice) {
        let limit = device.activeMaxExposureDuration.seconds
        let frame = 1 / Double(fps)
        let from = CameraLook(maxSeconds: limit.isFinite && limit > 0 ? min(limit, frame) : frame, bias: Double(device.exposureTargetBias), kelvin: 5000)
        transition = (from, CameraLook(maxSeconds: frame, bias: 0, kelvin: 5000), nil, CACurrentMediaTime())
        tickIfNeeded()
    }

    private func put(_ look: CameraLook, tint: Float?, on device: AVCaptureDevice) {
        device.activeMaxExposureDuration = duration(look.maxSeconds, for: device)
        device.setExposureTargetBias(min(max(Float(look.bias), device.minExposureTargetBias), device.maxExposureTargetBias))
        if let tint, device.isLockingWhiteBalanceWithCustomDeviceGainsSupported { lock(kelvin: look.kelvin, tint: tint, on: device) }
    }

    /// Devuelve a iOS los límites que puso un preset.
    private func leaveLook(on device: AVCaptureDevice) {
        transition = nil
        tickIfNeeded()
        device.activeMaxExposureDuration = .invalid
        device.setExposureTargetBias(0)
    }

    /// Un reloj que solo corre mientras hay algo cambiando.
    private func tickIfNeeded() {
        guard zoomTarget != nil || transition != nil else {
            ticker?.cancel()
            ticker = nil
            return
        }
        guard ticker == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1.0 / 60, leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in self?.tick() }
        ticker = timer
        lastTick = CACurrentMediaTime()
        timer.resume()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let elapsed = min(now - lastTick, 0.05)
        lastTick = now
        if let target = zoomTarget {
            zoomSpring.step(to: target, seconds: elapsed)
            if zoomSpring.value == target { zoomTarget = nil }
            onZoom?(zoomSpring.value, zoomTarget == nil)
        }
        defer { tickIfNeeded() }
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        defer { device.unlockForConfiguration() }
        guarded("cambio gradual") { advance(device) }
    }

    private func advance(_ device: AVCaptureDevice) {
        let zoom = factor(zoomSpring.value, for: device)
        if zoomTarget != nil || zoom != device.videoZoomFactor, isZooming { device.videoZoomFactor = zoom }
        isZooming = zoomTarget != nil
        if let (from, to, tint, start) = transition {
            let time = CACurrentMediaTime() - start
            let left = Float(max(0, 1 - time / CameraLook.transition))
            put(.blend(from: from, to: to, at: time), tint: tint.map { $0 * left }, on: device)
            if time >= CameraLook.transition {
                if tint == nil { device.activeMaxExposureDuration = .invalid }
                transition = nil
            }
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
