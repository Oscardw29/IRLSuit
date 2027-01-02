import XCTest
@testable import IRLSuitCore

final class PictureTests: XCTestCase {
    func testLandscapeFromA43Sensor() {
        let crop = FrameGeometry.crop(sensor: PixelSize(4032, 3024), rotation: 0, aspect: .landscape, shortSide: 1080)
        XCTAssertEqual(crop.output, PixelSize(1920, 1080))
        XCTAssertEqual(crop.source, PixelRect(x: 0, y: 378, width: 4032, height: 2268))
    }

    func testPortraitWhenThePhoneIsUpright() {
        let crop = FrameGeometry.crop(sensor: PixelSize(1920, 1080), rotation: 90, aspect: .portrait, shortSide: 1080)
        XCTAssertEqual(crop.output, PixelSize(1080, 1920))
        XCTAssertEqual(crop.source, PixelRect(x: 0, y: 0, width: 1080, height: 1920))
    }

    func testLockedLandscapeStaysLandscapeAndCenteredWithThePhoneUpright() {
        // El sensor girado mide 2160×3840: se recorta una franja 16:9 centrada.
        let crop = FrameGeometry.crop(sensor: PixelSize(3840, 2160), rotation: 90, aspect: .landscape, shortSide: 1080)
        XCTAssertEqual(crop.output, PixelSize(1920, 1080))
        XCTAssertEqual(crop.source.width, 2160)
        XCTAssertEqual(crop.source.height, 1214)
        XCTAssertEqual(crop.source.x, 0)
        XCTAssertEqual(crop.source.y, 1313)
    }

    func testNeverLeavesTheSensorAndUsesEvenSizes() {
        for rotation in [0, 90, 180, 270] {
            for aspect in [Aspect.landscape, .portrait] {
                for sensor in [PixelSize(1920, 1080), PixelSize(1920, 1440), PixelSize(1280, 721), PixelSize(504, 896)] {
                    let crop = FrameGeometry.crop(sensor: sensor, rotation: rotation, aspect: aspect, shortSide: 720)
                    let upright = rotation % 180 == 0 ? sensor : PixelSize(sensor.height, sensor.width)
                    XCTAssertGreaterThanOrEqual(crop.source.x, 0); XCTAssertGreaterThanOrEqual(crop.source.y, 0)
                    XCTAssertLessThanOrEqual(crop.source.x + crop.source.width, upright.width)
                    XCTAssertLessThanOrEqual(crop.source.y + crop.source.height, upright.height)
                    XCTAssertEqual(crop.output.width % 2 + crop.output.height % 2 + crop.source.width % 2 + crop.source.height % 2, 0)
                }
            }
        }
    }

    private let formats = [
        CameraFormat(index: 0, width: 1280, height: 720, maxFPS: 60),
        CameraFormat(index: 1, width: 1920, height: 1080, maxFPS: 60),
        CameraFormat(index: 2, width: 1920, height: 1440, maxFPS: 60),
        CameraFormat(index: 3, width: 3840, height: 2160, maxFPS: 30),
    ]

    func testDiscountsTheTurnThatIOSAlreadyGaveTheImage() {
        // Cámaras de siempre: iOS entrega la imagen del sensor sin girar.
        XCTAssertEqual(FrameGeometry.rotation(horizon: 90, applied: 0), 90)
        XCTAssertEqual(FrameGeometry.rotation(horizon: 180, applied: 0), 180)
        // Frontal del iPhone 17 de pie: el sensor ya está derecho, pero iOS entrega la imagen girada 270°.
        XCTAssertEqual(FrameGeometry.rotation(horizon: 0, applied: 270), 90)
        XCTAssertEqual(FrameGeometry.rotation(horizon: 270, applied: 270), 0)
        XCTAssertEqual(FrameGeometry.rotation(horizon: 90, applied: 270), 180)
        XCTAssertEqual(FrameGeometry.rotation(horizon: 0, applied: 90), 270)
        // Ángulos que no son exactos.
        XCTAssertEqual(FrameGeometry.rotation(horizon: 89.6, applied: 0), 90)
        XCTAssertEqual(FrameGeometry.rotation(horizon: 359.9, applied: 0), 0)
    }

    func testFrontCameraOfThePhoneHeldUprightComesOutPortrait() {
        let rotation = FrameGeometry.rotation(horizon: 0, applied: 270)
        let crop = FrameGeometry.crop(sensor: PixelSize(1920, 1080), rotation: rotation, aspect: .portrait, shortSide: 1080)
        XCTAssertEqual(crop.source, PixelRect(x: 0, y: 0, width: 1080, height: 1920))
        XCTAssertEqual(crop.output, PixelSize(1080, 1920))
    }

    func testPicksTheExactFormat() {
        let choice = FormatPicker.best(from: formats, resolution: .p1080, fps: 60)
        XCTAssertEqual(choice, .init(format: formats[1], fps: 60, isExact: true))
    }

    func testWithout4K60LowersTheFrameRateFirst() {
        let choice = FormatPicker.best(from: formats, resolution: .p2160, fps: 60)
        XCTAssertEqual(choice, .init(format: formats[3], fps: 30, isExact: false))
    }

    func testWithoutTheResolutionTakesTheClosest() {
        let choice = FormatPicker.best(from: Array(formats.prefix(2)), resolution: .p2160, fps: 30)
        XCTAssertEqual(choice, .init(format: formats[1], fps: 30, isExact: false))
        XCTAssertNil(FormatPicker.best(from: [], resolution: .p1080, fps: 30))
    }

    func testBitrates() {
        func rate(_ r: Resolution, _ f: Int, max: Int? = nil) -> SendingPolicy { SendingPolicy(VideoSettings(resolution: r, fps: f, maxKbps: max)) }
        XCTAssertEqual(rate(.p720, 30), SendingPolicy(startKbps: 2500, maxKbps: 4000))
        XCTAssertEqual(rate(.p1080, 30), SendingPolicy(startKbps: 4000, maxKbps: 8000))
        XCTAssertEqual(rate(.p1080, 24), SendingPolicy(startKbps: 4000, maxKbps: 8000))
        XCTAssertEqual(rate(.p1080, 60), SendingPolicy(startKbps: 6000, maxKbps: 12000))
        XCTAssertEqual(rate(.p2160, 30), SendingPolicy(startKbps: 10000, maxKbps: 20000))
        XCTAssertEqual(rate(.p1080, 30, max: 3000), SendingPolicy(startKbps: 3000, maxKbps: 3000))
    }
}
