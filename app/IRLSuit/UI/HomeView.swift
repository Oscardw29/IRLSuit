import IRLSuitCore
import SwiftUI

struct HomeView: View {
    let library: SessionLibrary

    @State private var broadcast: Broadcast?
    @State private var linked: Session?
    @State private var renaming: Session?
    @State private var deleting: Session?
    @State private var isCreating = false
    @State private var showsAll = false
    @State private var name = ""
    @ScaledMetric(relativeTo: .largeTitle) private var figure: CGFloat = 46

    var body: some View {
        NavigationStack {
            Group {
                if let latest = library.sessions.first { content(latest) } else if library.isLoaded { empty } else { Color.clear }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { AppBackground() }
            .navigationTitle("IRLSuit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let latest = library.sessions.first {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Enlace para OBS", systemImage: "link") { linked = latest }.tint(.white)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Nueva sesión", systemImage: "plus") { create() }.tint(.white)
                }
            }
            .navigationDestination(isPresented: $showsAll) { all }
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

    // MARK: - Inicio

    private func content(_ latest: Session) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                summary(latest).padding(.top, 20).padding(.bottom, 8)
                panel(latest)
                if latest.lastDuration == nil { connectNotice(latest) }
                if library.sessions.count > 1 { others }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 18).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
    }

    /// Una sola cifra grande: lo que duró la última transmisión.
    private func summary(_ session: Session) -> some View {
        VStack(spacing: 2) {
            if let duration = session.lastDuration {
                let time = AirTime(duration)
                Text("Última transmisión").font(.subheadline).foregroundStyle(.secondary)
                Text("\(Text(time.main))\(Text(time.seconds).foregroundStyle(.white.opacity(0.28)))").modifier(Figure(size: figure))
            } else {
                Text("Lista para transmitir").font(.subheadline).foregroundStyle(.secondary)
                Text("\(Text(session.video.resolution.label)) \(Text("\(session.video.fps) fps").foregroundStyle(.white.opacity(0.28)))").modifier(Figure(size: figure))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct Figure: ViewModifier {
        let size: CGFloat
        func body(content: Content) -> some View {
            content.font(.system(size: size, weight: .heavy)).monospacedDigit().tracking(-1.6).lineLimit(1).minimumScaleFactor(0.5)
        }
    }

    private func panel(_ session: Session) -> some View {
        TabbedPanel(isLit: true) { open(session) } tab: {
            HStack(spacing: 7) {
                Text(session.name)
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.6))
                Spacer(minLength: 8)
                Text(session.video.label)
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Abre la cámara sin transmitir")
        } actions: {
            Button { open(session, startsLive: true) } label: { ActionLabel(title: "Transmitir", symbol: "phone.fill", kind: .main) }
            Button { linked = session } label: { ActionLabel(title: "Enlace", symbol: "link") }
            Button { Task { await library.duplicate(session) } } label: { ActionLabel(title: "Duplicar", symbol: "plus.square.on.square") }
            Menu { edit(session) } label: { ActionLabel(title: "Más", symbol: "square.grid.2x2") }
        }
        .buttonStyle(PressableStyle())
    }

    private func connectNotice(_ session: Session) -> some View {
        Button { linked = session } label: {
            HStack(spacing: 14) {
                IconTile(symbol: "link", color: .accentPink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Conecta «\(session.name)» con OBS").font(.headline)
                    Text("Pega el enlace una vez y queda listo").font(.footnote).foregroundStyle(.white.opacity(0.7))
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.vertical, 20)
            .background {
                ZStack {
                    Color(red: 0.1, green: 0.024, blue: 0.043)
                    EllipticalGradient(colors: [Color(red: 0.48, green: 0.1, blue: 0.16), .clear], center: .topLeading, endRadiusFraction: 0.75)
                    EllipticalGradient(colors: [Color(red: 0.25, green: 0.086, blue: 0.114), .clear], center: .bottomTrailing, endRadiusFraction: 0.5)
                }
                .clipShape(.rect(cornerRadius: 24))
            }
            .hairline(24)
        }
        .buttonStyle(PressableStyle())
    }

    private var others: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Sesiones").font(.headline)
                Spacer()
                Button("Ver todas") { showsAll = true }.font(.subheadline.weight(.medium)).foregroundStyle(Color.accentPink).frame(minHeight: 44)
            }
            ForEach(library.sessions.dropFirst().prefix(4)) { session in
                Button { open(session) } label: { SessionRow(session: session) }
                    .buttonStyle(.plain)
                    .contextMenu { menu(session) }
            }
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 10)
        .card()
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("Tu primera sesión", systemImage: "video.badge.plus")
        } description: {
            Text("Una sesión guarda tu cámara, tus ajustes y el enlace para OBS.")
        } actions: {
            Button("Nueva sesión") { create() }.buttonStyle(MainButtonStyle())
        }
    }

    // MARK: - Todas las sesiones

    private var all: some View {
        List(library.sessions) { session in
            Button { open(session) } label: { SessionRow(session: session) }
                .foregroundStyle(.primary)
                .listRowBackground(Color(white: 0.09))
                .swipeActions { Button("Borrar", systemImage: "trash") { deleting = session }.tint(.red) }
                .contextMenu { menu(session) }
        }
        .scrollContentBackground(.hidden)
        .background { AppBackground() }
        .navigationTitle("Sesiones")
    }

    @ViewBuilder private func menu(_ session: Session) -> some View {
        Button("Enlace para OBS", systemImage: "link") { linked = session }
        Button("Duplicar", systemImage: "plus.square.on.square") { Task { await library.duplicate(session) } }
        edit(session)
    }

    @ViewBuilder private func edit(_ session: Session) -> some View {
        Button("Cambiar nombre", systemImage: "pencil") { name = session.name; renaming = session }
        Button("Borrar", systemImage: "trash", role: .destructive) { deleting = session }
    }

    private func create() { name = ""; isCreating = true }

    func open(_ session: Session, startsLive: Bool = false) {
        broadcast = Broadcast(session: session, startsLive: startsLive) { [library] in library.save($0) }
    }

    func showLink(_ session: Session) { linked = session }

    private func cleaned(_ text: String, or fallback: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? fallback : text
    }

    private func isPresent<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}

private struct SessionRow: View {
    let session: Session

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: "video.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text(session.name).font(.body.weight(.medium))
                Text(session.lastUsed.formatted(.dateTime.day().month().hour().minute())).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(session.lastDuration.map { AirTime($0).text } ?? "Nueva").font(.body).monospacedDigit()
                Text(session.video.label).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

extension Broadcast: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

extension VideoSettings {
    var label: String { "\(resolution.label) · \(fps) fps" }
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
