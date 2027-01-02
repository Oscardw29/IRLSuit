import IRLSuitCore
import SwiftUI

/// Ajustes de la sesión. Se aplican al momento, sin detener la transmisión.
struct SettingsView: View {
    @Bindable var broadcast: Broadcast
    @State private var page = Demo.settingsPage ?? .video
    @State private var confirmsRenew = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                switch page {
                case .video: video; orientation
                case .camera: camera
                case .audio: audio
                case .obs: obs
                }
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent)
            .safeAreaInset(edge: .top) {
                Picker("Sección", selection: $page) { ForEach(Page.allCases, id: \.self) { Text($0.rawValue) } }
                    .pickerStyle(.segmented).controlSize(.large).padding(.horizontal, 20).padding(.bottom, 4)
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(role: .close) { dismiss() } }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    enum Page: String, CaseIterable { case video = "Video", camera = "Cámara", audio = "Audio", obs = "OBS" }

    /// Pocas opciones a la vista, sin abrir un menú.
    private func segments<T: Hashable>(_ title: String, _ selection: Binding<T>, _ options: [(value: T, name: String)]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
            Picker(title, selection: selection) {
                ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
            }
            .pickerStyle(.segmented).labelsHidden()
        }
        .padding(.vertical, 4)
    }

    // MARK: - Video

    private var video: some View {
        Section {
            segments("Resolución", $broadcast.session.video.resolution, Resolution.allCases.map { ($0, $0.label) })
            segments("Fotogramas por segundo", $broadcast.session.video.fps, [24, 30, 60].map { ($0, "\($0)") })
            segments("Si la red no alcanza", $broadcast.session.video.priority, [(.smooth, "Fluidez"), (.sharp, "Nitidez")])
            Picker("Datos por segundo", selection: $broadcast.session.video.maxKbps) {
                Text("Automático").tag(Int?.none)
                ForEach([2000, 4000, 6000, 8000, 12000, 20000], id: \.self) { Text("Hasta \($0 / 1000) Mbps").tag(Int?.some($0)) }
            }
            Toggle("Estabilización", isOn: $broadcast.session.video.stabilization)
        } header: {
            Text("Video")
        } footer: {
            let policy = SendingPolicy(broadcast.session.video)
            Text("Hasta \(Double(policy.maxKbps) * 3600 / 8 / 1_000_000, format: .number.precision(.fractionLength(1))) GB por hora con buena señal.")
        }
    }

    // MARK: - Cámara

    private var camera: some View {
        Section {
            picker("Cámara A", $broadcast.session.cameras.a)
            picker("Cámara B", $broadcast.session.cameras.b)
            let limits = broadcast.limits
            SliderRow(title: "Zoom", value: Binding(
                get: { min(max(broadcast.cameraSettings.zoom ?? limits.naturalZoom, limits.zoom.lowerBound), limits.zoom.upperBound) },
                set: { broadcast.cameraSettings.zoom = $0 }
            ), range: limits.zoom) { "\($0.formatted(.number.precision(.fractionLength(1))))×" }
            AutoRow(title: "ISO", value: $broadcast.cameraSettings.iso, range: limits.iso, initial: 200) { "\(Int($0))" }
            AutoRow(title: "Exposición", value: $broadcast.cameraSettings.exposure, range: limits.exposure, initial: 1.0 / 60) { "1/\(Int((1 / $0).rounded())) s" }
            AutoRow(title: "Enfoque", value: $broadcast.cameraSettings.focus, range: limits.hasFocus ? 0...1 : nil, initial: 0.8) {
                $0 < 0.34 ? "Cerca" : $0 < 0.67 ? "Medio" : "Lejos"
            }
            AutoRow(title: "Balance de blancos", value: $broadcast.cameraSettings.whiteBalance, range: limits.hasWhiteBalance ? 2500...9000 : nil, initial: 5500) { "\(Int($0)) K" }
        } header: {
            Text("Cámara")
        } footer: {
            Text("El botón de intercambiar alterna entre la A y la B. El resto se guarda para «\(CameraCatalog.all.first { $0.id == broadcast.cameraID }?.name ?? "esta cámara")». Si fijas la ISO o la exposición, la otra deja de ajustarse sola.")
        }
    }

    private func picker(_ title: String, _ selection: Binding<String?>) -> some View {
        Picker(title, selection: selection) {
            ForEach(CameraCatalog.all) { Text($0.name).tag(String?.some($0.id)) }
        }
    }

    // MARK: - Audio

    private var audio: some View {
        Section {
            Picker("Micrófono", selection: $broadcast.session.audio.inputID) {
                Text("Automático").tag(String?.none)
                ForEach(broadcast.microphone.inputs) { Label($0.name, systemImage: $0.symbol).tag(String?.some($0.id)) }
            }
            if broadcast.engine.isRunning {
                LabeledContent("En uso", value: broadcast.microphone.currentInput)
                LevelMeter(microphone: broadcast.microphone)
            }
            SliderRow(title: "Ganancia", value: $broadcast.session.audio.gainDB, range: -20...20) {
                "\($0 > 0.5 ? "+" : "")\(Int($0.rounded())) dB"
            }
            Toggle("Cancelar ruido", isOn: $broadcast.session.audio.noiseSuppression)
            Toggle("Puerta de ruido", isOn: Binding(
                get: { broadcast.session.audio.gateDB != nil },
                set: { broadcast.session.audio.gateDB = $0 ? -45 : nil }
            ))
            if let gate = broadcast.session.audio.gateDB {
                SliderRow(title: "Silenciar por debajo de", value: Binding(get: { gate }, set: { broadcast.session.audio.gateDB = $0 }), range: -70 ... -20) {
                    "\(Int($0.rounded())) dB"
                }
            }
            Picker("Frecuencia", selection: $broadcast.session.audio.sampleRate) {
                ForEach([16000, 44100, 48000], id: \.self) { Text("\(Double($0) / 1000, format: .number) kHz") }
            }
            segments("Latencia", $broadcast.session.audio.latency, AudioSettings.Latency.allCases.map { ($0, $0.label) })
        } header: {
            Text("Audio")
        } footer: {
            Text("En automático usa el micrófono conectado por cable y, si no hay, el del iPhone. «Estable» suma casi un segundo de retraso, pero aguanta mejor una red mala.")
        }
        .onAppear { broadcast.microphone.refreshInputs() }
    }

    // MARK: - Orientación y OBS

    private var orientation: some View {
        Section {
            Toggle("Girar automáticamente", isOn: Binding(get: { !broadcast.session.lockAspect }, set: { broadcast.session.lockAspect = !$0 }))
        } header: {
            Text("Orientación")
        } footer: {
            Text("Apagado, la imagen conserva su forma actual aunque gires el iPhone, y sigue derecha.")
        }
    }

    @ViewBuilder private var obs: some View {
        LinkSection(session: broadcast.session)
        Section {
            Picker("Duración del fade", selection: $broadcast.session.fadeMilliseconds) {
                Text("Sin fade").tag(0)
                ForEach([300, 500, 1000, 2000], id: \.self) { Text("\(Double($0) / 1000, format: .number) s").tag($0) }
            }
            Button("Crear un enlace nuevo", role: .destructive) { confirmsRenew = true }
                .disabled(broadcast.engine.isRunning)
                .confirmationDialog("¿Crear un enlace nuevo?", isPresented: $confirmsRenew, titleVisibility: .visible) {
                    Button("Crear enlace nuevo", role: .destructive) { broadcast.renewLink() }
                } message: {
                    Text("El enlace actual deja de funcionar y tendrás que pegar el nuevo en OBS.")
                }
        } header: {
            Text("OBS")
        } footer: {
            Text(broadcast.engine.isRunning ? "Para cambiar el enlace, detén la transmisión." : "Si cambias el fade, vuelve a pegar el enlace en OBS.")
        }
    }
}

/// Aparte, para que el medidor no redibuje todo el formulario diez veces por segundo.
private struct LevelMeter: View {
    let microphone: MicrophoneController
    var body: some View { ProgressView(value: Double(microphone.level)) { Text("Nivel") } }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title) { Text(format(value)).monospacedDigit() }
            if range.lowerBound < range.upperBound {
                Slider(value: $value, in: range).tint(.white).accessibilityLabel(title).accessibilityValue(format(value))
            }
        }
    }
}

/// Un ajuste con botón Auto; al apagarlo aparece el control manual.
private struct AutoRow: View {
    let title: String
    @Binding var value: Double?
    /// `nil` si esta cámara no lo permite.
    let range: ClosedRange<Double>?
    let initial: Double
    let format: (Double) -> String

    var body: some View {
        if let range {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                    Spacer()
                    if let value { Text(format(value)).foregroundStyle(.secondary).monospacedDigit() }
                    Toggle("Auto", isOn: Binding(
                        get: { value == nil },
                        set: { value = $0 ? nil : min(max(initial, range.lowerBound), range.upperBound) }
                    ))
                    .toggleStyle(.button).buttonBorderShape(.capsule)
                    .accessibilityLabel("\(title) automático")
                }
                if let current = value {
                    Slider(value: Binding(get: { current }, set: { value = $0 }), in: range)
                        .tint(.white)
                        .accessibilityLabel(title).accessibilityValue(format(current))
                }
            }
        } else {
            LabeledContent(title, value: "No disponible en esta cámara").foregroundStyle(.secondary)
        }
    }
}
