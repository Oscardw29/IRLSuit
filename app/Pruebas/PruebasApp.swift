import MWDATCore
import SwiftUI

@main
struct PruebasApp: App {
    @State private var metaError: String?

    init() {
        do { try Wearables.configure() } catch { _metaError = State(initialValue: error.localizedDescription) }
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    NavigationLink { InstallTestView() } label: {
                        Label("1. Instalación", systemImage: "arrow.down.app")
                    }
                    NavigationLink { VideoTestView() } label: {
                        Label("2. Video a OBS", systemImage: "video")
                    }
                    NavigationLink { GlassesTestView() } label: {
                        Label("4. Gafas", systemImage: "eyeglasses")
                    }
                    if let metaError { Text("SDK de Meta: \(metaError)").foregroundStyle(.secondary) }
                }
                .navigationTitle("IRLSuit Pruebas")
            }
            .onOpenURL { url in
                // Meta AI devuelve aquí el resultado del registro y de los permisos.
                let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
                guard items?.contains(where: { $0.name == "metaWearablesAction" }) == true else { return }
                Task {
                    do { _ = try await Wearables.shared.handleUrl(url) } catch { metaError = error.localizedDescription }
                }
            }
        }
    }
}
