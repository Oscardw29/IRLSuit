/// Decide si la transmisión está viva, a partir de lo que responde OBS y no de lo que diga el servidor de presentación.
public enum LinkWatch {
    public enum Verdict: Equatable, Sendable { case waiting, live, reconnecting, restart }

    /// - Parameters:
    ///   - silence: segundos desde la última respuesta de OBS; `nil` si nunca respondió en esta conexión.
    ///   - isPeerConnected: el camino directo con OBS sigue abierto.
    ///   - needsRestart: el servidor ya no nos reconoce. Solo importa cuando OBS deja de recibir.
    ///   - offline: segundos sin servidor.
    public static func verdict(silence: Double?, isPeerConnected: Bool, needsRestart: Bool, offline: Double, wasLive: Bool) -> Verdict {
        if let silence, silence < 8 || (isPeerConnected && silence < 20) { return .live }
        if needsRestart || offline > 40 || (silence ?? 0) > 25 { return .restart }
        return wasLive || silence != nil ? .reconnecting : .waiting
    }
}
