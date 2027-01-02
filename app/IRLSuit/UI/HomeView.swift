import IRLSuitCore
import SwiftUI

struct HomeView: View {
    let library: SessionLibrary

    @State private var broadcast: Broadcast?
    @State private var linked: Session?
    @State private var renaming: Session?
    @State private var deleting: Session?
    @State private var isCreating = false
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Group {
                if library.sessions.isEmpty, library.isLoaded { empty } else { list }
            }
            .navigationTitle("Sesiones")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nueva sesión", systemImage: "plus") { create() }
                }
            }
        }
        .task { await library.load(); await Demo.open(self) }
        .fullScreenCover(item: $broadcast) { ViewerView(broadcast: $0) }
        .sheet(item: $linked) { LinkView(session: $0) }
        .alert("Nueva sesión", isPresented: $isCreating) {
            TextField("Nombre, por ejemplo Calle", text: $name)
            Button("Cancelar", role: .cancel) {}
            Button("Crear") { Task { linked = await library.create(name: cleaned(name, or: "Mi sesión")) } }
        }
        .alert("Cambiar nombre", isPresented: isPresent($renaming), presenting: renaming) { session in
            TextField("Nombre", text: $name)
            Button("Cancelar", role: .cancel) {}
            Button("Guardar") { Task { await library.rename(session, to: cleaned(name, or: session.name)) } }
        }
        .confirmationDialog("¿Borrar «\(deleting?.name ?? "")»?", isPresented: isPresent($deleting), titleVisibility: .visible, presenting: deleting) { session in
            Button("Borrar sesión", role: .destructive) { Task { await library.delete(session) } }
        } message: { _ in
            Text("Se pierden sus ajustes y el enlace que tienes en OBS deja de funcionar.")
        }
        .alert("No se pudo guardar", isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.error = nil } })) {
            Button("Aceptar") {}
        } message: { Text(library.error ?? "") }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("Tu primera sesión", systemImage: "video.badge.plus")
        } description: {
            Text("Una sesión guarda tu cámara, tus ajustes y el enlace para OBS.")
        } actions: {
            Button("Nueva sesión") { create() }.buttonStyle(.glassProminent).controlSize(.large)
        }
    }

    private var list: some View {
        List(library.sessions) { session in
            Button { open(session) } label: { row(session) }
                .foregroundStyle(.primary)
                .swipeActions {
                    Button("Borrar", systemImage: "trash") { deleting = session }.tint(.red)
                }
                .contextMenu {
                    Button("Enlace para OBS", systemImage: "link") { linked = session }
                    Button("Cambiar nombre", systemImage: "pencil") { name = session.name; renaming = session }
                    Button("Duplicar", systemImage: "plus.square.on.square") { Task { await library.duplicate(session) } }
                    Button("Borrar", systemImage: "trash", role: .destructive) { deleting = session }
                }
        }
    }

    private func row(_ session: Session) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "video.fill").foregroundStyle(.tint).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.name).font(.headline)
                Text("\(session.video.label) · \(session.lastUsed.formatted(.relative(presentation: .named)))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }

    private func create() { name = ""; isCreating = true }

    func open(_ session: Session) { broadcast = Broadcast(session: session) { [library] in library.save($0) } }

    func showLink(_ session: Session) { linked = session }

    private func cleaned(_ text: String, or fallback: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? fallback : text
    }

    private func isPresent<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}

extension Broadcast: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

extension VideoSettings {
    var label: String { "\(resolution.label) a \(fps) fps" }
}

extension Resolution {
    var label: String {
        switch self {
        case .p720: "720p"
        case .p1080: "1080p"
        case .p2160: "4K"
        }
    }
}
