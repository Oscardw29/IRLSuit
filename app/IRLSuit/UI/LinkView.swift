import IRLSuitCore
import SwiftUI

/// El enlace de la sesión y cómo ponerlo en OBS.
struct LinkView: View {
    let session: Session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                LinkSection(session: session)
                Section("En la PC, en OBS") {
                    step(1, "En Fuentes, pulsa + y elige Navegador.")
                    step(2, "Pega el enlace en URL. Pon Ancho 1920 y Alto 1080.")
                    step(3, "Marca la casilla para controlar el audio desde OBS y pulsa Aceptar.")
                }
            }
            .tint(.accentPink)
            .listItemTint(.accentPink)
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
            .navigationTitle("Conectar con OBS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(role: .close) { dismiss() }.tint(.white) }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: "\(number).circle.fill").foregroundStyle(Color.accentPink) }
    }
}

struct LinkSection: View {
    let session: Session
    @State private var copied = false

    private var url: URL {
        SessionLink(ids: session.link, key: KeychainStore.key(for: session.id))
            .url(base: Broadcast.page, fadeMilliseconds: session.fadeMilliseconds)
    }

    var body: some View {
        Section {
            ShareLink(item: url) { Label { Text("Enviar a mi PC") } icon: { Image(systemName: "square.and.arrow.up").foregroundStyle(Color.accentPink) } }.tint(.accentPink)
            Button {
                // Caduca a los 10 minutos y no pasa a otros dispositivos.
                UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: url.absoluteString]],
                                              options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(600)])
                copied = true
            } label: {
                Label { Text(copied ? "Copiado" : "Copiar enlace") } icon: { Image(systemName: copied ? "checkmark" : "doc.on.doc").foregroundStyle(Color.accentPink) }
            }
            .tint(.accentPink)
        } header: {
            Text("Enlace de «\(session.name)»")
        } footer: {
            Text("Quien tenga este enlace puede ver tu cámara. No lo muestres en directo.")
        }
    }
}
