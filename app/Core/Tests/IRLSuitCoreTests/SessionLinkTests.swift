import Foundation
import XCTest
@testable import IRLSuitCore

final class SessionLinkTests: XCTestCase {
    private let base = URL(string: "https://example.test/fuente/")!
    private let ids = LinkIDs(room: "a1b2c3d4e5f6g7h8", stream: "h8g7f6e5d4c3b2a1")
    private let key = String(repeating: "k", count: 32)

    func testURL() {
        let link = SessionLink(ids: ids, key: key)
        XCTAssertEqual(link.url(base: base, fadeMilliseconds: 500).absoluteString,
                       "https://example.test/fuente/#v=1&f=500&r=\(ids.room)&s=\(ids.stream)&k=\(key)")
        XCTAssertTrue(link.url(base: base, fadeMilliseconds: 0, diagnostics: true).absoluteString
            .hasPrefix("https://example.test/fuente/#v=1&diag=1&f=0&r="))
    }

    func testRandomValuesMatchThePageFormat() {
        XCTAssertNotNil(LinkIDs.random().stream.range(of: "^[a-z0-9]{16}$", options: .regularExpression))
        XCTAssertNotNil(SessionLink.randomKey().range(of: "^[A-Za-z0-9]{32}$", options: .regularExpression))
        XCTAssertNotEqual(SessionLink.randomKey(), SessionLink.randomKey())
    }
}
