import Foundation
import XCTest
@testable import IRLSuitCore

final class SoundAndMessagesTests: XCTestCase {
    func testACallWarnsAndTheMicrophoneComesBackAlone() {
        var policy = MicrophonePolicy()
        XCTAssertEqual(policy.handle(.activated), .none)
        XCTAssertEqual(policy.handle(.interrupted), .retryLater) // iOS no garantiza avisar del final
        XCTAssertEqual(policy.status, .busy)
        XCTAssertEqual(policy.handle(.resumed), .activate)
        XCTAssertEqual(policy.handle(.failed), .retryLater) // la llamada aún no soltó el micrófono
        XCTAssertEqual(policy.status, .busy)
        XCTAssertEqual(policy.handle(.activated), .none)
        XCTAssertEqual(policy.status, .working)
    }

    func testRepeatsTheLastFrameOnlyBriefly() {
        // Cambio de cámara: se repite para que OBS no lo tome por un corte.
        XCTAssertTrue(FrameRepeat.isNeeded(now: 10.3, lastCamera: 10, lastSent: 10))
        XCTAssertFalse(FrameRepeat.isNeeded(now: 10.1, lastCamera: 10, lastSent: 10))
        XCTAssertFalse(FrameRepeat.isNeeded(now: 11, lastCamera: 10, lastSent: 10.9))
        // Cámara muerta: deja de repetir y OBS la desvanece en vez de mostrar una foto fija.
        XCTAssertFalse(FrameRepeat.isNeeded(now: 13.1, lastCamera: 10, lastSent: 12.8))
    }

    func testACallThatWasAlreadyGoingReopensTheMicrophoneWhenItEnds() {
        var policy = MicrophonePolicy()
        XCTAssertEqual(policy.handle(.callStarted), .none)
        // iOS puede decir que sí y entregar solo silencio: no hay que creerle mientras dure la llamada.
        XCTAssertEqual(policy.handle(.activated), .none)
        XCTAssertEqual(policy.status, .busy)
        XCTAssertEqual(policy.handle(.failed), .none)
        XCTAssertEqual(policy.handle(.silent), .none)
        XCTAssertEqual(policy.handle(.callEnded), .reopen)
        XCTAssertEqual(policy.handle(.activated), .none)
        XCTAssertEqual(policy.status, .working)
    }

    func testIfTheMicrophoneFailsRightAfterTheCallItKeepsTrying() {
        var policy = MicrophonePolicy()
        _ = policy.handle(.callStarted)
        _ = policy.handle(.callEnded)
        XCTAssertEqual(policy.handle(.failed), .retryLater)
    }

    func testSilenceWithoutACallReopensTheMicrophone() {
        var policy = MicrophonePolicy()
        _ = policy.handle(.activated)
        XCTAssertEqual(policy.handle(.silent), .reopen)
    }

    func testReopensLessOftenIfTheSilenceContinues() {
        var watch = SilenceWatch()
        XCTAssertFalse(watch.isDue(silence: 2.9))
        XCTAssertTrue(watch.isDue(silence: 3))
        XCTAssertFalse(watch.isDue(silence: 3.1))
        XCTAssertFalse(watch.isDue(silence: 7))
        XCTAssertTrue(watch.isDue(silence: 7.6))
        XCTAssertFalse(watch.isDue(silence: 15))
        XCTAssertTrue(watch.isDue(silence: 19))
        // Volvió el sonido: la próxima vez se reacciona rápido otra vez.
        XCTAssertFalse(watch.isDue(silence: 0))
        XCTAssertTrue(watch.isDue(silence: 3.2))
    }

    func testLosingTheChosenInputFallsBackToTheIPhone() {
        var policy = MicrophonePolicy()
        _ = policy.handle(.activated)
        XCTAssertEqual(policy.handle(.inputLost(name: "DJI MIC")), .useBuiltIn)
        XCTAssertEqual(policy.status, .replaced(lost: "DJI MIC"))
    }

    func testDeniedPermissionDoesNotRetry() {
        var policy = MicrophonePolicy()
        XCTAssertEqual(policy.handle(.denied), .none)
        XCTAssertEqual(policy.handle(.failed), .none)
        XCTAssertEqual(policy.status, .denied)
    }

    func testMessagesMatchThePage() throws {
        func json(_ m: PeerMessage) throws -> NSDictionary {
            try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(m)) as? NSDictionary)
        }
        XCTAssertEqual(try json(.video(on: false)), ["v": 1, "type": "video", "on": false])
        XCTAssertEqual(try json(.bye), ["v": 1, "type": "bye"])
        XCTAssertEqual(try json(.ping(t: 7)), ["v": 1, "type": "ping", "t": 7])
        XCTAssertEqual(try json(.buffer(milliseconds: 200)), ["v": 1, "type": "buffer", "ms": 200])
    }

    func testGateClosesAfterItsHoldAndOpensFast() {
        var gate = NoiseGate(thresholdDB: -40, sampleRate: 48000)
        let quiet = [Float](repeating: 0.001, count: 48000), loud = [Float](repeating: 0.5, count: 4800)
        var opening = loud; gate.process(&opening)
        XCTAssertEqual(opening[479], 0.5, accuracy: 0.02) // abierta en menos de 10 ms
        var closing = quiet; gate.process(&closing)
        XCTAssertEqual(closing[4800], 0.001, accuracy: 0.0001) // a 100 ms sigue abierta
        XCTAssertEqual(closing[24000], 0, accuracy: 0.00001)   // a 500 ms, cerrada
        var reopening = loud; gate.process(&reopening)
        for i in 1..<480 { XCTAssertLessThan(abs(reopening[i] - reopening[i - 1]), 0.02) }
    }
}
