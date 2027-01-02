import Foundation
import XCTest
@testable import IRLSuitCore

final class PanelTests: XCTestCase {
    func testOldSessionsGetTheChatPanel() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(Session(name: "Calle"))) as? [String: Any])
        for key in ["panels", "splitRatio", "chatSpot", "isChatTransparent"] { json[key] = nil }
        let old = try JSONDecoder().decode(Session.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.panels.map(\.name), ["Chat"])
        XCTAssertEqual(old.panels[0].url, "")
        XCTAssertEqual(old.splitRatio, 0.5)
        XCTAssertFalse(old.isChatTransparent)
    }

    func testPanelsSurviveSavingAndDuplicating() async throws {
        let store = SessionStore(directory: .temporaryDirectory.appending(path: UUID().uuidString))
        var session = Session(name: "Calle")
        session.panels[0].url = "https://ejemplo.test/chat"
        session.panels.append(Panel(name: "Alertas", url: "https://ejemplo.test/alertas"))
        session.isChatTransparent = true
        try await store.save(session)
        let loaded = await store.all()
        XCTAssertEqual(loaded.first, session)
        let copy = try await store.duplicate(session)
        XCTAssertEqual(copy.panels, session.panels)
    }

    func testTabsLeaveTheChatOutWhenItGoesOverTheCamera() {
        var session = Session(name: "Calle")
        session.panels.append(Panel(name: "Alertas"))
        XCTAssertEqual(session.tabs.map(\.name), ["Chat", "Alertas"])
        session.isChatTransparent = true
        XCTAssertEqual(session.tabs.map(\.name), ["Alertas"])
    }

    func testLinks() {
        XCTAssertEqual(PanelLink.normalize("  twitch.tv/popout/x/chat?popout= ")?.absoluteString, "https://twitch.tv/popout/x/chat?popout=")
        XCTAssertEqual(PanelLink.normalize("https://a.test/w#k=1")?.absoluteString, "https://a.test/w#k=1")
        XCTAssertEqual(PanelLink.normalize("http://192.168.1.5:8080/panel")?.absoluteString, "http://192.168.1.5:8080/panel")
        for bad in ["", "   ", "hola", "javascript:alert(1)", "file:///etc/passwd", "https://"] { XCTAssertNil(PanelLink.normalize(bad), bad) }
    }

    func testSplitGoesLeftInLandscapeAndBelowInPortrait() {
        let wide = SplitLayout(size: CGSize(width: 900, height: 400), ratio: 0.4)
        XCTAssertEqual(wide.panel, CGRect(x: 0, y: 0, width: 360, height: 400))
        XCTAssertEqual(wide.viewer, CGRect(x: 360, y: 0, width: 540, height: 400))
        let tall = SplitLayout(size: CGSize(width: 400, height: 900), ratio: 0.5)
        XCTAssertEqual(tall.viewer, CGRect(x: 0, y: 0, width: 400, height: 450))
        XCTAssertEqual(tall.panel, CGRect(x: 0, y: 450, width: 400, height: 450))
    }

    func testDividerStaysUsable() {
        let tall = CGSize(width: 400, height: 900), wide = CGSize(width: 900, height: 400)
        XCTAssertEqual(SplitLayout.ratio(at: CGPoint(x: 0, y: 450), in: tall), 0.5)
        XCTAssertEqual(SplitLayout.ratio(at: CGPoint(x: 0, y: 5), in: tall), 0.68)
        XCTAssertEqual(SplitLayout.ratio(at: CGPoint(x: 0, y: 899), in: tall), 0.3)
        XCTAssertEqual(SplitLayout.ratio(at: CGPoint(x: 360, y: 0), in: wide), 0.4)
        // En horizontal la cámara conserva sitio para sus cinco botones.
        XCTAssertEqual(SplitLayout.ratio(at: CGPoint(x: 890, y: 0), in: wide), 0.6)
        XCTAssertEqual(SplitLayout(size: tall, ratio: 9).panel.height, 612, accuracy: 0.01)
    }

    func testCircleSticksToTheNearestEdge() {
        let area = CGRect(x: 0, y: 100, width: 400, height: 500)
        let left = FloatingSpot.settle(CGPoint(x: 120, y: 350), in: area)
        XCTAssertFalse(left.isRight)
        XCTAssertEqual(left.height, 0.5, accuracy: 0.001)
        XCTAssertEqual(FloatingSpot.settle(CGPoint(x: 390, y: 9999), in: area), FloatingSpot(isRight: true, height: 1))
        XCTAssertEqual(left.center(in: area).x, 43) // 14 de margen + 29 de radio
        XCTAssertEqual(FloatingSpot(isRight: true, height: 0).center(in: area), CGPoint(x: 357, y: 129))
    }

    func testCircleStepsAsideForTheBubble() {
        let area = CGRect(x: 0, y: 100, width: 400, height: 700), bubble = CGRect(x: 14, y: 330, width: 372, height: 350)
        let spot = FloatingSpot(isRight: true, height: 0.5)
        XCTAssertEqual(spot.center(in: area, avoiding: bubble).y, 293) // 330 − 8 − 29
        XCTAssertEqual(FloatingSpot(isRight: true, height: 0).center(in: area, avoiding: bubble).y, 129)
        // En horizontal el globo está a la izquierda: el círculo pasa a la derecha.
        let wide = CGRect(x: 60, y: 60, width: 800, height: 260), side = CGRect(x: 60, y: 66, width: 330, height: 300)
        XCTAssertEqual(FloatingSpot(isRight: false, height: 0.5).center(in: wide, avoiding: side).x, 817)
    }

    func testFanOpensTowardsTheScreen() {
        let size = CGSize(width: 400, height: 870)
        let right = FanLayout(center: CGPoint(x: 357, y: 400), size: size, count: 3)
        XCTAssertEqual(right.points.count, 3)
        for point in right.points { XCTAssertEqual(hypot(point.x - 357, point.y - 400), 104, accuracy: 0.01); XCTAssertLessThan(point.x, 357) }
        let left = FanLayout(center: CGPoint(x: 43, y: 400), size: size, count: 3)
        for point in left.points { XCTAssertGreaterThan(point.x, 43) }
        // Cerca del borde de arriba o de abajo, o con muchas pestañas, ninguna se sale.
        for y in [129.0, 400, 740] { for count in 1...6 {
            for point in FanLayout(center: CGPoint(x: 357, y: y), size: size, count: count).points {
                XCTAssertGreaterThan(point.y, 27); XCTAssertLessThan(point.y, 843); XCTAssertGreaterThan(point.x, 27)
            }
        } }
        XCTAssertEqual(right.index(at: right.points[1]), 1)
        XCTAssertNil(right.index(at: CGPoint(x: 357, y: 400)))
    }

    func testFanItemsNeverOverlap() {
        for size in [CGSize(width: 402, height: 874), CGSize(width: 874, height: 402)] {
            for y in stride(from: 90.0, through: size.height - 60, by: 40) { for count in 2...6 {
                let fan = FanLayout(center: CGPoint(x: size.width - 43, y: y), size: size, count: count)
                for (a, b) in zip(fan.points, fan.points.dropFirst()) { XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y), 54, "\(size) \(y) \(count)") }
                for (index, point) in fan.points.enumerated() {
                    XCTAssertEqual(fan.index(at: point), index)
                    XCTAssertGreaterThan(point.x, 27)
                    XCTAssertGreaterThan(point.y, 27); XCTAssertLessThan(point.y, size.height - 27)
                }
            } }
        }
    }

    func testStripPicksByFingerPosition() {
        XCTAssertEqual(TabStrip.index(x: 200, center: 200, itemWidth: 80, count: 3), 1)
        XCTAssertEqual(TabStrip.index(x: 130, center: 200, itemWidth: 80, count: 3), 0)
        XCTAssertEqual(TabStrip.index(x: 999, center: 200, itemWidth: 80, count: 3), 2)
        XCTAssertNil(TabStrip.index(x: 200, center: 200, itemWidth: 80, count: 0))
    }

    func testPressTellsTapDragAndHoldApart() {
        var tap = Press(); tap.begin(); XCTAssertFalse(tap.move(distance: 4)); XCTAssertEqual(tap.end(), .tap)
        var drag = Press(); drag.begin(); XCTAssertTrue(drag.move(distance: 12)); XCTAssertFalse(drag.move(distance: 30))
        XCTAssertFalse(drag.holdElapsed()); XCTAssertEqual(drag.end(), .drag)
        var hold = Press(); hold.begin(); XCTAssertTrue(hold.holdElapsed()); XCTAssertFalse(hold.move(distance: 80)); XCTAssertEqual(hold.end(), .hold)
        XCTAssertEqual(hold.end(), .none)
    }

    func testZoomDragDoublesEvery95Points() {
        XCTAssertEqual(ZoomDrag.value(from: 1, translation: 95, range: 0.5...15), 2, accuracy: 0.001)
        XCTAssertEqual(ZoomDrag.value(from: 2, translation: -95, range: 0.5...15), 1, accuracy: 0.001)
        XCTAssertEqual(ZoomDrag.value(from: 1, translation: 9999, range: 0.5...15), 15)
        XCTAssertEqual(ZoomDrag.value(from: 1, translation: -9999, range: 1...1), 1)
        // Se acerca poco a poco y termina justo en el valor.
        var zoom = 1.0, steps = 0
        while zoom != 3, steps < 200 { let next = ZoomDrag.approach(zoom, to: 3); XCTAssertLessThan(next - zoom, 0.5); zoom = next; steps += 1 }
        XCTAssertEqual(zoom, 3); XCTAssertGreaterThan(steps, 20)
    }

    func testPresetsChangeWithoutJumps() {
        let start = CameraLook(maxSeconds: 1.0 / 30, bias: 0, kelvin: 4200)
        let goal = CameraPreset.beach.look(fps: 30)!
        var last = start
        for step in 0...28 {
            let look = CameraLook.blend(from: start, to: goal, at: Double(step) / 20)
            XCTAssertLessThan(abs(log2(look.maxSeconds / last.maxSeconds)), 0.45)
            XCTAssertLessThan(abs(look.kelvin - last.kelvin), 150)
            last = look
        }
        XCTAssertEqual(last, goal)
        XCTAssertEqual(CameraLook.blend(from: start, to: goal, at: 0), start)
    }

    func testPresetsRespectTheFrameRate() {
        XCTAssertNil(CameraPreset.auto.look(fps: 30))
        XCTAssertEqual(CameraPreset.night.look(fps: 30)!.maxSeconds, 1.0 / 30, accuracy: 1e-9)
        XCTAssertEqual(CameraPreset.night.look(fps: 60)!.maxSeconds, 1.0 / 60, accuracy: 1e-9)
        XCTAssertLessThan(CameraPreset.sport.look(fps: 30)!.maxSeconds, CameraPreset.indoor.look(fps: 30)!.maxSeconds)
        XCTAssertEqual(CameraPreset.allCases.count, 7)
    }

    func testAPresetFromANewerVersionFallsBackToNone() throws {
        let settings = try JSONDecoder().decode(CameraSettings.self, from: Data(#"{"zoom":2,"preset":"nieve"}"#.utf8))
        XCTAssertEqual(settings, CameraSettings(zoom: 2))
    }
}
