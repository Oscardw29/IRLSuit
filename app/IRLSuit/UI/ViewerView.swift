import AVFoundation
import IRLSuitCore
import SwiftUI

/// El visor: la imagen exacta que recibe OBS, con los controles encima.
struct ViewerView: View {
    let broadcast: Broadcast

    @State private var showsControls = true
    @State private var showsSettings = Demo.showsSettings
    @State private var showsDetails = false
    @State private var confirmsExit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            PreviewView(layer: broadcast.sink.preview)
                .ignoresSafeArea()
                .overlay { if !broadcast.isCameraOn { cameraOff } }
                .contentShape(.rect)
                .onTapGesture { withAnimation(.smooth(duration: 0.25)) { showsControls.toggle() } }
                .accessibilityLabel("Imagen que recibe OBS")
                .accessibilityHint(showsControls ? "Toca para ocultar los controles" : "Toca para mostrar los controles")
                .accessibilityAddTraits(.isButton)
            if showsControls { controls.transition(.opacity) }
        }
        .environment(\.colorScheme, .dark)
        .persistentSystemOverlays(showsControls ? .automatic : .hidden)
        .statusBarHidden(!showsControls)
        .task { await broadcast.open() }
        .onDisappear { Task { await broadcast.close() } }
        .onChange(of: scenePhase) { _, phase in broadcast.sceneChanged(isActive: phase != .background) }
        .sheet(isPresented: $showsSettings) { SettingsView(broadcast: broadcast) }
        .confirmationDialog("Estás transmitiendo", isPresented: $confirmsExit, titleVisibility: .visible) {
            Button("Detener y salir", role: .destructive) { dismiss() }
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                Button("Volver a sesiones", systemImage: "chevron.left") {
                    if broadcast.engine.isRunning { confirmsExit = true } else { dismiss() }
                }
                .labelStyle(.iconOnly).font(.headline).foregroundStyle(.white).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                Spacer()
                StatusPill(broadcast: broadcast, isExpanded: $showsDetails)
            }
            ForEach(warnings, id: \.self) { text in
                Label(text, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.medium)).padding(.horizontal, 16).padding(.vertical, 10)
                    .glassEffect(.regular.tint(.orange.opacity(0.35)))
            }
            Spacer()
            ControlBar(broadcast: broadcast) { showsSettings = true }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var warnings: [String] {
        var texts: [String] = []
        if broadcast.engine.isRunning {
            switch broadcast.microphone.status {
            case .busy: texts.append("Micrófono ocupado por una llamada u otra app")
            case .denied: texts.append("Sin permiso de micrófono. Actívalo en Ajustes del iPhone")
            case .replaced(let lost): texts.append("Se desconectó \(lost). Uso el micrófono del iPhone")
            case .off, .working: break
            }
        }
        if broadcast.isCameraInterrupted { texts.append("iOS pausó la cámara. Vuelve sola en cuanto la libere") }
        if let notice = broadcast.notice { texts.append(notice) }
        return texts
    }

    private var cameraOff: some View {
        ZStack {
            Color.black.opacity(0.75)
            Label("Cámara apagada", systemImage: "video.slash.fill").font(.title3.weight(.semibold)).foregroundStyle(.white)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Estado, tiempo al aire y calidad; al tocarlo muestra los datos técnicos.
private struct StatusPill: View {
    let broadcast: Broadcast
    @Binding var isExpanded: Bool

    var body: some View {
        Button { withAnimation(.smooth) { isExpanded.toggle() } } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(color).frame(width: 9, height: 9)
                    title.font(.subheadline.weight(.semibold)).monospacedDigit()
                    if let health, isLive, broadcast.isCameraOn { Image(systemName: bars(health)).font(.footnote).accessibilityLabel(quality(health)) }
                }
                if isExpanded, let health {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                        line("Imagen", "\(health.width)×\(health.height) · \(Int(health.fps)) fps")
                        line("Red", health.availableKbps.map { "\($0 / 1000).\($0 % 1000 / 100) Mbps · \(health.roundTrip) ms" } ?? "\(health.roundTrip) ms")
                        line("Freno", limit(health))
                        line("iPhone", temperature)
                        line("Datos", ByteCountFormatter.string(fromByteCount: health.sentBytes, countStyle: .decimal))
                    }
                    .font(.footnote).monospacedDigit()
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 44)
        }
        .foregroundStyle(.white)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
    }

    private var health: StreamHealth? { broadcast.engine.health ?? Demo.health }

    private var isLive: Bool { if case .live = broadcast.engine.state { true } else { false } }

    @ViewBuilder private var title: some View {
        switch broadcast.engine.state {
        case .idle: Text("Sin transmitir")
        case .connecting: Text("Conectando…")
        case .waitingForOBS: Text("Esperando a OBS")
        case .live(let since): Text(since, style: .timer)
        case .reconnecting: Text("Reconectando…")
        }
    }

    private var color: Color {
        switch broadcast.engine.state {
        case .idle: .gray
        case .connecting, .waitingForOBS, .reconnecting: .orange
        case .live: .red
        }
    }

    private func line(_ name: String, _ value: String) -> some View {
        GridRow { Text(name).foregroundStyle(.secondary); Text(value) }
    }

    private func bars(_ health: StreamHealth) -> String {
        switch health.quality(targetFPS: broadcast.session.video.fps) {
        case .good: "wifi"
        case .fair: "wifi.exclamationmark"
        case .poor: "wifi.slash"
        }
    }

    private func quality(_ health: StreamHealth) -> String {
        switch health.quality(targetFPS: broadcast.session.video.fps) {
        case .good: "Señal buena"
        case .fair: "Señal regular"
        case .poor: "Señal mala"
        }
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
