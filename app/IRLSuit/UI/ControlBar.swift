import IRLSuitCore
import SwiftUI

/// Los botones del visor, en el orden del diseño.
struct ControlBar: View {
    let broadcast: Broadcast
    let openSettings: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                let muted = broadcast.engine.isMuted
                round(muted ? "Activar micrófono" : "Silenciar", muted ? "mic.slash.fill" : "mic.fill", isOn: !muted) { broadcast.toggleMute() }
                let camera = broadcast.isCameraOn
                round(camera ? "Apagar cámara" : "Encender cámara", camera ? "video.fill" : "video.slash.fill", isOn: camera) { broadcast.toggleCamera() }
                round("Intercambiar cámara", "arrow.triangle.2.circlepath", isOn: true) { Task { await broadcast.swapCamera() } }
                cameraList
                live
                round("Ajustes", "gearshape.fill", isOn: false, action: openSettings)
            }
        }
        .frame(maxWidth: 520)
    }

    private var cameraList: some View {
        Menu {
            Picker("Cámara", selection: Binding(get: { broadcast.cameraID }, set: { id in Task { await broadcast.select(id) } })) {
                ForEach(CameraCatalog.all) { Text($0.name).tag($0.id) }
            }
        } label: {
            icon("list.bullet", isOn: true, size: 48)
        }
        .accessibilityLabel("Elegir cámara")
    }

    private var live: some View {
        let isRunning = broadcast.engine.isRunning
        return Button { Task { await broadcast.toggleLive() } } label: {
            Image(systemName: isRunning ? "phone.down.fill" : "phone.fill")
                .font(.title2.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .glassEffect(.regular.tint(isRunning ? .red : .on).interactive(), in: .circle)
        }
        .accessibilityLabel(isRunning ? "Detener transmisión" : "Empezar a transmitir")
        .sensoryFeedback(.impact, trigger: isRunning)
    }

    private func round(_ title: String, _ symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { icon(symbol, isOn: isOn, size: 48) }.accessibilityLabel(title)
    }

    private func icon(_ symbol: String, isOn: Bool, size: CGFloat) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .semibold)).foregroundStyle(.white)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .glassEffect(isOn ? .regular.tint(.on).interactive() : .regular.interactive(), in: .circle)
    }
}
