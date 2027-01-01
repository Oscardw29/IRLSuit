import AVFoundation
import SwiftUI
import WebRTC

struct VideoTestView: View {
    private static let page = URL(string: "https://oscardw29.github.io/IRLSuit/fuente/")!

    @AppStorage("video.link") private var savedLink = ""
    @State private var test = VideoTest()
    @Environment(\.openURL) private var openURL

    /// El enlace se conserva entre aperturas para no tener que cambiarlo en OBS.
    private var link: SessionLink? { URL(string: savedLink).flatMap(SessionLink.init(url:)) }

    var body: some View {
        List {
            if let session = test.captureSession {
                CameraPreview(session: session)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .listRowInsets(EdgeInsets())
            }
            Section("Transmisión") {
                LabeledContent("Estado", value: stateText)
                if let error = test.audioError {
                    Text("Sin sonido: iOS no dio el micrófono (\(error)) Cierra llamadas y otras apps que usen audio, toca Detener y luego Iniciar.")
                }
                if !test.captureFormat.isEmpty { LabeledContent("Cámara", value: test.captureFormat) }
                switch test.state {
                case .live, .connecting:
                    Button("Detener", role: .destructive) { Task { await test.stop() } }
                default:
                    Button("Iniciar") { if let link { Task { await test.start(link: link) } } }
                }
                if test.state == .denied {
                    Text("Sin permiso de cámara o micrófono no se puede transmitir. Actívalos en Ajustes.")
                    Button("Abrir Ajustes") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                }
            }
            if let now = test.sending {
                Section {
                    LabeledContent("Ahora", value: now.summary)
                    LabeledContent("Freno", value: now.reasonText)
                    LabeledContent("Temperatura", value: now.temperature)
                    if let worst = test.worst {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Peor momento, \(worst.date.formatted(date: .omitted, time: .standard))")
                            Text("\(worst.summary). Freno: \(worst.reasonText). Temperatura: \(worst.temperature).")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Envío")
                } footer: {
                    Text("El freno dice por qué el iPhone baja la calidad: la red, el procesador o nada.")
                }
            }
            Section("Enlace para OBS") {
                if let link {
                    ShareLink("Compartir enlace con datos técnicos",
                              item: link.url(base: Self.page, diagnostics: true))
                }
                Button("Crear un enlace nuevo") { renewLink() }.disabled(test.state == .live)
            }
            Section {
                Button("Ping") { test.ping() }.disabled(test.state != .live)
                if !test.audioInput.isEmpty { LabeledContent("Micrófono en uso", value: test.audioInput) }
                if let level = test.microphoneLevel { LabeledContent("Nivel en el iPhone", value: percent(level)) }
                if let level = test.levelInOBS { LabeledContent("Nivel en OBS", value: percent(level)) }
                if let ms = test.pingMilliseconds { LabeledContent("Ida y vuelta", value: "\(ms) ms") }
                if let heard = test.isHeardInOBS { LabeledContent("Sonido en OBS", value: heard ? "Llega" : "No llega") }
            } header: {
                Text("Respuesta de OBS")
            } footer: {
                Text("Se mide solo cada 2 segundos. Habla y mira si sube el nivel.")
            }
        }
        .navigationTitle("Video a OBS")
        .onAppear { if link == nil { renewLink() } }
        .onDisappear { Task { await test.stop() } }
    }

    private var stateText: String {
        switch test.state {
        case .idle: "Detenido"
        case .connecting: "Conectando…"
        case .live: "Enviando"
        case .denied: "Falta permiso"
        case .failed(let reason): "Error: \(reason)"
        }
    }

    private func percent(_ level: Double) -> String {
        level.formatted(.percent.precision(.fractionLength(1)))
    }

    private func renewLink() {
        savedLink = SessionLink.random().url(base: Self.page).absoluteString
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> RTCCameraPreviewView {
        let view = RTCCameraPreviewView()
        view.captureSession = session
        return view
    }

    func updateUIView(_ view: RTCCameraPreviewView, context: Context) {
        if view.captureSession !== session { view.captureSession = session }
    }
}
