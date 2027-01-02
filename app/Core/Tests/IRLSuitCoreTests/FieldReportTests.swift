import Foundation
import XCTest
@testable import IRLSuitCore

/// Lo que el usuario encontró usando la app.
final class FieldReportTests: XCTestCase {
    func testAServerHiccupDoesNotTouchAHealthyBroadcast() {
        // OBS responde: da igual lo que diga el servidor que presenta a los equipos.
        XCTAssertEqual(LinkWatch.verdict(silence: 1, isPeerConnected: true, needsRestart: true, offline: 90, wasLive: true), .live)
        // OBS tarda en contestar, pero el video sigue saliendo.
        XCTAssertEqual(LinkWatch.verdict(silence: 12, isPeerConnected: true, needsRestart: false, offline: 0, wasLive: true), .live)
        XCTAssertEqual(LinkWatch.verdict(silence: 12, isPeerConnected: true, needsRestart: true, offline: 0, wasLive: true), .live)
    }

    func testARealCutStillRecovers() {
        XCTAssertEqual(LinkWatch.verdict(silence: 12, isPeerConnected: false, needsRestart: false, offline: 0, wasLive: true), .reconnecting)
        XCTAssertEqual(LinkWatch.verdict(silence: 12, isPeerConnected: false, needsRestart: true, offline: 0, wasLive: true), .restart)
        XCTAssertEqual(LinkWatch.verdict(silence: 22, isPeerConnected: true, needsRestart: false, offline: 0, wasLive: true), .reconnecting)
        XCTAssertEqual(LinkWatch.verdict(silence: 26, isPeerConnected: true, needsRestart: false, offline: 0, wasLive: true), .restart)
        XCTAssertEqual(LinkWatch.verdict(silence: nil, isPeerConnected: false, needsRestart: false, offline: 41, wasLive: false), .restart)
    }

    func testBeforeOBSOpens() {
        XCTAssertEqual(LinkWatch.verdict(silence: nil, isPeerConnected: false, needsRestart: false, offline: 3, wasLive: false), .waiting)
        XCTAssertEqual(LinkWatch.verdict(silence: nil, isPeerConnected: false, needsRestart: true, offline: 0, wasLive: false), .restart)
        XCTAssertEqual(LinkWatch.verdict(silence: nil, isPeerConnected: false, needsRestart: false, offline: 0, wasLive: true), .reconnecting)
    }

    func testZoomStartsAndStopsGently() {
        var spring = ZoomSpring(1)
        var values = [1.0], steps = 0
        while spring.value != 4, steps < 400 { spring.step(to: 4, seconds: 1.0 / 60); values.append(spring.value); steps += 1 }
        XCTAssertEqual(spring.value, 4)
        XCTAssertGreaterThan(steps, 50) // más de 0,8 s
        XCTAssertLessThan(steps, 130) // menos de 2,2 s
        // Arranca despacio, toma velocidad y frena: el tramo más rápido está en medio, no al principio.
        let speeds = zip(values.dropFirst(), values).map { log2($0) - log2($1) }
        XCTAssertLessThan(speeds[0], speeds.max()! / 4)
        XCTAssertGreaterThan(speeds.firstIndex(of: speeds.max()!)!, 5)
        for pair in zip(values.dropFirst(), values) { XCTAssertGreaterThanOrEqual(pair.0, pair.1) } // sin rebote
    }

    func testZoomChangesItsMindWithoutAJump() {
        var spring = ZoomSpring(1)
        for _ in 0..<20 { spring.step(to: 8, seconds: 1.0 / 60) }
        let before = spring.value
        spring.step(to: 1, seconds: 1.0 / 60)
        XCTAssertEqual(log2(spring.value), log2(before), accuracy: 0.12)
        for _ in 0..<400 { spring.step(to: 1, seconds: 1.0 / 60) }
        XCTAssertEqual(spring.value, 1)
    }

    func testLevel() {
        func tilt(_ degrees: Double, z: Double = 0) -> Level? { // teléfono de pie, girado
            let a = degrees * .pi / 180
            return Level(x: sin(a), y: -cos(a), z: z)
        }
        XCTAssertEqual(tilt(0)!.degrees, 0, accuracy: 0.01)
        XCTAssertTrue(tilt(0.4)!.isLevel)
        XCTAssertFalse(tilt(3)!.isLevel)
        XCTAssertEqual(tilt(5)!.degrees, 5, accuracy: 0.01)
        XCTAssertEqual(tilt(-5)!.degrees, -5, accuracy: 0.01)
        XCTAssertEqual(tilt(93)!.degrees, 3, accuracy: 0.01) // en horizontal
        XCTAssertEqual(tilt(-88)!.degrees, 2, accuracy: 0.01)
        XCTAssertNil(tilt(25)) // muy inclinado: no estorba
        XCTAssertNil(Level(x: 0.05, y: -0.05, z: -0.99)) // mirando al suelo
    }

    func testBatteryForecast() {
        XCTAssertNil(BatteryForecast.drain(from: 0.9, to: 0.89, seconds: 300)) // muy poco tiempo
        XCTAssertNil(BatteryForecast.drain(from: 0.5, to: 0.6, seconds: 3600)) // estuvo cargando
        XCTAssertEqual(BatteryForecast.drain(from: 0.9, to: 0.7, seconds: 3600)!, 0.2, accuracy: 0.0001)
        XCTAssertEqual(BatteryForecast.hours(level: 0.6, drain: 0.2)!, 3, accuracy: 0.0001)
        XCTAssertNil(BatteryForecast.hours(level: 0.6, drain: nil))
        XCTAssertEqual(BatteryForecast.text(hours: 3.34), "3 h 20 min")
        XCTAssertEqual(BatteryForecast.text(hours: 0.4), "24 min")
        XCTAssertEqual(BatteryForecast.text(hours: 2), "2 h")
        XCTAssertEqual(BatteryForecast.average(nil, 0.2), 0.2)
        XCTAssertEqual(BatteryForecast.average(0.1, 0.2), 0.15, accuracy: 0.0001)
    }

    func testGuidesSurviveSavingAndOldFiles() throws {
        var session = Session(name: "Calle")
        session.guides = Guides(grid: .thirds, showsLevel: true, showsInfo: true)
        let data = try JSONEncoder().encode(session)
        XCTAssertEqual(try JSONDecoder().decode(Session.self, from: data).guides, session.guides)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["guides"] = ["grid": "espiral", "showsLevel": true]
        XCTAssertEqual(try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: json)).guides, Guides(showsLevel: true))
        json["guides"] = nil
        XCTAssertEqual(try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: json)).guides, Guides())
    }

    func testGuidesFollowTheImageNotTheScreen() {
        XCTAssertEqual(Guides.imageFrame(aspect: 16.0 / 9, in: CGSize(width: 1600, height: 1000)), CGRect(x: 0, y: 50, width: 1600, height: 900))
        XCTAssertEqual(Guides.imageFrame(aspect: 9.0 / 16, in: CGSize(width: 1600, height: 1600)), CGRect(x: 350, y: 0, width: 900, height: 1600))
    }
}
