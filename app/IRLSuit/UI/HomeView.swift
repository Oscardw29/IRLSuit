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
    @State private var report: URL?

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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Nueva sesión", systemImage: "plus") { create() }.tint(.white)
                }
            }
            .navigationDestination(isPresented: $showsAll) { all }
        }
        .task {
            report = Demo.isActive ? Demo.report : Diary.shared.report()
            await library.load()
            await Demo.open(self)
        }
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
                if let report { crashNotice(report) }
                BatteryCard()
                panel(latest)
                if latest.lastDuration == nil { connectNotice(latest) }
                sessions
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private func crashNotice(_ report: URL) -> some View {
        HStack(spacing: 14) {
            IconTile(symbol: "exclamationmark.triangle.fill", color: .accentPink)
            VStack(alignment: .leading, spacing: 4) {
                Text("IRLSuit se cerró sola").font(.headline)
                Text("El informe dice qué estaba haciendo. No lleva enlaces ni mensajes.").font(.footnote).foregroundStyle(.white.opacity(0.7))
                HStack(spacing: 18) {
                    ShareLink("Enviar informe", item: report).labelStyle(.titleOnly)
                    Button("Ahora no") { Diary.shared.forgetUnexpectedEnd(); self.report = nil }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentPink).frame(minHeight: 40)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 6)
        .card()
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

    @ViewBuilder private var sessions: some View {
        HStack {
            Text("Sesiones").font(.title3.bold())
            Spacer()
            if library.sessions.count > 1 {
                Button("Ver todas") { showsAll = true }.font(.subheadline.weight(.medium)).foregroundStyle(Color.accentPink).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 4).padding(.top, 6)
        let landscapes = Covers.placeholders(library.sessions.prefix(5).map(\.id))
        ForEach(library.sessions.prefix(5)) { session in
            SessionCard(session: session, landscape: landscapes[session.id] ?? "PaisajeNieve") { menu(session) }
                .onTapGesture { open(session) }
                .contextMenu { menu(session) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(session.name)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { open(session) }
        }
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

    func showAll() { showsAll = true }

    func showLink(_ session: Session) { linked = session }

    private func cleaned(_ text: String, or fallback: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? fallback : text
    }

    private func isPresent<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}

/// Batería restante en letras de vidrio, y para cuánto directo alcanza.
private struct BatteryCard: View {
    private let battery = Battery.shared

    var body: some View {
        let percent = "\(Int((battery.level * 100).rounded()))%"
        PictureCard(title: percent, note: note, height: 196) {
            Image("PaisajeDunas").resizable().scaledToFill()
                .saturation(battery.level < 0.2 && !battery.isCharging ? 0.25 : 1)
        } corner: {
            Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 34, height: 34).glassEffect(.clear.tint(.black.opacity(0.18)), in: .circle)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Batería al \(percent). \(note)")
    }

    private var note: String {
        if battery.isCharging { return "Cargando" }
        if let hours = battery.hoursLeft { return "Unas \(BatteryForecast.text(hours: hours)) al aire" }
        return battery.level < 0.2 ? "Batería baja" : "Batería"
    }

    private var symbol: String {
        if battery.isCharging { return "bolt.fill" }
        return switch battery.level {
        case ..<0.13: "battery.0percent"
        case ..<0.38: "battery.25percent"
        case ..<0.63: "battery.50percent"
        case ..<0.88: "battery.75percent"
        default: "battery.100percent"
        }
    }
}

/// Una sesión con su último fotograma de fondo.
private struct SessionCard<Options: View>: View {
    let session: Session
    let landscape: String
    @ViewBuilder let options: Options
    @State private var cover: UIImage?

    var body: some View {
        PictureCard(title: session.name, note: note, height: 176) {
            Group {
                if let cover { Image(uiImage: cover).resizable().scaledToFill() } else { Image(landscape).resizable().scaledToFill() }
            }
        } corner: {
            Menu { options } label: {
                Image(systemName: "ellipsis").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 34, height: 34).glassEffect(.clear.tint(.black.opacity(0.18)).interactive(), in: .circle)
                    .padding(5).contentShape(.rect).padding(-5)
            }
            .accessibilityLabel("Opciones de \(session.name)")
        }
        .task(id: session.lastUsed) { cover = await Covers.load(session.id) }
    }

    private var note: String {
        guard let duration = session.lastDuration else { return "Nueva" }
        return "\(AirTime(duration).text) · \(session.lastUsed.formatted(.relative(presentation: .named)))"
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
            .multilineTextAlignment(.trailing)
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
