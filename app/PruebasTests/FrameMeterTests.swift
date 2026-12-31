import XCTest
@testable import Pruebas

final class FrameMeterTests: XCTestCase {
    private func meter(times: [Double], width: Int = 504, height: Int = 896) -> FrameMeter {
        var meter = FrameMeter()
        for time in times { meter.add(time: time, width: width, height: height) }
        return meter
    }

    func testCurrentRateUsesTheLastFiveSeconds() {
        // 5 s a 30 fps y luego 5 s a 15 fps: el valor actual es 15, no la mezcla.
        let fast = (0..<150).map { Double($0) / 30 }
        let slow = (0..<75).map { 5 + Double($0) / 15 }
        XCTAssertEqual(meter(times: fast + slow).fps(now: 10), 15, accuracy: 0.3)
    }

    func testRateFallsToZeroWhenFramesStop() {
        XCTAssertEqual(meter(times: [0, 0.1, 0.2]).fps(now: 5.3), 0)
        XCTAssertEqual(FrameMeter().fps(now: 1), 0)
    }

    func testAverageCoversTheWholeRun() {
        let fast = (0..<150).map { Double($0) / 30 }
        let slow = (0...75).map { 5 + Double($0) / 15 }
        XCTAssertEqual(meter(times: fast + slow).averageFPS(now: 10), 22.5, accuracy: 0.1)
        XCTAssertEqual(meter(times: [3]).averageFPS(now: 3), 0)
    }

    func testAFrozenVideoLowersTheAverageAndShowsAsAGap() {
        // 10 s a 30 fps y luego 10 s sin un solo fotograma.
        let frozen = meter(times: (0...300).map { Double($0) / 30 })
        XCTAssertEqual(frozen.averageFPS(now: 20), 15, accuracy: 0.1)
        XCTAssertEqual(frozen.longestGap(now: 20), 10, accuracy: 0.01)
    }

    func testLongestGap() {
        XCTAssertEqual(meter(times: [0, 0.1, 2.1, 2.2]).longestGap(now: 2.3), 2, accuracy: 0.001)
        XCTAssertEqual(FrameMeter().longestGap(now: 50), 0)
    }

    func testReportsTheLatestSize() {
        var meter = meter(times: [0, 0.1])
        XCTAssertEqual(meter.size?.width, 504)
        meter.add(time: 0.2, width: 360, height: 640)
        XCTAssertEqual(meter.size?.width, 360)
        XCTAssertEqual(meter.size?.height, 640)
    }
}
