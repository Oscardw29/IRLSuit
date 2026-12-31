import AVFoundation
import MWDATCamera
import MWDATCore
import Observation
import UIKit

/// Prueba 4: video de las Ray-Ban Meta por Bluetooth Classic, que no exige
/// permisos de una cuenta de pago. El SDK elige esa vía al ver
/// `com.meta.ar.wearable` en Info.plist.
@MainActor @Observable
final class GlassesTest {
    enum State: Equatable { case idle, connecting, live, failed(String) }

    private(set) var state = State.idle
    private(set) var isRegistered = false
    private(set) var registrationError: String?
    private(set) var image: UIImage?
    private(set) var meter = FrameMeter()
    private(set) var microphoneError: String?
    var usesPhoneMicrophone = false {
        didSet { usesPhoneMicrophone ? startMicrophone() : stopMicrophone() }
    }

    @ObservationIgnored private var session: DeviceSession?
    @ObservationIgnored private var camera: MWDATCamera.Camera?
    @ObservationIgnored private let tokens = ListenerTokenBag()
    @ObservationIgnored private var microphone: AVAudioEngine?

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

    func start(resolution: StreamingResolution, frameRate: UInt) async {
        guard state != .connecting, state != .live else { return }
        state = .connecting
        meter = FrameMeter()
        image = nil
        do {
            let wearables = Wearables.shared
            if try await wearables.checkPermissionStatus(.camera) != .granted,
               try await wearables.requestPermission(.camera) != .granted {
                return fail("No diste permiso de cámara en la app Meta AI.")
            }
            let session = try wearables.createSession(deviceSelector: AutoDeviceSelector(wearables: wearables))
            self.session = session
            let states = session.stateStream()
            try session.start()
            for await sessionState in states {
                if sessionState == .started { break }
                if sessionState == .stopped {
                    return fail("Las gafas cerraron la conexión. Póntelas y revisa el modo desarrollador en Meta AI.")
                }
            }
            guard state == .connecting else { return } // se pulsó Detener mientras conectaba
            let configuration = StreamConfiguration(videoCodec: .raw, resolution: resolution, frameRate: frameRate)
            guard let camera = try session.addCamera(config: configuration) else {
                return fail("Las gafas no dieron acceso a la cámara.")
            }
            self.camera = camera
            listen(to: camera.stream)
            camera.stream.start()
        } catch {
            fail(error.localizedDescription)
        }
    }

    func stop() {
        tearDown()
        state = .idle
    }

    private func tearDown() {
        usesPhoneMicrophone = false
        tokens.clear()
        camera?.stop()
        session?.stop()
        camera = nil
        session = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func listen(to stream: MWDATCamera.Stream) {
        stream.videoFramePublisher.listen { [weak self] frame in
            let time = ProcessInfo.processInfo.systemUptime
            let image = frame.makeUIImage()
            Task { @MainActor in self?.show(image, time: time) }
        }.store(in: tokens)
        stream.errorPublisher.listen { [weak self] error in
            Task { @MainActor in self?.fail(error.localizedDescription) }
        }.store(in: tokens)
    }

    private func show(_ newImage: UIImage?, time: TimeInterval) {
        guard state == .connecting || state == .live, let newImage else { return }
        state = .live
        UIApplication.shared.isIdleTimerDisabled = true
        image = newImage
        meter.add(time: time, width: Int(newImage.size.width * newImage.scale), height: Int(newImage.size.height * newImage.scale))
    }

    /// Suelta la sesión para poder reintentar; un aviso tardío tras Detener se ignora.
    private func fail(_ reason: String) {
        guard state != .idle else { return }
        tearDown()
        state = .failed(reason)
    }

    /// Captura con el micrófono del iPhone, sin permitir el de las gafas:
    /// abrir su micrófono por Bluetooth corta la cámara.
    private func startMicrophone() {
        microphoneError = nil
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playAndRecord, mode: .videoRecording, options: [.mixWithOthers])
            try audio.setActive(true)
            try audio.setPreferredInput(audio.availableInputs?.first { $0.portType == .builtInMic })
            let engine = AVAudioEngine()
            engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { _, _ in }
            try engine.start()
            microphone = engine
        } catch {
            microphoneError = error.localizedDescription
        }
    }

    private func stopMicrophone() {
        microphone?.inputNode.removeTap(onBus: 0)
        microphone?.stop()
        microphone = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
