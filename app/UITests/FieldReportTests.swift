import XCTest

/// Toca la app como lo haría una persona, para lo que falló en la calle.
final class FieldReportTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    private func open(_ screen: String) {
        app = XCUIApplication()
        app.launchArguments = ["-pantalla", screen, "-AppleLanguages", "(es)", "-AppleLocale", "es_CO"]
        app.launch()
        XCTAssertTrue(app.buttons["Ajustes"].waitForExistence(timeout: 30))
    }

    private func photo(_ name: String) {
        let folder = URL(filePath: "/tmp/irlsuit-toques")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: name + ".png"))
    }

    func testTheChatCircleWorksAtItsEdge() {
        open("escribir")
        for spot in [CGVector(dx: 0.5, dy: 0.5), CGVector(dx: 0.03, dy: 0.5), CGVector(dx: 0.97, dy: 0.5), CGVector(dx: 0.5, dy: 0.03), CGVector(dx: 0.5, dy: 0.97)] {
            app.buttons["Abrir chat"].coordinate(withNormalizedOffset: spot).tap()
            XCTAssertTrue(app.buttons["Pantalla dividida"].waitForExistence(timeout: 4), "tocado en \(spot)")
            app.buttons["Cerrar"].tap()
            XCTAssertTrue(app.buttons["Abrir chat"].waitForExistence(timeout: 4))
        }
    }

    func testControlsWorkAtTheirEdge() {
        open("escribir")
        for spot in [CGVector(dx: 0.5, dy: 0.02), CGVector(dx: 0.5, dy: 0.98), CGVector(dx: 0.02, dy: 0.5)] {
            app.buttons["Silenciar"].coordinate(withNormalizedOffset: spot).tap()
            XCTAssertTrue(app.buttons["Activar micrófono"].waitForExistence(timeout: 4), "tocado en \(spot)")
            app.buttons["Activar micrófono"].coordinate(withNormalizedOffset: spot).tap()
            XCTAssertTrue(app.buttons["Silenciar"].waitForExistence(timeout: 4))
        }
    }

    func testTheChatStaysVisibleWhileTyping() {
        open("escribir")
        app.buttons["Abrir chat"].tap()
        let field = app.webViews.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10))
        sleep(2)
        photo("teclado")
        app.typeText("hola")
        sleep(1)
        photo("teclado-escrito")
        let message = app.webViews.staticTexts["gira la cámara porfa"].firstMatch
        XCTAssertTrue(message.exists)
        XCTAssertLessThan(field.frame.maxY, keyboard.frame.minY, "el teclado tapa el campo")
        XCTAssertLessThan(message.frame.maxY, field.frame.minY + 2, "los mensajes van encima del campo")
        XCTAssertGreaterThan(message.frame.minY, app.buttons["Pantalla dividida"].frame.maxY, "los mensajes no se van por arriba")
        XCTAssertLessThan(keyboard.frame.minY - field.frame.maxY, 130, "queda un hueco negro bajo el chat")
    }

    func testLinksOpenOverTheChatWithoutLeaving() {
        open("escribir")
        app.buttons["Abrir chat"].tap()
        let link = app.webViews.links.firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15))
        link.tap()
        XCTAssertTrue(app.buttons["Volver"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.state, .runningForeground)
        sleep(2)
        photo("enlace-abierto")
        app.buttons["Volver"].tap()
        XCTAssertTrue(app.webViews.staticTexts["gira la cámara porfa"].firstMatch.waitForExistence(timeout: 5))
    }

    func testHoldingAndSlidingZooms() {
        open("escribir")
        let swap = app.buttons["Cambiar entre tus dos cámaras"]
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        XCTAssertEqual(swap.value as? String, "Zoom 1,0 por")
        let start = swap.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.6, thenDragTo: start.withOffset(CGVector(dx: 95, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.5)
        sleep(3)
        XCTAssertEqual(swap.value as? String, "Zoom 2,0 por")
    }

    func testTurningTheCameraOffKeepsThePreview() {
        open("escribir")
        app.buttons["Apagar cámara"].tap()
        XCTAssertTrue(app.buttons["Encender cámara"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Cámara apagada. Solo la ves tú"].waitForExistence(timeout: 4))
        photo("camara-apagada")
    }
}
