import AVFoundation
import IRLSuitCore
import Observation

struct MicrophoneInput: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let symbol: String
}

/// Abre el micrófono elegido, lo recupera tras una llamada y avisa de lo que pasa.
@MainActor @Observable
final class MicrophoneController {
    private(set) var status = MicrophonePolicy.Status.off
    private(set) var inputs: [MicrophoneInput] = []
    private(set) var currentInput = ""
    /// Volumen reciente, de 0 a 1.
    private(set) var level: Float = 0
    let device = MicrophoneDevice()

    @ObservationIgnored private var settings = AudioSettings()
    @ObservationIgnored private var policy = MicrophonePolicy()
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var metering: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private var audio: AVAudioSession { .sharedInstance() }

    func start(_ settings: AudioSettings) async {
        guard !isRunning else { return }
        isRunning = true
        policy = MicrophonePolicy()
        self.settings = settings
        applyGain()
        observe()
        guard await AVAudioApplication.requestRecordPermission() else { return handle(.denied) }
        guard isRunning else { return }
        activate()
        metering = Task { [weak self] in
            var stuck = 0
            while !Task.isCancelled, let self {
                self.level = self.device.level
                // Vigila que el micrófono siga entregando sonido de verdad.
                stuck = self.device.isStuck && self.status != .busy ? stuck + 1 : 0
                if stuck > 10 { stuck = 0; self.handle(.failed) }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    func stop() {
        isRunning = false
        retry?.cancel()
        metering?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        try? audio.setActive(false, options: .notifyOthersOnDeactivation)
        level = 0
        status = .off
    }

    func apply(_ settings: AudioSettings) {
        let old = self.settings
        self.settings = settings
        applyGain()
        // Cambiar de entrada, frecuencia o búfer exige volver a abrir el micrófono.
        if isRunning, settings.inputID != old.inputID || settings.sampleRate != old.sampleRate || settings.latency != old.latency {
            policy = MicrophonePolicy()
            activate()
        }
    }

    /// Lista las entradas sin empezar a capturar, para elegirlas antes de transmitir.
    func refreshInputs() {
        if !isRunning { try? configureCategory() }
        inputs = (audio.availableInputs ?? []).map { port in
            MicrophoneInput(id: port.uid, name: name(of: port), symbol: symbol(of: port))
        }
        currentInput = audio.currentRoute.inputs.first.map(name(of:)) ?? ""
    }

    // MARK: - Reglas

    private func handle(_ event: MicrophonePolicy.Event) {
        let action = policy.handle(event)
        status = policy.status
        switch action {
        case .none: break
        case .activate: activate()
        case .useBuiltIn:
            try? audio.setPreferredInput(audio.availableInputs?.first { $0.portType == .builtInMic })
            device.restart()
        case .retryLater:
            retry?.cancel()
            retry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled, self?.isRunning == true { self?.activate() }
            }
        }
    }

    private func configureCategory() throws {
        // Compartir el audio evita que otra app impida abrir el micrófono.
        try audio.setCategory(.playAndRecord, mode: .videoRecording, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothHFP])
    }

    private func activate() {
        do {
            try configureCategory()
            try? audio.setPreferredSampleRate(Double(settings.sampleRate))
            try? audio.setPreferredIOBufferDuration(settings.latency.bufferDuration)
            try audio.setActive(true)
            // Sin elección manual se fija el del iPhone: iOS saltaría solo a unos audífonos Bluetooth.
            let ports = audio.availableInputs ?? []
            let chosen = ports.first { $0.uid == settings.inputID } ?? preferred(in: ports)
            try audio.setPreferredInput(chosen)
            device.restart()
            refreshInputs()
            handle(.activated)
        } catch {
            handle(.failed)
        }
    }

    /// Un micrófono conectado por cable se usa solo; uno Bluetooth hay que elegirlo.
    private func preferred(in ports: [AVAudioSessionPortDescription]) -> AVAudioSessionPortDescription? {
        ports.first { $0.portType == .usbAudio } ?? ports.first { $0.portType == .headsetMic } ?? ports.first { $0.portType == .builtInMic }
    }

    /// Siempre por software: así el mismo ajuste suena igual con cualquier micrófono.
    private func applyGain() { device.apply(gainDB: settings.gainDB, gateDB: settings.gateDB) }

    /// Al volver a la app, comprueba que una llamada no dejó el micrófono cerrado.
    func sceneBecameActive() {
        if isRunning, status == .busy || device.isStuck { activate() }
    }

    private func name(of port: AVAudioSessionPortDescription) -> String {
        port.portType == .builtInMic ? "Micrófono del iPhone" : port.portName
    }

    private func symbol(of port: AVAudioSessionPortDescription) -> String {
        switch port.portType {
        case .builtInMic: "iphone"
        case .usbAudio: "cable.connector"
        case .bluetoothHFP, .bluetoothLE: "wave.3.right"
        default: "mic"
        }
    }

    private func observe() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
                MainActor.assumeIsolated { self?.handle(type == .began ? .interrupted : .resumed) }
            },
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
                let previous = (note.userInfo?[AVAudioSessionRouteChangePreviousRouteKey] as? AVAudioSessionRouteDescription)?.inputs.first
                let lost = reason == .oldDeviceUnavailable && previous != nil && previous?.portType != .builtInMic ? previous?.portName : nil
                let isNew = reason == .newDeviceAvailable
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.refreshInputs()
                    if let lost { self.handle(.inputLost(name: lost)) }
                    // Volvió el elegido, o en automático se conectó uno nuevo: se usa solo.
                    let wanted = self.settings.inputID
                    if isNew, self.isRunning, wanted == nil || self.inputs.contains(where: { $0.id == wanted }) {
                        self.policy = MicrophonePolicy()
                        self.activate()
                    }
                }
            },
            // Si iOS reinicia su servicio de audio hay que abrir todo de nuevo.
            center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.activate() }
            },
        ]
    }
}

extension AudioSettings.Latency {
    /// Búfer del micrófono en segundos.
    var bufferDuration: TimeInterval {
        switch self {
        case .low: 0.005
        case .balanced: 0.01
        case .stable: 0.02
        }
    }

    var label: String {
        switch self {
        case .low: "Baja"
        case .balanced: "Equilibrada"
        case .stable: "Estable"
        }
    }
}
