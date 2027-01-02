import Foundation

/// Una página web que se ve dentro de la app: el chat, las alertas o cualquier panel de OBS.
public struct Panel: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    /// Puede llevar claves de acceso: nunca se escribe en registros.
    public var url: String
    /// Tamaño del contenido, de 0,5 a 2.
    public var zoom: Double

    public init(id: UUID = UUID(), name: String, url: String = "", zoom: Double = 1) {
        self.id = id
        self.name = name
        self.url = url
        self.zoom = zoom
    }
}

public enum PanelLink {
    /// Completa un enlace pegado a mano. `nil` si no es una página web.
    public static func normalize(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = text.contains("://") ? text : "https://" + text
        guard !text.isEmpty, let url = URL(string: full), let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host(), host.contains(".") || host == "localhost" else { return nil }
        return url
    }
}

extension Session {
    /// Paneles que se abren como pestañas. Con el chat sobre la cámara, el chat no es una de ellas.
    public var tabs: [Panel] { isChatTransparent ? Array(panels.dropFirst()) : panels }
}
