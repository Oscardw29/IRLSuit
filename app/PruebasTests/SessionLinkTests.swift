import Foundation
import XCTest
@testable import Pruebas

final class SessionLinkTests: XCTestCase {
    private let base = URL(string: "https://example.test/fuente/")!

    func testRandomFollowsTheFormatTheWebPageExpects() {
        let link = SessionLink.random()
        XCTAssertNotNil(link.room.range(of: "^[a-z0-9]{16}$", options: .regularExpression))
        XCTAssertNotNil(link.stream.range(of: "^[a-z0-9]{16}$", options: .regularExpression))
        XCTAssertNotNil(link.key.range(of: "^[A-Za-z0-9]{32}$", options: .regularExpression))
        XCTAssertNotEqual(link, SessionLink.random())
    }

    func testURLKeepsSecretsInTheFragment() {
        let link = SessionLink(room: "a1b2c3d4e5f6g7h8", stream: "h8g7f6e5d4c3b2a1", key: String(repeating: "k", count: 32))
        XCTAssertEqual(link.url(base: base).absoluteString,
                       "https://example.test/fuente/#v=1&r=a1b2c3d4e5f6g7h8&s=h8g7f6e5d4c3b2a1&k=\(link.key)")
    }

    func testDiagnosticsGoFirstSoATruncatedLinkStillExplainsItself() {
        let link = SessionLink.random()
        let url = link.url(base: base, diagnostics: true)
        XCTAssertTrue(url.absoluteString.hasPrefix("https://example.test/fuente/#v=1&diag=1&r="))
        XCTAssertEqual(SessionLink(url: url), link)
    }

    func testRoundTrip() {
        let link = SessionLink.random()
        XCTAssertEqual(SessionLink(url: link.url(base: base)), link)
    }

    func testRejectsIncompleteLinks() {
        for bad in ["https://example.test/fuente/",
                    "https://example.test/fuente/#v=1&r=a1b2c3d4e5f6g7h8&s=h8g7f6e5d4c3b2a1",
                    "https://example.test/fuente/#v=2&r=a1b2c3d4e5f6g7h8&s=h8g7f6e5d4c3b2a1&k=\(String(repeating: "k", count: 32))"] {
            XCTAssertNil(SessionLink(url: URL(string: bad)!), bad)
        }
    }
}
