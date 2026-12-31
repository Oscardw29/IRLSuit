import MWDATCamera
import SwiftUI

struct GlassesTestView: View {
    private enum Size: String, CaseIterable { case medium = "504×896", low = "360×640" }

    @State private var test = GlassesTest()
    @State private var size = Size.medium
    @State private var frameRate: UInt = 24
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            if let image = test.image {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 360)
                    .listRowInsets(EdgeInsets())
            }
            if !test.isRegistered {
                Section {
                    Button("Conectar con Meta AI") { Task { await test.register() } }
                } footer: {
                    Text("Se abre la app Meta AI para autorizar las gafas. Antes, activa allí el modo desarrollador.")
                }
            }
            if let error = test.registrationError { Text("Error: \(error)") }
            videoSection
            microphoneSection
            measurementSection
        }
        .navigationTitle("Gafas")
        .task { await test.observeRegistration() }
        .onDisappear { test.stop() }
    }

    private var videoSection: some View {
        Section("Video") {
            LabeledContent("Estado", value: stateText)
            if test.needsGlassesAppUpdate {
                Button("Actualizar las gafas en Meta AI") { Task { await test.openGlassesAppUpdate() } }
            }
            Picker("Tamaño", selection: $size) { ForEach(Size.allCases, id: \.self) { Text($0.rawValue) } }
                .disabled(test.isRunning)
            Picker("Fluidez pedida", selection: $frameRate) {
                ForEach([15, 24, 30] as [UInt], id: \.self) { Text("\($0) fps") }
            }.disabled(test.isRunning)
            if test.isRunning {
                Button("Detener", role: .destructive) { test.stop() }
            } else {
                Button("Iniciar") {
                    Task { await test.start(resolution: size == .medium ? .medium : .low, frameRate: frameRate) }
                }.disabled(!test.isRegistered)
            }
        }
    }

    private var microphoneSection: some View {
        Section {
            Toggle("Micrófono del iPhone a la vez", isOn: Binding(
                get: { if case .on = test.microphone.state { true } else { false } },
                set: { on in Task { await test.setMicrophone(on) } }
            )).disabled(test.state != .live)
            switch test.microphone.state {
            case .off: EmptyView()
            case .on(let input):
                LabeledContent("Entrada", value: input)
                ProgressView(value: Double(test.microphone.level)) { Text("Nivel") }
            case .denied:
                Text("Sin permiso de micrófono no se puede hacer esta parte. Actívalo en Ajustes.")
                Button("Abrir Ajustes") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            case .failed(let reason): Text("Error: \(reason)")
            }
        } header: {
            Text("Micrófono")
        } footer: {
            Text("Al activarlo o apagarlo, la medición empieza de cero.")
        }
    }

    private var measurementSection: some View {
        Section("Medición") {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let now = test.measuredAt
                VStack(spacing: 12) {
                    LabeledContent("Ahora", value: rate(test.isRunning ? test.meter.fps(now: now) : 0))
                    LabeledContent("Promedio", value: rate(test.meter.averageFPS(now: now)))
                    LabeledContent("Pausa más larga", value: "\(number(test.meter.longestGap(now: now))) s")
                }
            }
            LabeledContent("Tamaño recibido", value: test.meter.size.map { "\($0.width)×\($0.height)" } ?? "—")
            LabeledContent("Fotogramas", value: "\(test.meter.count)")
        }
    }

    private var stateText: String {
        switch test.state {
        case .idle: "Detenido"
        case .connecting: "Conectando…"
        case .live: "Recibiendo"
        case .paused: "En pausa: toca una vez la patilla de las gafas"
        case .failed(let reason): "Error: \(reason)"
        }
    }

    private func rate(_ value: Double) -> String { "\(number(value)) fps" }

    private func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }
}
