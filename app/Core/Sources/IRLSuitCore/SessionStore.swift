import Foundation

/// Guarda cada sesión en su propio archivo JSON.
public actor SessionStore {
    private struct Envelope: Codable { var version: Int; var session: Session }
    private struct Header: Decodable { var version: Int }

    private static let version = 1
    private let directory: URL

    public init(directory: URL) { self.directory = directory }

    /// La más reciente primero. Un archivo dañado o de una versión futura se omite, sin borrarlo.
    public func all() -> [Session] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }
            .compactMap { file -> Session? in
                guard let data = try? Data(contentsOf: file),
                      let header = try? JSONDecoder().decode(Header.self, from: data), header.version <= Self.version
                else { return nil }
                return try? JSONDecoder().decode(Envelope.self, from: data).session
            }
            .sorted { $0.lastUsed > $1.lastUsed }
    }

    public func save(_ session: Session) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(Envelope(version: Self.version, session: session))
        try data.write(to: file(session.id), options: .atomic)
    }

    public func delete(_ id: UUID) throws { try FileManager.default.removeItem(at: file(id)) }

    /// Copia la configuración con nombre, identidad y enlace nuevos.
    public func duplicate(_ session: Session) throws -> Session {
        var copy = session
        copy.id = UUID()
        copy.link = .random()
        let names = Set(all().map(\.name))
        let base = session.name.replacing(#/\s\d+$/#, with: "")
        copy.name = (2...).lazy.map { "\(base) \($0)" }.first { !names.contains($0) }!
        try save(copy)
        return copy
    }

    private func file(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString).json") }
}
