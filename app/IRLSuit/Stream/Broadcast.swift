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
    /// iOS quitó la cámara: otra app la usa o el iPhone está muy caliente.
    private(set) var isCameraInterrupted = false
    let engine: StreamEngine
    let microphone = MicrophoneController()
    let sink = FrameSink()
    let panels = PanelStore()
    /// Aumento que se ve mientras el dedo hace zoom.
    private(set) var liveZoom: Double?
    @ObservationIgnored private var zoomGoal: Double?
    @ObservationIgnored private var zoomArrived = true
    /// Forma de la imagen que se envía, para dibujar las guías encima.
    private(set) var imageAspect = 9.0 / 16
    @ObservationIgnored private var batteryStart: (level: Double, date: Date)?
    /// Valores de la cámara mientras manda un preset.
    private(set) var reading: CameraReading?

    @ObservationIgnored private let capture = CameraCapture()
    @ObservationIgnored private let missingNotice: String?
    @ObservationIgnored private let save: (Session) -> Void
    /// Se abrió con «Transmitir»: sale al aire en cuanto la cámara está lista.
    @ObservationIgnored private var startsLive: Bool

    init(session: Session, startsLive: Bool = false, save: @escaping (Session) -> Void) {
        var session = session
        let initial = CameraCatalog.defaultPair
        let known = Set(CameraCatalog.all.map(\.id))
        // Una cámara guardada puede no existir en este iPhone.
        let isMissing = [session.cameras.a, session.cameras.b].compactMap { $0 }.contains { !known.contains($0) }
        missingNotice = isMissing ? "Una cámara guardada no está en este iPhone. Uso la más parecida." : nil
        if session.cameras.a.map(known.contains) != true { session.cameras.a = initial.a }
        if session.cameras.b.map(known.contains) != true { session.cameras.b = initial.b }
        session.lastUsed = .now
        self.session = session
        self.save = save
        self.startsLive = startsLive
        cameraID = session.cameras.a ?? CameraCatalog.all.first?.id ?? ""
        engine = StreamEngine(sink: sink, microphone: microphone.device)
        capture.onFrame = { [sink] buffer, time in sink.push(buffer, time: time) }
        save(session)
        capture.onInterruption = { [weak self] interrupted in
            Task { @MainActor in self?.isCameraInterrupted = interrupted }
        }
        capture.onZoom = { [weak self] value, arrived in
            Task { @MainActor in self?.zoomed(to: value, arrived: arrived) }
        }
        sink.onAspect = { [weak self] aspect in
            Task { @MainActor in self?.imageAspect = aspect }
        }
    }

    var link: SessionLink { SessionLink(ids: session.link, key: KeychainStore.key(for: session.id)) }
    var cameraSettings: CameraSettings {
        get { session.cameraSettings[cameraID] ?? CameraSettings() }
        set { session.cameraSettings[cameraID] = newValue }
    }

    func open() async {
        if session.lockAspect { capture.lock(aspect: session.lockedPortrait ? .portrait : .landscape) }
        await select(cameraID)
    }

    func close() async {
        await stop()
        Covers.save(sink.snapshot(), for: session.id)
        capture.stop()
        panels.closeAll()
    }

    // MARK: - Controles

    func toggleLive() async { engine.isRunning ? await stop() : await start() }

    func startIfAsked() async {
        guard startsLive, !engine.isRunning else { return }
        startsLive = false
        await start()
    }

    private func start() async {
        UIApplication.shared.isIdleTimerDisabled = true
        batteryStart = Battery.shared.isCharging ? nil : (Battery.shared.level, .now)
        engine.setVideo(on: isCameraOn)
        engine.start(link: link, video: session.video, audio: session.audio)
        await microphone.start(session.audio)
    }

    private func stop() async {
        if let since = engine.liveSince { session.lastDuration = Date.now.timeIntervalSince(since) }
        if let start = batteryStart, !Battery.shared.isCharging { Battery.shared.learn(from: start.level, since: start.date) }
        batteryStart = nil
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

    /// Aumento actual de la cámara en uso.
    var zoom: Double { min(max(liveZoom ?? cameraSettings.zoom ?? limits.naturalZoom, limits.zoom.lowerBound), limits.zoom.upperBound) }

    /// El dedo marca a dónde ir; la cámara llega con su propia inercia.
    func dragZoom(to goal: Double) {
        let current = zoom
        zoomGoal = goal
        liveZoom = current
        capture.zoom(to: goal, from: current)
    }

    func endZoom() {
        if let zoomGoal { cameraSettings.zoom = zoomGoal }
        zoomGoal = nil
        if zoomArrived { liveZoom = nil }
    }

    private func zoomed(to value: Double, arrived: Bool) {
        zoomArrived = arrived
        guard liveZoom != nil else { return }
        liveZoom = arrived && zoomGoal == nil ? nil : value
    }

    func use(_ preset: CameraPreset) {
        var settings = cameraSettings
        (settings.iso, settings.exposure, settings.whiteBalance) = (nil, nil, nil)
        settings.preset = preset == .auto ? nil : preset
        cameraSettings = settings
    }

    /// Al mover un control a mano, el preset deja sus valores del momento y se retira.
    func leavePreset(_ change: (inout CameraSettings) -> Void) {
        var settings = cameraSettings
        if settings.preset != nil {
            settings.preset = nil
            let now = reading ?? CameraReading.example(cameraSettings.preset, fps: session.video.fps)
            (settings.iso, settings.exposure, settings.whiteBalance) = (now?.iso, now?.exposure, now?.kelvin)
        }
        change(&settings)
        cameraSettings = settings
    }

    /// Mantiene al día los valores mientras los ajustes de cámara están a la vista.
    func watchCamera() async {
        while !Task.isCancelled {
            if cameraSettings.preset != nil {
                let now = await capture.reading() ?? CameraReading.example(cameraSettings.preset, fps: session.video.fps)
                if now != reading { reading = now }
            }
            try? await Task.sleep(for: .milliseconds(120))
        }
    }

    func select(_ id: String) async {
        if cameraID != id { (reading, liveZoom, zoomGoal) = (nil, nil, nil) }
        cameraID = id
        do {
            let result = try await capture.select(cameraID: id, video: session.video, settings: cameraSettings, locked: session.lockAspect)
            guard cameraID == id else { return }
            limits = result.limits
            notice = result.notice ?? missingNotice
        } catch {
            notice = error.localizedDescription
        }
    }

    /// iOS apaga la cámara en segundo plano: OBS debe verla irse, no congelarse.
    func sceneChanged(isActive: Bool) {
        if isActive { microphone.sceneBecameActive() }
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
        if session.panels != old.panels { panels.keep(only: session.panels) }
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
                if session.lockAspect {
                    let aspect = await capture.currentAspect()
                    session.lockedPortrait = aspect == .portrait
                    capture.lock(aspect: aspect)
                } else {
                    capture.lock(aspect: nil)
                }
            }
            await select(cameraID)
        }
    }
}
