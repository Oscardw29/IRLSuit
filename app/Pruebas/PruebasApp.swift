import SwiftUI

@main
struct PruebasApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    NavigationLink { InstallTestView() } label: {
                        Label("1. Instalación", systemImage: "arrow.down.app")
                    }
                }
                .navigationTitle("IRLSuit Pruebas")
            }
        }
    }
}
