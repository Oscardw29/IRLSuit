import Foundation
import IRLSuitCore
import Observation

@MainActor @Observable
final class SessionLibrary {
    private(set) var sessions: [Session] = []
    private(set) var isLoaded = false
    var error: String?

    @ObservationIgnored private let store = SessionStore(directory: .applicationSupportDirectory.appending(path: "Sesiones"))

    func load() async {
        sessions = await store.all()
        isLoaded = true
    }

    func create(name: String) async -> Session? {
        var session = Session(name: name)
        (session.cameras.a, session.cameras.b) = CameraCatalog.defaultPair
        session.lastUsed = .now
        await attempt { try await self.store.save(session) }
        return sessions.first { $0.id == session.id }
    }

    func save(_ session: Session) {
        if let index = sessions.firstIndex(where: { $0.id == session.id }) { sessions[index] = session }
        sessions.sort { $0.lastUsed > $1.lastUsed }
        Task { await attempt(reload: false) { try await self.store.save(session) } }
    }

    func rename(_ session: Session, to name: String) async {
        var session = session
        session.name = name
        await attempt { try await self.store.save(session) }
    }

    func duplicate(_ session: Session) async { await attempt { _ = try await self.store.duplicate(session) } }

    func delete(_ session: Session) async {
        await attempt { try await self.store.delete(session.id) }
        KeychainStore.delete(for: session.id)
        Covers.delete(session.id)
    }

    private func attempt(reload: Bool = true, _ work: () async throws -> Void) async {
        do { try await work() } catch { self.error = error.localizedDescription }
        if reload { await load() }
    }
}
