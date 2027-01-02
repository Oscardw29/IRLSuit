import IRLSuitCore
import SwiftUI
import WebKit

/// Muestra la página de un panel, o qué hacer si no hay nada que mostrar.
struct WebPanel: View {
    let id: UUID
    let page: PanelPage
    /// Guarda un enlace pegado aquí mismo.
    let paste: (String) -> Void

    var body: some View {
        ZStack {
            WebContainer(view: page.view).opacity(page.state == .ready || page.state == .loading ? 1 : 0)
            switch page.state {
            case .ready: EmptyView()
            case .loading: ProgressView().controlSize(.large).tint(.white)
            case .empty: PasteForm(save: paste).id(id) // un enlace a medio escribir no pasa a otra pestaña
            case .failed(let reason): failed(reason)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failed(_ reason: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark").font(.title2).foregroundStyle(Color.accentPink)
            Text(reason).font(.subheadline).multilineTextAlignment(.center)
            Button("Reintentar") { page.load() }
                .font(.headline).foregroundStyle(.white).padding(.horizontal, 22).frame(minHeight: 44)
                .background(.white.opacity(0.14), in: .capsule)
        }
        .padding(18)
    }
}

/// Campo para pegar el enlace ahí mismo.
private struct PasteForm: View {
    let save: (String) -> Void
    @State private var text = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pega aquí el enlace").font(.headline)
                Text("En la PC, en OBS, abre **Paneles → Paneles de navegador personalizados** y copia la **URL** del que quieras ver.")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack {
                    TextField("https://", text: $text)
                        .keyboardType(.URL).textContentType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .submitLabel(.go).onSubmit(submit)
                        .padding(.horizontal, 16).frame(minHeight: 46).background(.white.opacity(0.09), in: .capsule)
                    PasteButton(payloadType: String.self) { strings in
                        guard let first = strings.first else { return }
                        Task { @MainActor in text = first; submit() }
                    }
                    .labelStyle(.iconOnly).buttonBorderShape(.capsule).tint(.accentRed)
                }
                if !text.isEmpty, PanelLink.normalize(text) == nil {
                    Text("Ese enlace no es una página web.").font(.footnote).foregroundStyle(Color.accentPink)
                }
            }
            .padding(18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func submit() { if let url = PanelLink.normalize(text) { save(url.absoluteString) } }
}

/// La página misma, sin nada alrededor. Se puede mover de sitio sin que se recargue.
struct WebContainer: UIViewRepresentable {
    let view: WKWebView

    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ host: UIView, context: Context) {
        guard view.superview !== host else { return }
        host.subviews.forEach { $0.removeFromSuperview() }
        view.frame = host.bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(view)
    }
}
