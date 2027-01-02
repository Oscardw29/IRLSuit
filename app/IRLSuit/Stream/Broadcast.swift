import IRLSuitCore
import Observation
import UIKit

/// Una sesión abierta: une cámara, micrófono y envío, y aplica sus ajustes en vivo.
@MainActor @Observable
final class Broadcast {
    static let page = URL(string: "https://oscardw29.github.io/IRLSuit/fuente/")!

    var session: Session { didSet { if session != oldValue { changed(from: oldValue) } } }
    private(set) var cameraID: String
    private(set) var limits = CameraLimits()
    private(set) var notice: String?
    private(set) var isCameraOn = true
    let engine: StreamEngine
    let microphone = MicrophoneController()
    let sink = FrameSink()

    @ObservationIgnored private let capture = CameraCapture()
    @ObservationIgnored private let save: (Session) -> Void

    init(session: Session, save: @escaping (Session) -> Void) {
        var session = session
        let initial = CameraCatalog.defaultPair
        let known = Set(CameraCatalog.all.map(\.id))
        // Una cámara guardada puede no existir en este iPhone.
        if session.cameras.a.map(known.contains) != true { session.cameras.a = initial.a }
        if session.cameras.b.map(known.contains) != true { session.cameras.b = initial.b }
        session.lastUsed = .now
        self.session = session
        self.save = save
        cameraID = session.cameras.a ?? CameraCatalog.all.first?.id ?? ""
        engine = StreamEngine(sink: sink, microphone: microphone.device)
        capture.onFrame = { [sink] buffer, time in sink.push(buffer, time: time) }
        save(session)
    }

    var link: SessionLink { SessionLink(ids: session.link, key: KeychainStore.key(for: session.id)) }
    var cameraSettings: CameraSettings {
        get { session.cameraSettings[cameraID] ?? CameraSettings() }
        set { session.cameraSettings[cameraID] = newValue }
    }

    func open() async {
        if session.lockAspect { capture.lock(aspect: .landscape) }
        await select(cameraID)
    }

    func close() async {
        await stop()
        capture.stop()
    }

    // MARK: - Controles

    func toggleLive() async { engine.isRunning ? await stop() : await start() }

    private func start() async {
        UIApplication.shared.isIdleTimerDisabled = true
        engine.setVideo(on: isCameraOn)
        engine.start(link: link, video: session.video, audio: session.audio)
        await microphone.start(session.audio)
    }

    private func stop() async {
        await engine.stop()
        microphone.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func toggleMute() { engine.setMuted(!engine.isMuted) }

    func toggleCamera() {
        isCameraOn.toggle()
        engine.setVideo(on: isCameraOn)
    }

    /// Alterna entre las cámaras A y B. Desde otra cámara, vuelve a la A.
    func swapCamera() async {
        let next = cameraID == session.cameras.a ? session.cameras.b : session.cameras.a
        if let next { await select(next) }
    }

    func select(_ id: String) async {
        cameraID = id
        do {
            let result = try await capture.select(cameraID: id, video: session.video, settings: cameraSettings, locked: session.lockAspect)
            guard cameraID == id else { return }
            limits = result.limits
            notice = result.notice
        } catch {
            notice = error.localizedDescription
        }
    }

    /// iOS apaga la cámara en segundo plano: OBS debe verla irse, no congelarse.
    func sceneChanged(isActive: Bool) {
        guard engine.isRunning, isCameraOn else { return }
        engine.setVideo(on: isActive)
    }

    func renewLink() {
        KeychainStore.renew(for: session.id)
        session.link = .random()
    }

    // MARK: - Ajustes en vivo

    private func changed(from old: Session) {
        save(session)
        if session.cameraSettings[cameraID] != old.cameraSettings[cameraID] { capture.apply(cameraSettings) }
        if session.video != old.video { engine.update(session.video) }
        if session.audio != old.audio {
            microphone.apply(session.audio)
            engine.update(session.audio)
        }
        let reopen = session.video.resolution != old.video.resolution || session.video.fps != old.video.fps
            || session.video.stabilization != old.video.stabilization || session.lockAspect != old.lockAspect
        guard reopen else { return }
        Task {
            if session.lockAspect != old.lockAspect {
                capture.lock(aspect: session.lockAspect ? await capture.currentAspect() : nil)
            }
            await select(cameraID)
        }
    }
}
