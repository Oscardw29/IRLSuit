/// Decide qué hacer cuando iOS da o quita el micrófono durante una transmisión.
public struct MicrophonePolicy: Equatable, Sendable {
    public enum Event: Equatable, Sendable {
        case activated, interrupted, resumed, failed, denied, inputLost(name: String)
        case callStarted, callEnded
        /// El micrófono está abierto, pero solo entrega silencio absoluto.
        case silent
    }
    public enum Action: Equatable, Sendable { case none, activate, retryLater, useBuiltIn, reopen }
    public enum Status: Equatable, Sendable { case off, working, busy, denied, replaced(lost: String) }

    public private(set) var status = Status.off
    public private(set) var isInCall = false

    public init() {}

    /// Empieza de cero sin olvidar que hay una llamada.
    public mutating func reset() { if !isInCall { status = .off } }

    public mutating func handle(_ event: Event) -> Action {
        if event == .callStarted { isInCall = true }
        if event == .callEnded { isInCall = false }
        // Sin permiso, insistir no sirve: solo el usuario puede darlo en Ajustes.
        if status == .denied, event != .activated { return .none }
        // En una llamada iOS puede decir que sí y entregar solo silencio: se espera a que termine.
        if isInCall, event != .denied {
            status = .busy
            return .none
        }
        switch event {
        case .activated:
            if case .replaced = status {} else { status = .working }
            return .none
        case .resumed, .callStarted:
            return .activate
        case .interrupted, .failed:
            // iOS no siempre avisa de que terminó la interrupción: se insiste hasta recuperarlo.
            status = .busy
            return .retryLater
        case .callEnded, .silent:
            return .reopen
        case .denied:
            status = .denied
            return .none
        case .inputLost(let name):
            status = .replaced(lost: name)
            return .useBuiltIn
        }
    }
}

/// Cuándo volver a abrir un micrófono que no da sonido: pronto al principio y cada vez menos después,
/// por si el silencio es real, como el de un micrófono inalámbrico apagado.
public struct SilenceWatch: Sendable {
    private var due = 3.0

    public init() {}

    /// - Parameter silence: segundos seguidos sin sonido.
    public mutating func isDue(silence: Double) -> Bool {
        if silence < 1 { due = 3 }
        guard silence >= due else { return false }
        due *= 2.5
        return true
    }
}
