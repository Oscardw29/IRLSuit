/// Decide qué hacer cuando iOS da o quita el micrófono durante una transmisión.
public struct MicrophonePolicy: Equatable, Sendable {
    public enum Event: Equatable, Sendable { case activated, interrupted, resumed, failed, denied, inputLost(name: String) }
    public enum Action: Equatable, Sendable { case none, activate, retryLater, useBuiltIn }
    public enum Status: Equatable, Sendable { case off, working, busy, denied, replaced(lost: String) }

    public private(set) var status = Status.off

    public init() {}

    public mutating func handle(_ event: Event) -> Action {
        // Sin permiso, insistir no sirve: solo el usuario puede darlo en Ajustes.
        if status == .denied, event != .activated { return .none }
        switch event {
        case .activated:
            if case .replaced = status {} else { status = .working }
            return .none
        case .resumed:
            return .activate
        case .interrupted, .failed:
            // iOS no siempre avisa de que terminó la llamada: se insiste hasta recuperarlo.
            status = .busy
            return .retryLater
        case .denied:
            status = .denied
            return .none
        case .inputLost(let name):
            status = .replaced(lost: name)
            return .useBuiltIn
        }
    }
}
