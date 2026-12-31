import Foundation

/// Lo que comparten el teléfono y la página de OBS para encontrarse.
/// Mismo formato que `web/common/link.js`.
struct SessionLink: Equatable {
    let room: String
    let stream: String
    let key: String

    static func random() -> SessionLink {
        // Minúsculas y números: el SDK de VDO.Ninja reemplaza los demás caracteres.
        let ids = "abcdefghijklmnopqrstuvwxyz0123456789"
        let keys = ids + "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        func pick(_ count: Int, from alphabet: String) -> String {
            String((0..<count).map { _ in alphabet.randomElement()! })
        }
        return SessionLink(room: pick(16, from: ids), stream: pick(16, from: ids), key: pick(32, from: keys))
    }

    /// Todo va en el fragmento (#), que el navegador no envía al servidor web.
    /// `diagnostics` va al principio: si el enlace se corta al copiarlo, la página aún puede avisar.
    func url(base: URL, diagnostics: Bool = false) -> URL {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        components.fragment = "v=1\(diagnostics ? "&diag=1" : "")&r=\(room)&s=\(stream)&k=\(key)"
        return components.url!
    }
}

extension SessionLink {
    init?(url: URL) {
        var query = URLComponents()
        query.query = url.fragment
        let values = Dictionary(query.queryItems?.map { ($0.name, $0.value ?? "") } ?? [], uniquingKeysWith: { first, _ in first })
        guard values["v"] == "1", let room = values["r"], let stream = values["s"], let key = values["k"],
              room.count == 16, stream.count == 16, key.count == 32 else { return nil }
        self.init(room: room, stream: stream, key: key)
    }
}
