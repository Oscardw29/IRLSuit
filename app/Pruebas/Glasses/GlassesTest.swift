import MWDATCamera
import MWDATCore
import Observation
import UIKit

/// Prueba 4: video de las Ray-Ban Meta por Bluetooth Classic, que no exige
/// permisos de una cuenta de pago. El SDK elige esa vía al ver
/// `com.meta.ar.wearable` en Info.plist.
@MainActor @Observable
final class GlassesTest {
    enum State: Equatable { case idle, connecting, live, paused, failed(String) }

    private(set) var state = State.idle
    private(set) var isRegistered = false
    private(set) var registrationError: String?
    private(set) var needsGlassesAppUpdate = false
    private(set) var image: UIImage?
    private(set) var meter = FrameMeter()
    let microphone = PhoneMicrophone()

    var isRunning: Bool { state == .connecting || state == .live || state == .paused }
    /// Instante de la medición: ahora, o el momento en que se detuvo.
    var measuredAt: TimeInterval { endedAt ?? ProcessInfo.processInfo.systemUptime }

    private var endedAt: TimeInterval?
    @ObservationIgnored private var session: DeviceSession?
    @ObservationIgnored private var camera: MWDATCamera.Camera?
    @ObservationIgnored private var configuration = StreamConfiguration()
    @ObservationIgnored private let tokens = ListenerTokenBag()

    func observeRegistration() async {
        for await registration in Wearables.shared.registrationStateStream() {
            isRegistered = registration == .registered
        }
    }

    /// Abre la app Meta AI para autorizar a IRLSuit Pruebas.
    func register() async {
        registrationError = nil
        do { try await Wearables.shared.startRegistration() } catch { registrationError = error.localizedDescription }
    }

    func openGlassesAppUpdate() async {
        do { try await Wearables.shared.openDATGlassesAppUpdate() } catch { registrationError = error.localizedDescription }
    }

    func start(resolution: StreamingResolution, frameRate: UInt) async {
        guard !isRunning else { return }
        state = .connecting
        needsGlassesAppUpdate = false
        image = nil
        resetMeter()
        configuration = StreamConfiguration(videoCodec: .raw, resolution: resolution, frameRate: frameRate)
        do {
            let wearables = Wearables.shared
            if try await wearables.checkPermissionStatus(.camera) != .granted,
               try await wearables.requestPermission(.camera) != .granted {
                return fail("No diste permiso de cámara en la app Meta AI.")
            }
            guard state == .connecting else { return } // se pulsó Detener mientras tanto
            let session = try wearables.createSession(deviceSelector: AutoDeviceSelector(wearables: wearables))
            self.session = session
            listen(to: session)
            try session.start()
        } catch {
            report(error)
        }
    }

    func stop() {
        tearDown()
        state = .idle
    }

    /// Empieza la medición de cero, para separar "sin micrófono" de "con micrófono".
    func setMicrophone(_ on: Bool) async {
        if on { await microphone.start() } else { microphone.stop() }
        resetMeter()
    }

    private func resetMeter() {
        meter = FrameMeter()
        endedAt = nil
    }

    // MARK: - Eventos del SDK

    private func listen(to session: DeviceSession) {
        // La mayoría de los fallos llega solo por errorPublisher.
        session.errorPublisher.listen { [weak self] error in
            Task { @MainActor in self?.report(error) }
        }.store(in: tokens)
        session.statePublisher.listen { [weak self] sessionState in
            Task { @MainActor in await self?.sessionChanged(to: sessionState) }
        }.store(in: tokens)
    }

    private func sessionChanged(to sessionState: DeviceSessionState) async {
        switch sessionState {
        case .started where camera == nil && state == .connecting:
            startCamera()
        case .stopped:
            // El motivo concreto puede llegar un instante después que el cierre.
            try? await Task.sleep(for: .milliseconds(500))
            fail("Las gafas cerraron la conexión. Póntelas y revisa el modo desarrollador en Meta AI.")
        default:
            break
        }
    }

    private func startCamera() {
        do {
            guard let camera = try session?.addCamera(config: configuration) else {
                return fail("Las gafas no dieron acceso a la cámara.")
            }
            self.camera = camera
            let stream = camera.stream
            stream.videoFramePublisher.listen { [weak self] frame in
                let time = ProcessInfo.processInfo.systemUptime
                let image = frame.makeUIImage()
                Task { @MainActor in self?.show(image, time: time) }
            }.store(in: tokens)
            stream.errorPublisher.listen { [weak self] error in
                Task { @MainActor in self?.report(error) }
            }.store(in: tokens)
            stream.statePublisher.listen { [weak self] streamState in
                Task { @MainActor in self?.streamChanged(to: streamState) }
            }.store(in: tokens)
            stream.start()
        } catch {
            report(error)
        }
    }

    private func streamChanged(to streamState: StreamState) {
        if streamState == .paused, state == .live {
            state = .paused
        } else if streamState == .streaming, state == .paused {
            state = .live
            resetMeter() // la pausa la pidió alguien; no es un fallo de la conexión
        }
    }

    private func show(_ newImage: UIImage?, time: TimeInterval) {
        guard state == .connecting || state == .live, let newImage else { return }
        state = .live
        UIApplication.shared.isIdleTimerDisabled = true
        image = newImage
        meter.add(time: time, width: Int(newImage.size.width * newImage.scale), height: Int(newImage.size.height * newImage.scale))
    }

    // MARK: - Cierre

    private func report(_ error: Error) {
        if let error = error as? DeviceSessionError, case .datAppOnTheGlassesUpdateRequired = error {
            needsGlassesAppUpdate = true
        }
        fail(error.localizedDescription)
    }

    /// Suelta la sesión para poder reintentar. Conserva el primer motivo e ignora avisos tardíos.
    private func fail(_ reason: String) {
        guard isRunning else { return }
        tearDown()
        state = .failed(reason)
    }

    private func tearDown() {
        if endedAt == nil { endedAt = ProcessInfo.processInfo.systemUptime }
        microphone.stop()
        tokens.clear()
        camera?.stop()
        session?.stop()
        camera = nil
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
