import IRLSuitCore
import UIKit

/// Abre una pantalla concreta con datos de ejemplo, para las capturas del simulador.
/// Fuera del simulador no hace nada.
enum Demo {
    #if targetEnvironment(simulator)
    private static let screen = UserDefaults.standard.string(forKey: "pantalla")

    static var showsSettings: Bool { screen == "ajustes" }

    static var health: StreamHealth? { nil }

    @MainActor static func open(_ home: HomeView) async {
        guard let screen else { return }
        if UserDefaults.standard.bool(forKey: "horizontal"),
           let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        guard screen != "vacio" else { return }
        if home.library.sessions.isEmpty {
            for name in ["Calle", "Bici de noche", "Evento"] { _ = await home.library.create(name: name) }
        }
        guard let first = home.library.sessions.first else { return }
        switch screen {
        case "visor", "ajustes": home.open(first)
        case "enlace": home.showLink(first)
        default: break
        }
    }
    #else
    static let showsSettings = false
    static let health: StreamHealth? = nil
    @MainActor static func open(_ home: HomeView) async {}
    #endif
}
