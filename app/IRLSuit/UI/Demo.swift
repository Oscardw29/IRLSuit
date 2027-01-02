import IRLSuitCore
import UIKit

/// Abre una pantalla concreta con datos de ejemplo, para las capturas del simulador.
/// Fuera del simulador no hace nada.
@MainActor
enum Demo {
    #if targetEnvironment(simulator)
    private static let screen = UserDefaults.standard.string(forKey: "pantalla")

    static var showsSettings: Bool { screen?.hasPrefix("ajustes") == true }
    static var showsCameras: Bool { screen == "selector" }
    static var settingsPage: SettingsView.Page? {
        switch screen {
        case "ajustes-camara": .camera
        case "ajustes-audio": .audio
        case "ajustes-obs": .obs
        default: nil
        }
    }

    static func pretend(_ broadcast: Broadcast) async {
        if screen == "aire" { broadcast.engine.pretendLive() }
        // Cambia de cámara sin parar, para fotografiar el desenfoque.
        while screen == "cambio", !Task.isCancelled {
            await broadcast.swapCamera()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    static func open(_ home: HomeView) async {
        guard let screen else { return }
        if UserDefaults.standard.bool(forKey: "horizontal"),
           let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        guard screen != "vacio" else { return }
        if home.library.sessions.isEmpty { _ = await home.library.create(name: "Calle") }
        guard screen != "nueva" else { return }
        if home.library.sessions.count == 1 {
            for name in ["Bici de noche", "Evento"] { _ = await home.library.create(name: name) }
            for (name, duration, age) in [("Calle", 5049.0, 60.0), ("Bici de noche", 4350, 90000), ("Evento", 7511, 400_000)] {
                guard var session = home.library.sessions.first(where: { $0.name == name }) else { continue }
                session.lastDuration = duration
                session.lastUsed = .now.addingTimeInterval(-age)
                home.library.save(session)
            }
        }
        guard let first = home.library.sessions.first else { return }
        switch screen {
        case "inicio": break
        case "enlace": home.showLink(first)
        case "todas": home.showAll()
        default: home.open(first)
        }
    }
    #else
    static let showsSettings = false
    static let showsCameras = false
    static let settingsPage: SettingsView.Page? = nil
    static func pretend(_ broadcast: Broadcast) async {}
    static func open(_ home: HomeView) async {}
    #endif
}
