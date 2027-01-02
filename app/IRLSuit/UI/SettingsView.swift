import IRLSuitCore
import SwiftUI

/// Ajustes de la sesión. Se aplican al momento, sin detener la transmisión.
struct SettingsView: View {
    @Bindable var broadcast: Broadcast
    @State private var page = Demo.settingsPage ?? .video
    @State private var confirmsRenew = false
    @State private var edited: Panel?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                switch page {
                case .video: video; orientation; guides
                case .camera: camera
                case .audio: audio
                case .panels: PanelsSection(broadcast: broadcast, edited: $edited)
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
            .toolbar { Button(role: .close) { dismiss() }.tint(.white) }
            .task(id: page) { if page == .camera { await broadcast.watchCamera() } }
            .sheet(item: $edited) { PanelEditor(broadcast: broadcast, panel: $0) }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground {
            ZStack {
                Rectangle().fill(.thinMaterial)
                Color.black.opacity(0.5)
            }
        }
    }

    enum Page: String, CaseIterable { case video = "Video", camera = "Cámara", audio = "Audio", panels = "Paneles", obs = "OBS" }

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
        } footer: {
            let policy = SendingPolicy(broadcast.session.video)
            Text("Hasta \(Double(policy.maxKbps) * 3600 / 8 / 1_000_000, format: .number.precision(.fractionLength(1))) GB por hora con buena señal.\(broadcast.session.video.resolution == .p2160 ? " Para ver el 4K, el lienzo y la fuente de OBS también tienen que ser 3840×2160." : "")")
        }
    }

    // MARK: - Cámara

    @ViewBuilder private var camera: some View {
        Section {
            PresetPicker(chosen: broadcast.cameraSettings.preset ?? .auto) { broadcast.use($0) }
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
        } footer: {
            Text("El cambio es gradual. Después, la cámara se sigue ajustando a la luz.")
        }
        Section {
            let limits = broadcast.limits
            SliderRow(title: "Zoom", value: Binding(
                get: { broadcast.zoom },
                set: { broadcast.cameraSettings.zoom = $0 }
            ), range: limits.zoom) { "\($0.formatted(.number.precision(.fractionLength(1))))×" }
            ExposureRows(broadcast: broadcast)
            AutoRow(title: "Enfoque", value: $broadcast.cameraSettings.focus, range: limits.hasFocus ? 0...1 : nil, initial: 0.8) {
                $0 < 0.34 ? "Cerca" : $0 < 0.67 ? "Medio" : "Lejos"
            }
        }
        Section {
            picker("Cámara A", $broadcast.session.cameras.a)
            picker("Cámara B", $broadcast.session.cameras.b)
        } footer: {
            Text("El botón Cambiar alterna entre la A y la B. El resto se guarda para «\(CameraCatalog.all.first { $0.id == broadcast.cameraID }?.name ?? "esta cámara")». Si fijas la ISO o la exposición, la otra deja de ajustarse sola.")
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
        } footer: {
            Text("En automático usa el micrófono conectado por cable y, si no hay, el del iPhone. «Estable» suma casi un segundo de retraso, pero aguanta mejor una red mala.")
        }
        .onAppear { broadcast.microphone.refreshInputs() }
    }

    // MARK: - Orientación y OBS

    private var orientation: some View {
        Section {
            Toggle("Girar automáticamente", isOn: Binding(get: { !broadcast.session.lockAspect }, set: { broadcast.session.lockAspect = !$0 }))
        } footer: {
            Text("Apagado, la imagen conserva su forma actual aunque gires el iPhone, y sigue derecha.")
        }
    }

    private var guides: some View {
        Section {
            segments("Cuadrícula", $broadcast.session.guides.grid, [(.none, "No"), (.thirds, "Tercios"), (.golden, "Áurea"), (.center, "Centro")])
            Toggle("Nivelador", isOn: $broadcast.session.guides.showsLevel)
            Toggle("Información de la transmisión", isOn: $broadcast.session.guides.showsInfo)
        } footer: {
            Text("Solo las ves tú. La información sale arriba a la derecha: tamaño, fps, kb/s, códec, respuesta y batería.")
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

/// Presets de cámara, uno al lado del otro.
private struct PresetPicker: View {
    let chosen: CameraPreset
    let choose: (CameraPreset) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(CameraPreset.allCases, id: \.self) { preset in
                    let isChosen = preset == chosen
                    Button { choose(preset) } label: {
                        VStack(spacing: 7) {
                            Image(systemName: preset.symbol).font(.system(size: 20, weight: .medium)).frame(height: 24)
                                .foregroundStyle(isChosen ? Color.accentPink : .white.opacity(0.85))
                            Text(preset.name).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(.white)
                        }
                        .frame(width: 78).padding(.vertical, 12)
                        .background(.white.opacity(isChosen ? 0.18 : 0.07), in: .rect(cornerRadius: 20))
                        .overlay { if isChosen { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.2)) } }
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityAddTraits(isChosen ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .sensoryFeedback(.selection, trigger: chosen)
    }
}

extension CameraPreset {
    var name: String {
        switch self {
        case .auto: "Auto"
        case .beach: "Playa"
        case .sunset: "Atardecer"
        case .night: "Noche"
        case .indoor: "Interior"
        case .concert: "Concierto"
        case .sport: "Deporte"
        }
    }

    var symbol: String {
        switch self {
        case .auto: "a.circle"
        case .beach: "beach.umbrella"
        case .sunset: "sunset"
        case .night: "moon.stars"
        case .indoor: "house"
        case .concert: "music.mic"
        case .sport: "figure.run"
        }
    }
}

/// Aparte, para que los valores en vivo no redibujen todo el formulario.
private struct ExposureRows: View {
    let broadcast: Broadcast

    var body: some View {
        let limits = broadcast.limits
        let reading = broadcast.reading
        AutoRow(title: "ISO", value: manual(\.iso, reading?.iso), range: limits.iso, initial: 200) { "\(Int($0))" }
        AutoRow(title: "Exposición", value: manual(\.exposure, reading?.exposure), range: limits.exposure, initial: 1.0 / 60) { "1/\(Int((1 / $0).rounded())) s" }
        AutoRow(title: "Balance de blancos", value: manual(\.whiteBalance, reading?.kelvin), range: limits.hasWhiteBalance ? 2500...9000 : nil, initial: 5500) { "\(Int($0)) K" }
    }

    /// Muestra el valor del preset en uso. Al tocarlo, el preset se retira y queda a mano.
    private func manual(_ key: WritableKeyPath<CameraSettings, Double?>, _ live: Double?) -> Binding<Double?> {
        Binding(get: { broadcast.cameraSettings.preset == nil ? broadcast.cameraSettings[keyPath: key] : live },
                set: { value in broadcast.leavePreset { $0[keyPath: key] = value } })
    }
}

/// Chat transparente y lista de paneles.
private struct PanelsSection: View {
    @Bindable var broadcast: Broadcast
    @Binding var edited: Panel?

    var body: some View {
        Section {
            Toggle("Panel de chat transparente", isOn: $broadcast.session.isChatTransparent)
        } footer: {
            Text("Pone el chat sobre la cámara, sin fondo, y cambia el círculo por el botón Pestañas. Usa el enlace de un chat sin fondo, como el que tienes de fuente en OBS.")
        }
        Section {
            if let chat = broadcast.session.panels.first { row(chat) }
            ForEach(broadcast.session.panels.dropFirst()) { panel in
                row(panel).swipeActions {
                    Button("Quitar", systemImage: "trash") { broadcast.session.panels.removeAll { $0.id == panel.id } }.tint(.red)
                }
            }
            .onMove { from, to in broadcast.session.panels.move(fromOffsets: IndexSet(from.map { $0 + 1 }), toOffset: to + 1) }
            Button("Agregar panel", systemImage: "plus") { edited = Panel(name: "") }.foregroundStyle(Color.accentPink)
        } footer: {
            Text("El primero es el chat. Mantén presionado uno de los otros para cambiar su orden. No suenan, para no colarse en tu micrófono.")
        }
    }

    private func row(_ panel: Panel) -> some View {
        Button { edited = panel } label: {
            HStack(spacing: 12) {
                Image(systemName: panel.symbol).foregroundStyle(.white.opacity(0.8)).frame(width: 26)
                Text(panel.name).foregroundStyle(.white)
                Spacer()
                if panel.url.isEmpty { Text("Sin enlace").foregroundStyle(.secondary) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.3))
            }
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
                if let current = value.map({ min(max($0, range.lowerBound), range.upperBound) }) {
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
