import AVFoundation
import IRLSuitCore
import SwiftUI

/// El visor: la imagen exacta que recibe OBS, con los controles y los paneles encima.
struct ViewerView: View {
    enum PanelMode: Equatable { case hidden, bubble, split }

    let broadcast: Broadcast

    @State private var showsControls = true
    @State private var showsSettings = Demo.showsSettings
    @State private var showsCameras = Demo.showsCameras
    @State private var showsDetails = false
    @State private var confirmsExit = false
    @State private var mode = Demo.panelMode
    @State private var tabID: UUID?
    @GestureState private var dividerRatio: Double?
    @State private var controlsHeight: CGFloat = 150
    @State private var keyboard: CGFloat = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { outer in
            GeometryReader { inner in stage(inner.size, outer.safeAreaInsets) }.ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .background(.black)
        .persistentSystemOverlays(showsControls ? .automatic : .hidden)
        .statusBarHidden(!showsControls)
        .task {
            await broadcast.open()
            await broadcast.startIfAsked()
            await Demo.pretend(broadcast)
        }
        .onDisappear { Task { await broadcast.close() } }
        .onChange(of: scenePhase) { _, phase in broadcast.sceneChanged(isActive: phase != .background) }
        .onChange(of: broadcast.session.isChatTransparent) { mode = .hidden }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let screen = (note.object as? UIScreen)?.bounds.height ?? frame.maxY
            withAnimation(.smooth(duration: 0.25)) { keyboard = max(0, screen - frame.minY) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            let chat = broadcast.session.isChatTransparent ? broadcast.session.panels.first?.id : nil
            broadcast.panels.release(except: [mode == .hidden ? nil : tab?.id, chat].compactMap { $0 })
        }
        .sheet(isPresented: $showsSettings) { SettingsView(broadcast: broadcast) }
        .confirmationDialog("Estás transmitiendo", isPresented: $confirmsExit, titleVisibility: .visible) {
            Button("Detener y salir", role: .destructive) { dismiss() }
        }
    }

    // MARK: - Reparto de la pantalla

    private func stage(_ size: CGSize, _ insets: EdgeInsets) -> some View {
        let isWide = size.width > size.height
        let isSplit = mode == .split
        let isClear = broadcast.session.isChatTransparent
        let parts = SplitLayout(size: size, ratio: dividerRatio ?? broadcast.session.splitRatio)
        let viewer = isSplit ? parts.viewer : CGRect(origin: .zero, size: size)
        let edges = margins(size, insets, isWide: isWide, isSplit: isSplit)
        let bubble = bubbleFrame(size, insets, isWide: isWide)
        let hasLeftPiece = isWide && !isSplit && (mode == .bubble || isClear)
        return ZStack(alignment: .topLeading) {
            Color.black
            image.frame(width: viewer.width, height: viewer.height).clipped().offset(x: viewer.minX, y: viewer.minY)
            if isClear, let chat = broadcast.session.panels.first {
                clearChat(chat, clearFrame(viewer, edges, isWide: isWide, isSplit: isSplit))
            }
            if broadcast.session.guides.showsInfo, !showsCameras {
                StreamInfo(broadcast: broadcast)
                    .padding(.top, edges.top + (showsControls ? 54 : 4)).padding(.trailing, edges.trailing + 2)
                    // En horizontal, el círculo del chat descansa en ese mismo borde.
                    .padding(.trailing, isWide && !isSplit && !isClear && broadcast.session.chatSpot.isRight ? 62 : 0)
                    .frame(width: viewer.width, height: viewer.height, alignment: .topTrailing)
                    .offset(x: viewer.minX, y: viewer.minY)
            }
            if showsControls, !showsCameras {
                controls(alignment: hasLeftPiece ? .trailing : .center, width: hasLeftPiece ? size.width - bubble.maxX - edges.trailing - 20 : nil)
                    .environment(\.usesCompactActions, isSplit)
                    .padding(edges)
                    .frame(width: viewer.width, height: viewer.height)
                    .offset(x: viewer.minX, y: viewer.minY)
                    .transition(.opacity)
            }
            if mode != .hidden {
                panelView(lifted(isSplit ? parts.panel : bubble, size, insets), insets, isWide: isWide)
                    .transition(.scale(scale: 0.94, anchor: .bottom).combined(with: .opacity))
            }
            if isSplit, keyboard == 0 { divider(parts, size, isWide: isWide) }
            if !isClear, !isSplit, !showsCameras {
                FloatingChat(size: size, area: circleArea(size, insets, isWide: isWide), bubble: mode == .bubble ? lifted(bubble, size, insets) : nil,
                             spot: Bindable(broadcast).session.chatSpot, others: Array(broadcast.session.tabs.dropFirst())) {
                    tabID = broadcast.session.tabs.first?.id
                    change(to: mode == .bubble ? .hidden : .bubble)
                } open: { panel in
                    tabID = panel.id
                    change(to: .bubble)
                }
                .opacity(showsControls ? 1 : 0.55)
            }
            if showsCameras {
                CameraDial(cameras: CameraCatalog.all, current: broadcast.cameraID, insets: insets) { id in
                    closeCameras()
                    Task { await broadcast.select(id) }
                } close: { closeCameras() }
                .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(.named("visor"))
    }

    private func panelView(_ frame: CGRect, _ insets: EdgeInsets, isWide: Bool) -> some View {
        let isSplit = mode == .split
        let isClear = broadcast.session.isChatTransparent
        return PanelContainer(broadcast: broadcast, isSplit: isSplit, panel: tab) { tabID = $0.id } expand: {
            change(to: .split)
        } close: {
            change(to: isSplit && !isClear ? .bubble : .hidden)
        }
        .padding(.top, isSplit && isWide ? insets.top : 0)
        .padding(.leading, isSplit && isWide ? insets.leading : 0)
        .padding(.bottom, isSplit && keyboard == 0 ? insets.bottom : 0)
        .background(isSplit ? Color(white: 0.05) : .clear)
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
    }

    private var tab: Panel? {
        let tabs = broadcast.session.tabs
        return tabs.first { $0.id == tabID } ?? tabs.first
    }

    private func change(to new: PanelMode) {
        if new == .hidden { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        withAnimation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.12)) { mode = new }
    }

    private func margins(_ size: CGSize, _ insets: EdgeInsets, isWide: Bool, isSplit: Bool) -> EdgeInsets {
        EdgeInsets(top: max(insets.top, isWide ? 6 : 0) + 8,
                   leading: isSplit && isWide ? 16 : max(insets.leading, 0) + (isWide ? 0 : 14),
                   bottom: isSplit && !isWide ? 16 : max(insets.bottom, 8) + (isWide ? 0 : 8),
                   trailing: isWide ? max(insets.trailing, 16) : 14)
    }

    private func bubbleFrame(_ size: CGSize, _ insets: EdgeInsets, isWide: Bool) -> CGRect {
        if isWide {
            let top = max(insets.top, 6) + 60
            return CGRect(x: max(insets.leading, 16), y: top, width: 330, height: size.height - top - max(insets.bottom, 12))
        }
        let top = size.height * 0.38
        return CGRect(x: 14, y: top, width: size.width - 28, height: size.height - insets.bottom - 8 - controlsHeight - 14 - top)
    }

    private func clearFrame(_ viewer: CGRect, _ edges: EdgeInsets, isWide: Bool, isSplit: Bool) -> CGRect {
        let isBeside = isWide && !isSplit
        let bottom = viewer.maxY - edges.bottom - (showsControls && !isBeside ? controlsHeight + 12 : 0)
        let height = min(isSplit ? 150 : 240, viewer.height * (isWide ? 0.62 : 0.4))
        let width = isBeside ? 330 : viewer.width - edges.leading - (isSplit ? 16 : 70)
        return CGRect(x: viewer.minX + edges.leading, y: bottom - height, width: max(width, 120), height: height)
    }

    private func circleArea(_ size: CGSize, _ insets: EdgeInsets, isWide: Bool) -> CGRect {
        let top = insets.top + 62
        // En horizontal, con el globo abierto los botones pasan a la derecha: el círculo queda por encima.
        let bottom = isWide && mode != .bubble ? max(insets.bottom, 12) : insets.bottom + controlsHeight + 20
        // En horizontal se aparta de la isla y de las esquinas.
        let side = isWide ? max(insets.leading, insets.trailing) * 0.6 : 0
        return CGRect(x: side, y: top, width: size.width - side * 2, height: max(size.height - top - bottom, FloatingSpot.diameter))
    }

    /// Sube el panel para que el teclado no lo tape. La cámara no cambia.
    private func lifted(_ frame: CGRect, _ size: CGSize, _ insets: EdgeInsets) -> CGRect {
        guard keyboard > 0 else { return frame }
        let bottom = min(frame.maxY, size.height - keyboard - 6)
        let top = min(frame.minY, max(insets.top + 8, bottom - 300))
        return CGRect(x: frame.minX, y: top, width: frame.width, height: max(bottom - top, 120))
    }

    private func divider(_ parts: SplitLayout, _ size: CGSize, isWide: Bool) -> some View {
        Capsule().fill(.white.opacity(0.55))
            .frame(width: isWide ? 5 : 44, height: isWide ? 44 : 5)
            .frame(width: isWide ? 30 : size.width * 0.6, height: isWide ? size.height * 0.6 : 30)
            .contentShape(.rect)
            .position(x: isWide ? parts.viewer.minX : size.width / 2, y: isWide ? size.height / 2 : parts.viewer.maxY)
            .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("visor"))
                .updating($dividerRatio) { value, ratio, _ in ratio = SplitLayout.ratio(at: value.location, in: size) }
                .onEnded { broadcast.session.splitRatio = SplitLayout.ratio(at: $0.location, in: size) })
            .accessibilityElement()
            .accessibilityLabel("Divisor")
            .accessibilityValue("Panel al \(Int(broadcast.session.splitRatio * 100)) por ciento")
            .accessibilityAdjustableAction { direction in
                let ratio = broadcast.session.splitRatio + (direction == .increment ? 0.08 : -0.08)
                broadcast.session.splitRatio = SplitLayout.clamp(ratio, in: size)
            }
    }

    /// El chat sobre la cámara. Deja pasar los toques: es para leer.
    private func clearChat(_ chat: Panel, _ frame: CGRect) -> some View {
        let page = broadcast.panels.page(for: chat)
        return ZStack(alignment: .bottomLeading) {
            WebContainer(view: page.view)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.25)], startPoint: .top, endPoint: .bottom))
                .allowsHitTesting(false)
            switch page.state {
            case .ready, .loading: EmptyView()
            case .empty: Text("Pega el enlace de tu chat en Ajustes → Paneles").modifier(ClearNote())
            case .failed(let reason):
                Button { page.load() } label: { Text("\(reason) \(Text("Reintentar").foregroundStyle(Color.accentPink))").modifier(ClearNote()) }
                    .buttonStyle(PressableStyle())
            }
        }
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
    }

    private struct ClearNote: ViewModifier {
        func body(content: Content) -> some View {
            content.font(.subheadline.weight(.semibold)).foregroundStyle(.white).multilineTextAlignment(.leading)
                .padding(.horizontal, 15).padding(.vertical, 10).darkGlass(.rect(cornerRadius: 20))
        }
    }

    private func closeCameras() { withAnimation(.smooth(duration: 0.3)) { showsCameras = false } }

    private var image: some View {
        PreviewView(layer: broadcast.sink.preview)
            // Solo en el iPhone: OBS recibe el cambio limpio.
            .keyframeAnimator(initialValue: Swipe.still, trigger: broadcast.cameraID) { view, swipe in
                view.blur(radius: reduceMotion ? 0 : swipe.blur).scaleEffect(reduceMotion ? 1 : 1 + swipe.blur / 90)
                    .offset(x: reduceMotion ? 0 : swipe.x)
            } keyframes: { _ in
                KeyframeTrack(\.blur) {
                    CubicKeyframe(26, duration: 0.2)
                    CubicKeyframe(0, duration: 0.32)
                }
                KeyframeTrack(\.x) {
                    CubicKeyframe(-46, duration: 0.18)
                    MoveKeyframe(46)
                    CubicKeyframe(0, duration: 0.3)
                }
            }
            .overlay { if !broadcast.isCameraOn { cameraOff } }
            .overlay { ViewerGuides(guides: broadcast.session.guides, aspect: broadcast.imageAspect) }
            .overlay { if showsControls { shade } }
            .contentShape(.rect)
            .onTapGesture { withAnimation(.smooth(duration: 0.25)) { showsControls.toggle() } }
            .accessibilityLabel(broadcast.isCameraOn ? "Imagen que recibe OBS" : "Cámara apagada. Solo la ves tú")
            .accessibilityHint(showsControls ? "Toca para ocultar los controles" : "Toca para mostrar los controles")
            .accessibilityAddTraits(.isButton)
    }

    private struct Swipe {
        var blur = 0.0
        var x = 0.0
        static let still = Swipe()
    }

    /// Oscurece solo donde hay controles.
    private var shade: some View {
        LinearGradient(stops: [
            .init(color: .black.opacity(0.5), location: 0), .init(color: .clear, location: 0.18),
            .init(color: .clear, location: 0.68), .init(color: .black.opacity(0.55), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
    }

    private func controls(alignment: HorizontalAlignment, width: CGFloat?) -> some View {
        VStack(alignment: alignment, spacing: 12) {
            HStack(alignment: .top) {
                round("Volver a sesiones", "chevron.left") {
                    if broadcast.engine.isRunning { confirmsExit = true } else { dismiss() }
                }
                Spacer(minLength: 6)
                StatusPill(broadcast: broadcast, isExpanded: $showsDetails)
                Spacer(minLength: 6)
                round("Ajustes", "slider.horizontal.3") { showsSettings = true }
            }
            ForEach(warnings, id: \.self) { text in
                Label { Text(text) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.accentPink) }
                    .font(.subheadline.weight(.medium)).padding(.horizontal, 16).padding(.vertical, 11)
                    .darkGlass(.rect(cornerRadius: 22))
                    .frame(maxWidth: width)
            }
            Spacer(minLength: 0)
            ControlBar(broadcast: broadcast) {
                withAnimation(.smooth(duration: 0.3)) { showsCameras = true }
            } openTabs: { panel in
                if let panel { tabID = panel.id }
                change(to: mode == .split && panel == nil ? .hidden : .split)
            }
            .frame(maxWidth: width)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlsHeight = $0 }
        }
    }

    private func round(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol, action: action)
            .buttonStyle(PressableStyle()).labelStyle(.iconOnly).font(.headline).foregroundStyle(.white)
            .frame(width: 44, height: 44).darkGlass(.circle).contentShape(.circle)
    }

    private var warnings: [String] {
        var texts: [String] = []
        if broadcast.engine.isRunning {
            switch broadcast.microphone.status {
            case .busy: texts.append("Micrófono ocupado por una llamada u otra app. Vuelve solo al terminar")
            case .denied: texts.append("Sin permiso de micrófono. Actívalo en Ajustes del iPhone")
            case .replaced(let lost): texts.append("Se desconectó \(lost). Uso el micrófono del iPhone")
            case .off, .working: break
            }
            if broadcast.microphone.isSilent { texts.append("No llega sonido de «\(broadcast.microphone.currentInput)». Comprueba que esté encendido") }
        }
        if broadcast.isCameraInterrupted { texts.append("iOS pausó la cámara. Vuelve sola en cuanto la libere") }
        if let notice = broadcast.notice { texts.append(notice) }
        return texts
    }

    private var cameraOff: some View {
        ZStack {
            // Tú sigues viendo para encuadrar; OBS no recibe nada.
            Color.black.opacity(0.58)
            VStack(spacing: 6) {
                Label("Cámara apagada", systemImage: "video.slash.fill").font(.headline)
                Text("Solo la ves tú").font(.subheadline).foregroundStyle(.white.opacity(0.75))
            }
            .foregroundStyle(.white).shadow(color: .black.opacity(0.7), radius: 5)
            .offset(y: 62) // deja libre el nivelador
        }
        .allowsHitTesting(false)
    }
}

/// Estado y tiempo al aire; al tocarlo muestra los datos técnicos.
private struct StatusPill: View {
    let broadcast: Broadcast
    @Binding var isExpanded: Bool

    var body: some View {
        Button { withAnimation(.smooth) { isExpanded.toggle() } } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    title.font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1)
                }
                if isExpanded {
                    if let health = broadcast.engine.health { details(health) } else {
                        Text("Aquí verás los datos de la conexión cuando transmitas.").font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: 200, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 17).padding(.vertical, 11).frame(minHeight: 44)
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .darkGlass(.rect(cornerRadius: 22))
        .accessibilityHint(isExpanded ? "Oculta los datos de la conexión" : "Muestra los datos de la conexión")
    }

    @ViewBuilder private var title: some View {
        switch broadcast.engine.state {
        case .idle: Text("Sin transmitir")
        case .connecting: Text("Conectando…")
        case .waitingForOBS: Text("Esperando a OBS")
        case .live(let since): Text("Al aire \(Text(since, style: .timer))")
        case .reconnecting: Text("Reconectando…")
        }
    }

    private var color: Color {
        switch broadcast.engine.state {
        case .idle: .gray
        case .connecting, .waitingForOBS, .reconnecting: .orange
        case .live: .accentRed
        }
    }

    private func details(_ health: StreamHealth) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
            line("Imagen", "\(health.width)×\(health.height) · \(Int(health.fps)) fps")
            line("Red", health.availableKbps.map { "\($0 / 1000).\($0 % 1000 / 100) Mbps · \(health.roundTrip) ms" } ?? "\(health.roundTrip) ms")
            line("Freno", limit(health))
            line("iPhone", temperature)
            line("Datos", ByteCountFormatter.string(fromByteCount: health.sentBytes, countStyle: .decimal))
        }
        .font(.footnote).monospacedDigit()
    }

    private func line(_ name: String, _ value: String) -> some View {
        GridRow { Text(name).foregroundStyle(.secondary); Text(value) }
    }

    private func limit(_ health: StreamHealth) -> String {
        switch health.limit {
        case .none: "Ninguno"
        case .network: "La red"
        case .processor: "El procesador"
        }
    }

    private var temperature: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "Temperatura normal"
        case .fair: "Tibio"
        case .serious: "Caliente"
        case .critical: "Muy caliente"
        @unknown default: "—"
        }
    }
}

private struct PreviewView: UIViewRepresentable {
    let layer: AVSampleBufferDisplayLayer

    final class Host: UIView {
        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.sublayers?.forEach { $0.frame = bounds }
            CATransaction.commit()
        }
    }

    func makeUIView(context: Context) -> Host {
        let view = Host()
        view.layer.addSublayer(layer)
        return view
    }

    func updateUIView(_ view: Host, context: Context) {}
}
