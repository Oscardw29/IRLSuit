import IRLSuitCore
import SwiftUI

/// El panel abierto: un globo sobre la cámara o una mitad de la pantalla. Es la misma vista, para no recargar la página.
struct PanelContainer: View {
    let broadcast: Broadcast
    let isSplit: Bool
    /// Pestaña abierta; `nil` si no hay ninguna.
    let panel: Panel?
    let choose: (Panel) -> Void
    let expand: () -> Void
    /// Cierra el globo, o vuelve de la pantalla dividida.
    let close: () -> Void

    @State private var edited: Panel?

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, isSplit ? 10 : 8).padding(.top, 8).padding(.bottom, 6)
            if let panel {
                let page = broadcast.panels.page(for: panel)
                WebPanel(id: panel.id, page: page.link ?? page) { link in
                    if let index = broadcast.session.panels.firstIndex(where: { $0.id == panel.id }) { broadcast.session.panels[index].url = link }
                }
            } else {
                ContentUnavailableView("Sin pestañas", systemImage: "square.on.square", description: Text("Toca + para agregar un panel de OBS."))
            }
        }
        .foregroundStyle(.white)
        .background {
            if isSplit {
                Color(white: 0.05)
            } else {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    Color.black.opacity(0.62)
                }
            }
        }
        .clipShape(.rect(cornerRadius: isSplit ? 0 : 26))
        .overlay { if !isSplit { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.1)) } }
        .sheet(item: $edited) { PanelEditor(broadcast: broadcast, panel: $0) }
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 8) {
            if isSplit {
                back
                tabs
                round("Agregar pestaña", "plus") { edited = Panel(name: "") }
                round("Cerrar pantalla dividida", broadcast.session.isChatTransparent ? "xmark" : "arrow.down.right.and.arrow.up.left", action: close)
            } else {
                back
                if let panel { title(panel) }
                Spacer(minLength: 0)
                round("Pantalla dividida", "arrow.up.left.and.arrow.down.right", action: expand)
                round("Cerrar", "xmark", action: close)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// Solo aparece si se abrió un enlace dentro del panel.
    @ViewBuilder private var back: some View {
        if let panel {
            let page = broadcast.panels.page(for: panel)
            if page.showsBack { round("Volver", "chevron.left") { page.goBack() } }
        }
    }

    private func title(_ panel: Panel) -> some View {
        Menu { options(panel) } label: {
            HStack(spacing: 5) {
                Text(panel.name).font(.headline).lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.6))
            }
            .padding(.leading, 10).frame(minHeight: 44).contentShape(.rect)
        }
        .foregroundStyle(.white)
    }

    @ViewBuilder private func options(_ panel: Panel) -> some View {
        Button("Recargar", systemImage: "arrow.clockwise") { broadcast.panels.page(for: panel).load() }
        Button("Editar", systemImage: "pencil") { edited = panel }
    }

    private var tabs: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 2) {
                    ForEach(broadcast.session.tabs) { tab in
                        let isOpen = tab.id == panel?.id
                        Button { choose(tab) } label: {
                            Text(tab.name).font(.subheadline.weight(isOpen ? .semibold : .medium)).lineLimit(1)
                                .foregroundStyle(.white.opacity(isOpen ? 1 : 0.68))
                                .padding(.horizontal, 12).frame(minWidth: 60, minHeight: 36)
                                .background(.white.opacity(isOpen ? 0.15 : 0), in: .capsule)
                                .contentShape(.capsule)
                        }
                        .contextMenu { options(tab) }
                        .accessibilityAddTraits(isOpen ? .isSelected : [])
                        .id(tab.id)
                    }
                }
                .padding(4)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .background(.white.opacity(0.07), in: .capsule)
            .clipShape(.capsule)
            .onChange(of: panel?.id) { _, id in withAnimation { reader.scrollTo(id) } }
        }
    }

    private func round(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol, action: action)
            .buttonStyle(PressableStyle()).labelStyle(.iconOnly).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            .frame(width: 40, height: 40).background(.white.opacity(0.1), in: .circle)
            .frame(width: 44, height: 44).contentShape(.circle)
    }
}

/// Nombre, enlace y tamaño de un panel. Sirve para crear y para editar.
struct PanelEditor: View {
    let broadcast: Broadcast
    @State var panel: Panel
    @Environment(\.dismiss) private var dismiss

    private var index: Int? { broadcast.session.panels.firstIndex { $0.id == panel.id } }
    /// El chat es el primero y no se quita, pero se puede dejar sin enlace.
    private var isValid: Bool {
        !panel.name.trimmingCharacters(in: .whitespaces).isEmpty && (PanelLink.normalize(panel.url) != nil || (index == 0 && panel.url.isEmpty))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre, por ejemplo Alertas", text: $panel.name)
                    TextField("Enlace", text: $panel.url, prompt: Text("https://"))
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } footer: {
                    if !panel.url.isEmpty, PanelLink.normalize(panel.url) == nil {
                        Text("Ese enlace no es una página web.").foregroundStyle(Color.accentPink)
                    } else {
                        Text("En la PC, en OBS, está en Paneles → Paneles de navegador personalizados, columna URL. No lo muestres en directo: puede dar acceso a tu cuenta.")
                    }
                }
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent("Tamaño del texto") { Text(panel.zoom, format: .percent.precision(.fractionLength(0))).monospacedDigit() }
                        Slider(value: $panel.zoom, in: 0.5...2, step: 0.05).tint(.white).accessibilityLabel("Tamaño del texto")
                    }
                }
                if let index, index > 0 {
                    Section {
                        Button("Quitar panel", role: .destructive) {
                            broadcast.session.panels.remove(at: index)
                            dismiss()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
            .navigationTitle(index == nil ? "Panel nuevo" : "Editar panel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar", role: .cancel) { dismiss() }.tint(.white) }
                ToolbarItem(placement: .confirmationAction) { Button("Guardar", action: save).disabled(!isValid) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        panel.name = panel.name.trimmingCharacters(in: .whitespaces)
        panel.url = PanelLink.normalize(panel.url)?.absoluteString ?? panel.url
        if let index { broadcast.session.panels[index] = panel } else { broadcast.session.panels.append(panel) }
        dismiss()
    }
}
