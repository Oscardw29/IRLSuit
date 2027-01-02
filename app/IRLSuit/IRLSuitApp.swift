import IRLSuitCore
import SwiftUI

@main
struct IRLSuitApp: App {
    @State private var library = SessionLibrary()

    var body: some Scene {
        WindowGroup {
            HomeView(library: library)
                .tint(.brand)
        }
    }
}

extension Color {
    /// Azul de las acciones; cambia con el modo claro u oscuro.
    static let brand = Color(light: .init(red: 0.04, green: 0.39, blue: 0.84), dark: .init(red: 0.35, green: 0.64, blue: 1))
    /// Verde de los controles encendidos del visor.
    static let on = Color(red: 0.19, green: 0.82, blue: 0.35)

    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }
}
