import SwiftUI

/// Prueba 1: la app se instala, se renueva y conserva sus datos.
struct InstallTestView: View {
    @AppStorage("install.count") private var count = 0
    @AppStorage("install.firstOpen") private var firstOpen = 0.0
    @Environment(\.scenePhase) private var scenePhase
    @State private var provisioning = ProvisioningInfo.current

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    var body: some View {
        List {
            Section("Firma") {
                LabeledContent("Versión", value: version)
                if let provisioning {
                    LabeledContent("Caduca", value: provisioning.expiration.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Quedan", value: provisioning.expiration.formatted(.relative(presentation: .numeric)))
                } else {
                    LabeledContent("Caduca", value: "Sin firma")
                }
            }
            Section {
                LabeledContent("Contador", value: "\(count)")
                Button("Sumar 1") { count += 1 }
                if firstOpen > 0 {
                    LabeledContent("Primera apertura", value: Date(timeIntervalSince1970: firstOpen)
                        .formatted(date: .abbreviated, time: .shortened))
                }
            } header: {
                Text("Datos guardados")
            } footer: {
                Text("Tras renovar en AltStore, la caducidad debe avanzar y el contador seguir igual.")
            }
        }
        .navigationTitle("Instalación")
        .onAppear { if firstOpen == 0 { firstOpen = Date.now.timeIntervalSince1970 } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { provisioning = .current }
        }
    }
}
