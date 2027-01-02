import Foundation
import XCTest
@testable import IRLSuitCore

final class DesignTests: XCTestCase {
    func testAirTimeSeparatesTheSeconds() {
        XCTAssertEqual(AirTime(5049).main, "1:24")
        XCTAssertEqual(AirTime(5049).seconds, ":09")
        XCTAssertEqual(AirTime(754.9).text, "12:34")
        XCTAssertEqual(AirTime(5).text, "0:05")
        XCTAssertEqual(AirTime(36000).text, "10:00:00")
        XCTAssertEqual(AirTime(-3).text, "0:00")
    }

    func testOldSessionsHaveNoDuration() throws {
        var session = Session(name: "Calle")
        session.lastDuration = 61
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(session)) as? [String: Any])
        XCTAssertEqual(try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session)).lastDuration, 61)
        json["lastDuration"] = nil
        XCTAssertNil(try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: json)).lastDuration)
    }

    func testDialPutsTheChosenItemOnTheMark() {
        let dial = DialLayout(size: CGSize(width: 440, height: 956))
        let chosen = dial.point(offset: 0)
        XCTAssertEqual(chosen.y, 478, accuracy: 0.01)
        // El elegido es el que más sobresale; los demás siguen el arco, simétricos.
        XCTAssertLessThan(chosen.x, dial.point(offset: 1).x)
        XCTAssertEqual(dial.point(offset: 1).x, dial.point(offset: -1).x, accuracy: 0.01)
        XCTAssertGreaterThan(dial.point(offset: 1).y - chosen.y, 60)
        XCTAssertGreaterThan(dial.opacity(offset: 0), dial.opacity(offset: 1))
        XCTAssertEqual(dial.opacity(offset: 9), 0)
    }

    func testDialShowsNeighboursInLandscape() {
        let dial = DialLayout(size: CGSize(width: 956, height: 440))
        XCTAssertGreaterThan(dial.point(offset: -2).y, 0)
        XCTAssertLessThan(dial.point(offset: 2).y, 440)
    }

    func testDialSettlesOnAnExistingItem() {
        XCTAssertEqual(DialLayout.settle(1.4, count: 5), 1)
        XCTAssertEqual(DialLayout.settle(1.6, count: 5), 2)
        XCTAssertEqual(DialLayout.settle(-3, count: 5), 0)
        XCTAssertEqual(DialLayout.settle(40, count: 5), 4)
        XCTAssertEqual(DialLayout.settle(2, count: 0), 0)
    }
}
