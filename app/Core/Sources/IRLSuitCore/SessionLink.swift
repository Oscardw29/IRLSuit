import Foundation

public struct LinkIDs: Equatable, Sendable, Codable {
    public let room: String
    public let stream: String

    public init(room: String, stream: String) { self.room = room; self.stream = stream }

    public static func random() -> LinkIDs { LinkIDs(room: .random(16, from: .ids), stream: .random(16, from: .ids)) }
}

/// Lo que comparten el teléfono y la página de OBS. Mismo formato que `web/common/link.js`.
public struct SessionLink: Equatable, Sendable {
    public let ids: LinkIDs
    public let key: String

    public init(ids: LinkIDs, key: String) { self.ids = ids; self.key = key }

    public static func randomKey() -> String { .random(32, from: .ids + "ABCDEFGHIJKLMNOPQRSTUVWXYZ") }

    /// Todo va en el fragmento (#), que el navegador no envía al servidor web.
    public func url(base: URL, fadeMilliseconds: Int, diagnostics: Bool = false) -> URL {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.fragment = "v=1\(diagnostics ? "&diag=1" : "")&f=\(fadeMilliseconds)&r=\(ids.room)&s=\(ids.stream)&k=\(key)"
        return components.url!
    }
}

private extension String {
    // Minúsculas y números: el SDK de VDO.Ninja reemplaza los demás caracteres.
    static let ids = "abcdefghijklmnopqrstuvwxyz0123456789"

    static func random(_ count: Int, from alphabet: String) -> String {
        String((0..<count).map { _ in alphabet.randomElement()! })
    }
}
