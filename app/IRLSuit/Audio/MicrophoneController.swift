import AVFoundation
import IRLSuitCore
import Observation
import WebRTC

/// Abre el micrófono, lo recupera tras una llamada y avisa de lo que pasa.
@MainActor @Observable
final class MicrophoneController {
    private(set) var status = MicrophonePolicy.Status.off
    private(set) var inputName = ""

    @ObservationIgnored private var policy = MicrophonePolicy()
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var activations = 0
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    func start() async {
        guard !isRunning else { return }
        isRunning = true
        policy = MicrophonePolicy()
        observe()
        guard await AVAudioApplication.requestRecordPermission() else { return handle(.denied) }
        guard isRunning else { return }
        activate()
    }

    func stop() {
        isRunning = false
        retry?.cancel()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        for _ in 0..<activations { try? session.setActive(false) }
        session.unlockForConfiguration()
        activations = 0
        status = .off
    }

    private func handle(_ event: MicrophonePolicy.Event) {
        let action = policy.handle(event)
        status = policy.status
        switch action {
        case .none: break
        case .activate: activate()
        case .useBuiltIn:
            let audio = AVAudioSession.sharedInstance()
            try? audio.setPreferredInput(audio.availableInputs?.first { $0.portType == .builtInMic })
        case .retryLater:
            retry?.cancel()
            retry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled, self?.isRunning == true { self?.activate() }
            }
        }
    }

    private func activate() {
        let configuration = RTCAudioSessionConfiguration.webRTC()
        configuration.category = AVAudioSession.Category.playAndRecord.rawValue
        configuration.mode = AVAudioSession.Mode.videoChat.rawValue
        configuration.categoryOptions = [.defaultToSpeaker]
        RTCAudioSessionConfiguration.setWebRTC(configuration)
        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        defer { session.unlockForConfiguration() }
        do {
            try session.setConfiguration(configuration, active: true)
            activations += 1
            session.isAudioEnabled = true
            inputName = AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName ?? ""
            handle(.activated)
        } catch {
            handle(.failed)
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
                let lost = reason == .oldDeviceUnavailable && previous?.portType != .builtInMic ? previous?.portName : nil
                MainActor.assumeIsolated {
                    self?.inputName = AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName ?? ""
                    if let lost { self?.handle(.inputLost(name: lost)) }
                }
            },
        ]
    }
}
