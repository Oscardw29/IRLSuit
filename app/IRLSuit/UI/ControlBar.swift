import IRLSuitCore
import SwiftUI

/// Los controles del visor: la cámara en uso asoma detrás de las acciones.
struct ControlBar: View {
    let broadcast: Broadcast
    let openCameras: () -> Void
    /// Abre la pantalla dividida, en una pestaña concreta si se eligió.
    let openTabs: (Panel?) -> Void

    @State private var zoomStart: Double?
    @State private var showsTabs = false
    @State private var picked: Int?
    @State private var width: CGFloat = 0
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        let muted = broadcast.engine.isMuted
        let camera = broadcast.isCameraOn
        let isRunning = broadcast.engine.isRunning
        TabbedPanel(isLit: isRunning, isOverVideo: true, openTab: openCameras) { tab } actions: {
            Button { broadcast.toggleMute() } label: {
                ActionLabel(title: muted ? "Activar" : "Silenciar", symbol: muted ? "mic.slash.fill" : "mic.fill", kind: muted ? .off : .quiet)
            }
            .accessibilityLabel(muted ? "Activar micrófono" : "Silenciar")
            Button { broadcast.toggleCamera() } label: {
                ActionLabel(title: "Cámara", symbol: camera ? "video.fill" : "video.slash.fill", kind: camera ? .quiet : .off)
            }
            .accessibilityLabel(camera ? "Apagar cámara" : "Encender cámara")
            swap
            if broadcast.session.isChatTransparent { tabs }
            Button { Task { await broadcast.toggleLive() } } label: {
                ActionLabel(title: isRunning ? "Detener" : "Transmitir", symbol: isRunning ? "phone.down.fill" : "phone.fill", kind: .main)
            }
            .accessibilityLabel(isRunning ? "Detener transmisión" : "Empezar a transmitir")
            .sensoryFeedback(.impact, trigger: isRunning)
        }
        .buttonStyle(PressableStyle())
        .frame(maxWidth: height == .compact ? 400 : 480)
        .coordinateSpace(.named("controles"))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .overlay(alignment: .top) {
            ZStack(alignment: .bottom) {
                if let zoom = broadcast.liveZoom { ZoomWheel(zoom: zoom, range: broadcast.limits.zoom).transition(.opacity) }
                if showsTabs { strip.transition(pop) }
            }
            .alignmentGuide(.top) { $0[.bottom] + 12 }
            .allowsHitTesting(false)
            .animation(.smooth(duration: 0.35), value: broadcast.liveZoom == nil)
        }
    }

    private var pop: AnyTransition { .scale(scale: 0.92, anchor: .bottom).combined(with: .opacity) }

    /// Tocar cambia de cámara; mantener y deslizar hace zoom.
    private var swap: some View {
        ActionLabel(title: "Cambiar", symbol: "arrow.left.arrow.right", kind: zoomStart == nil ? .quiet : .off)
            .modifier(PressGesture(space: "controles", slidingHolds: true) {
                Task { await broadcast.swapCamera() }
            } onHold: {
                withAnimation(.snappy(duration: 0.25)) { zoomStart = broadcast.zoom }
            } onMove: { value, _ in
                guard let zoomStart else { return }
                broadcast.dragZoom(to: ZoomDrag.value(from: zoomStart, translation: value.translation.width, range: broadcast.limits.zoom))
            } onRelease: { _ in
                broadcast.endZoom()
                withAnimation(.smooth(duration: 0.3)) { zoomStart = nil }
            })
            .accessibilityLabel("Cambiar entre tus dos cámaras")
            .accessibilityHint("Mantén presionado y desliza para hacer zoom")
            .accessibilityValue("Zoom \(broadcast.zoom.formatted(.number.precision(.fractionLength(1)))) por")
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = direction == .increment ? 30 : -30
                broadcast.dragZoom(to: ZoomDrag.value(from: broadcast.zoom, translation: step, range: broadcast.limits.zoom))
                broadcast.endZoom()
            }
    }

    // MARK: - Pestañas, con el chat sobre la cámara

    private var itemWidth: CGFloat { min(82, (width - 8) / CGFloat(max(broadcast.session.tabs.count, 1))) }

    private var tabs: some View {
        ActionLabel(title: "Pestañas", symbol: "square.on.square", kind: showsTabs ? .off : .quiet)
            .modifier(PressGesture(space: "controles") {
                openTabs(nil)
            } onHold: {
                picked = nil
                withAnimation(.snappy(duration: 0.25)) { showsTabs = true }
            } onMove: { value, isHeld in
                // Volver al botón, o subir el dedo más allá de la fila, es arrepentirse.
                guard isHeld, hypot(value.translation.width, value.translation.height) > 14, value.location.y > -170 else { return picked = nil }
                picked = TabStrip.index(x: value.location.x, center: width / 2, itemWidth: itemWidth, count: broadcast.session.tabs.count)
            } onRelease: { release in
                let tabs = broadcast.session.tabs
                if release == .held, let picked, tabs.indices.contains(picked) { openTabs(tabs[picked]) }
                withAnimation(.smooth(duration: 0.25)) { showsTabs = false }
            })
            .sensoryFeedback(.selection, trigger: picked)
            .accessibilityHint("Mantén presionado, desliza y suelta para abrir una pestaña")
            .accessibilityActions { ForEach(broadcast.session.tabs) { panel in Button("Abrir \(panel.name)") { openTabs(panel) } } }
    }

    private var strip: some View {
        HStack(spacing: 0) {
            let all = broadcast.session.tabs
            if all.isEmpty { Text("Agrega pestañas en Ajustes → Paneles").font(.footnote).padding(14) }
            ForEach(Array(all.enumerated()), id: \.element.id) { index, panel in
                VStack(spacing: 5) {
                    Image(systemName: panel.symbol).font(.system(size: 18, weight: .medium)).frame(height: 22)
                    Text(panel.name).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                }
                .foregroundStyle(.white)
                .padding(.vertical, 10).padding(.horizontal, 4).frame(width: itemWidth - 4)
                .background { if index == picked { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.accentFill) } }
                .padding(.horizontal, 2)
            }
        }
        .padding(4)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .darkGlass(.rect(cornerRadius: 26))
        .fixedSize()
    }

    private var tab: some View {
        HStack(spacing: 7) {
            Text(CameraCatalog.all.first { $0.id == broadcast.cameraID }?.name ?? "Cámara")
            Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.6))
            Spacer(minLength: 8)
            Text(broadcast.session.video.label)
            if let health = broadcast.engine.health, broadcast.isCameraOn {
                let quality = health.quality(targetFPS: broadcast.session.video.fps)
                Image(systemName: "cellularbars", variableValue: quality.bars).accessibilityLabel(quality.label)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Abre la lista de cámaras")
    }
}

/// Rueda de zoom sin fondo, como la de la cámara del iPhone. Muestra el aumento real, no el del dedo.
private struct ZoomWheel: View {
    let zoom: Double
    let range: ClosedRange<Double>

    private static let radius: CGFloat = 300
    /// Ángulo que ocupa duplicar el aumento.
    private static let turn = 0.36
    private static let marks: [Double] = [0.5, 1, 2, 4, 8, 15]

    var body: some View {
        VStack(spacing: 10) {
            Text("\(zoom, format: .number.precision(.fractionLength(1)))×")
                .font(.title2.bold()).monospacedDigit().foregroundStyle(Color.accentPink)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: Self.radius + 4)
                func point(_ angle: Double, _ distance: CGFloat) -> CGPoint {
                    CGPoint(x: center.x + sin(angle) * distance, y: center.y - cos(angle) * distance)
                }
                func fade(_ angle: Double) -> Double { max(0, 1 - abs(angle) / 0.5) }
                let first = Int((log2(range.lowerBound) * 10).rounded(.up)), last = Int((log2(range.upperBound) * 10).rounded(.down))
                for step in min(first, last)...max(first, last) {
                    let angle = (Double(step) / 10 - log2(zoom)) * Self.turn
                    guard fade(angle) > 0 else { continue }
                    let isMain = step % 10 == 0
                    var tick = Path()
                    tick.move(to: point(angle, Self.radius))
                    tick.addLine(to: point(angle, Self.radius - (isMain ? 15 : 9)))
                    context.stroke(tick, with: .color(.white.opacity((isMain ? 1 : 0.6) * fade(angle))), lineWidth: isMain ? 2 : 1.2)
                }
                for mark in Self.marks where range.contains(mark) {
                    let angle = log2(mark / zoom) * Self.turn
                    guard fade(angle) > 0 else { continue }
                    let label = Text(mark, format: .number).font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(fade(angle)))
                    context.draw(label, at: point(angle, Self.radius - 27))
                }
                var needle = Path()
                needle.move(to: CGPoint(x: center.x, y: 0))
                needle.addLine(to: CGPoint(x: center.x, y: 22))
                context.stroke(needle, with: .color(.accentPink), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            .frame(width: 290, height: 62)
        }
        .shadow(color: .black.opacity(0.75), radius: 3)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

extension Panel {
    /// Ícono según el nombre, para reconocerla de un vistazo.
    var symbol: String {
        let name = name.lowercased()
        let known: [(String, String)] = [
            ("chat", "bubble.left.fill"), ("alert", "star.fill"), ("activ", "bolt.fill"), ("event", "bolt.fill"), ("meta", "flag.fill"),
            ("dona", "heart.fill"), ("músic", "music.note"), ("music", "music.note"), ("obs", "display"), ("stream", "dot.radiowaves.left.and.right"),
        ]
        return known.first { name.contains($0.0) }?.1 ?? "rectangle.on.rectangle"
    }
}

extension StreamHealth.Quality {
    var bars: Double {
        switch self {
        case .good: 1
        case .fair: 0.5
        case .poor: 0.2
        }
    }

    var label: String {
        switch self {
        case .good: "Señal buena"
        case .fair: "Señal regular"
        case .poor: "Señal mala"
        }
    }
}
