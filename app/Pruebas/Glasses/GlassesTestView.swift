import MWDATCamera
import SwiftUI

struct GlassesTestView: View {
    private enum Size: String, CaseIterable { case medium = "504×896", low = "360×640" }

    @State private var test = GlassesTest()
    @State private var size = Size.medium
    @State private var frameRate: UInt = 24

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
                    if let error = test.registrationError { Text("Error: \(error)") }
                } footer: {
                    Text("Se abre la app Meta AI para autorizar las gafas. Antes, activa allí el modo desarrollador.")
                }
            }
            Section("Video") {
                LabeledContent("Estado", value: stateText)
                Picker("Tamaño", selection: $size) { ForEach(Size.allCases, id: \.self) { Text($0.rawValue) } }
                    .disabled(isRunning)
                Picker("Fluidez pedida", selection: $frameRate) {
                    ForEach([15, 24, 30] as [UInt], id: \.self) { Text("\($0) fps") }
                }.disabled(isRunning)
                if isRunning {
                    Button("Detener", role: .destructive) { test.stop() }
                } else {
                    Button("Iniciar") {
                        Task { await test.start(resolution: size == .medium ? .medium : .low, frameRate: frameRate) }
                    }.disabled(!test.isRegistered)
                }
                Toggle("Micrófono del iPhone a la vez", isOn: $test.usesPhoneMicrophone)
                    .disabled(test.state != .live)
                if let error = test.microphoneError { Text("Micrófono: \(error)") }
            }
            Section("Medición") {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    LabeledContent("Ahora", value: rate(test.meter.fps(now: ProcessInfo.processInfo.systemUptime)))
                }
                LabeledContent("Promedio", value: rate(test.meter.averageFPS))
                LabeledContent("Pausa más larga", value: "\(test.meter.longestGap.formatted(.number.precision(.fractionLength(1)))) s")
                LabeledContent("Tamaño recibido", value: test.meter.size.map { "\($0.width)×\($0.height)" } ?? "—")
                LabeledContent("Fotogramas", value: "\(test.meter.count)")
            }
        }
        .navigationTitle("Gafas")
        .task { await test.observeRegistration() }
        .onDisappear { test.stop() }
    }

    private var isRunning: Bool { test.state == .connecting || test.state == .live }

    private var stateText: String {
        switch test.state {
        case .idle: "Detenido"
        case .connecting: "Conectando…"
        case .live: "Recibiendo"
        case .failed(let reason): "Error: \(reason)"
        }
    }

    private func rate(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) fps"
    }
}
