import Foundation
import XCTest
@testable import IRLSuitCore

final class SessionStoreTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    func testSavesAndReadsBackMostRecentFirst() async throws {
        let store = SessionStore(directory: folder)
        var old = Session(name: "Calle"); old.lastUsed = Date(timeIntervalSince1970: 100)
        var new = Session(name: "Bici"); new.lastUsed = Date(timeIntervalSince1970: 200)
        new.video.resolution = .p2160
        new.cameraSettings["back"] = CameraSettings(zoom: 2, iso: 400)
        try await store.save(old); try await store.save(new)
        let read = await SessionStore(directory: folder).all()
        XCTAssertEqual(read, [new, old])
    }

    func testDefaults() {
        let session = Session(name: "x")
        XCTAssertEqual(session.video, VideoSettings(resolution: .p1080, fps: 30, maxKbps: nil, priority: .smooth, stabilization: true))
        XCTAssertEqual(session.fadeMilliseconds, 500)
        XCTAssertFalse(session.lockAspect)
        XCTAssertEqual(session.audio.latency, .balanced)
        XCTAssertNotNil(session.link.room.range(of: "^[a-z0-9]{16}$", options: .regularExpression))
    }

    func testDuplicateGetsItsOwnIdentityAndLink() async throws {
        let store = SessionStore(directory: folder)
        let original = Session(name: "Calle")
        try await store.save(original)
        let copy = try await store.duplicate(original)
        XCTAssertEqual(copy.name, "Calle 2")
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertNotEqual(copy.link, original.link)
        let again = try await store.duplicate(copy)
        XCTAssertEqual(again.name, "Calle 3")
        let count = await store.all().count
        XCTAssertEqual(count, 3)
    }

    func testDamagedOrFutureFilesAreSkippedButKept() async throws {
        let store = SessionStore(directory: folder)
        try await store.save(Session(name: "Buena"))
        let damaged = folder.appendingPathComponent("rota.json")
        let future = folder.appendingPathComponent("futura.json")
        try Data("{".utf8).write(to: damaged)
        try Data(#"{"version":99,"session":{}}"#.utf8).write(to: future)
        let names = await store.all().map(\.name)
        XCTAssertEqual(names, ["Buena"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: damaged.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: future.path))
    }

    func testMissingFieldsTakeTheirDefault() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Vieja","link":{"room":"a1b2c3d4e5f6g7h8","stream":"h8g7f6e5d4c3b2a1"},"video":{"fps":60}}"#
        let session = try JSONDecoder().decode(Session.self, from: Data(json.utf8))
        XCTAssertEqual(session.video.fps, 60)
        XCTAssertEqual(session.video.resolution, .p1080)
        XCTAssertEqual(session.audio, AudioSettings())
    }

    func testDeleteRemovesOnlyThatSession() async throws {
        let store = SessionStore(directory: folder)
        let a = Session(name: "A"), b = Session(name: "B")
        try await store.save(a); try await store.save(b)
        try await store.delete(a.id)
        let names = await store.all().map(\.name)
        XCTAssertEqual(names, ["B"])
    }
}
