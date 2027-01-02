import IRLSuitCore
import SwiftUI

/// Los controles del visor: la cámara en uso asoma detrás de las cuatro acciones.
struct ControlBar: View {
    let broadcast: Broadcast
    let openCameras: () -> Void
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
            Button { Task { await broadcast.swapCamera() } } label: { ActionLabel(title: "Cambiar", symbol: "arrow.left.arrow.right") }
                .accessibilityLabel("Cambiar entre tus dos cámaras")
            Button { Task { await broadcast.toggleLive() } } label: {
                ActionLabel(title: isRunning ? "Detener" : "Transmitir", symbol: isRunning ? "phone.down.fill" : "phone.fill", kind: .main)
            }
            .accessibilityLabel(isRunning ? "Detener transmisión" : "Empezar a transmitir")
            .sensoryFeedback(.impact, trigger: isRunning)
        }
        .buttonStyle(PressableStyle())
        .frame(maxWidth: height == .compact ? 400 : 480)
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
