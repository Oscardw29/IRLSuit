import AVFoundation
import IRLSuitCore
import SwiftUI

/// El visor: la imagen exacta que recibe OBS, con los controles encima.
struct ViewerView: View {
    let broadcast: Broadcast

    @State private var showsControls = true
    @State private var showsSettings = Demo.showsSettings
    @State private var showsCameras = Demo.showsCameras
    @State private var showsDetails = false
    @State private var confirmsExit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            image
            if showsControls, !showsCameras { controls.transition(.opacity) }
            if showsCameras {
                CameraDial(cameras: CameraCatalog.all, current: broadcast.cameraID) { id in
                    closeCameras()
                    Task { await broadcast.select(id) }
                } close: { closeCameras() }
                .transition(.opacity)
            }
        }
        .persistentSystemOverlays(showsControls ? .automatic : .hidden)
        .statusBarHidden(!showsControls)
        .task {
            await broadcast.open()
            await broadcast.startIfAsked()
            await Demo.pretend(broadcast)
        }
        .onDisappear { Task { await broadcast.close() } }
        .onChange(of: scenePhase) { _, phase in broadcast.sceneChanged(isActive: phase != .background) }
        .sheet(isPresented: $showsSettings) { SettingsView(broadcast: broadcast) }
        .confirmationDialog("Estás transmitiendo", isPresented: $confirmsExit, titleVisibility: .visible) {
            Button("Detener y salir", role: .destructive) { dismiss() }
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
            .ignoresSafeArea()
            .overlay { if !broadcast.isCameraOn { cameraOff } }
            .overlay { if showsControls { shade } }
            .contentShape(.rect)
            .onTapGesture { withAnimation(.smooth(duration: 0.25)) { showsControls.toggle() } }
            .accessibilityLabel("Imagen que recibe OBS")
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
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var controls: some View {
        VStack(spacing: 12) {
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
            }
            Spacer()
            ControlBar(broadcast: broadcast) { withAnimation(.smooth(duration: 0.3)) { showsCameras = true } }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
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
            Color.black.opacity(0.85)
            Label("Cámara apagada", systemImage: "video.slash.fill").font(.title3.weight(.semibold)).foregroundStyle(.white)
        }
        .ignoresSafeArea()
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
