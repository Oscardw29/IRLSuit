/// Mensajes del teléfono a la página de OBS. Los interpreta `web/common/receiver.js`.
public enum PeerMessage: Equatable, Sendable, Encodable {
    case video(on: Bool)
    case bye
    case ping(t: Double)
    /// Espera que OBS deja para aguantar cortes de la red.
    case buffer(milliseconds: Int)

    private enum Keys: String, CodingKey { case v, type, on, t, ms }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(1, forKey: .v)
        switch self {
        case .video(let on):
            try c.encode("video", forKey: .type)
            try c.encode(on, forKey: .on)
        case .bye:
            try c.encode("bye", forKey: .type)
        case .ping(let t):
            try c.encode("ping", forKey: .type)
            try c.encode(t, forKey: .t)
        case .buffer(let milliseconds):
            try c.encode("buffer", forKey: .type)
            try c.encode(milliseconds, forKey: .ms)
        }
    }
}
