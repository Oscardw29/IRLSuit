/// Mensajes del teléfono a la página de OBS. Los interpreta `web/common/receiver.js`.
public enum PeerMessage: Equatable, Sendable, Encodable {
    case video(on: Bool)
    case bye
    case ping(t: Double)

    private enum Keys: String, CodingKey { case v, type, on, t }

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
        }
    }
}
