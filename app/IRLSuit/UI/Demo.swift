import IRLSuitCore
import UIKit

/// Abre una pantalla concreta con datos de ejemplo, para las capturas del simulador.
/// Fuera del simulador no hace nada.
@MainActor
enum Demo {
    #if targetEnvironment(simulator)
    private static let screen = UserDefaults.standard.string(forKey: "pantalla")

    static var showsSettings: Bool { screen?.hasPrefix("ajustes") == true }
    static var showsCameras: Bool { screen == "selector" }
    static var settingsPage: SettingsView.Page? {
        switch screen {
        case "ajustes-camara": .camera
        case "ajustes-audio": .audio
        case "ajustes-obs": .obs
        case "ajustes-paneles": .panels
        default: nil
        }
    }

    static var showsFan: Bool { screen == "abanico" }
    static var panelMode: ViewerView.PanelMode {
        switch screen {
        case "chat", "chat-vacio", "sonido": .bubble
        case "dividida", "dividida-transparente": .split
        default: .hidden
        }
    }

    /// Página de ejemplo, con un intento de reproducir sonido para comprobar que queda muda.
    static func page(_ address: String) -> String? {
        guard address.hasPrefix("demo:") else { return nil }
        let messages = [("#ff8a98", "nico_irl", "uy qué buena vista"), ("#8fd0ff", "Marta", "¿dónde es eso?"), ("#ffcf7a", "elTavo", "se oye perfecto 👌"),
                        ("#b9f0a0", "sofi.dev", "muestra el mercado!!"), ("#d9b3ff", "Juanpa", "acabo de llegar, qué me perdí"), ("#8fd0ff", "Marta", "gira la cámara porfa")]
        let rows = messages.map { "<p><b style='color:\($0.0)'>\($0.1)</b> \($0.2)</p>" }.joined()
        let sound = """
        <p id=r>…</p><script>
        const a=new Audio('data:audio/wav;base64,UklGRigAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQQAAACAgICA');document.body.append(a);a.muted=false;a.volume=1;
        const say=t=>r.textContent+=' · '+t;r.textContent='prueba';window.onerror=m=>say('error '+m);a.play().catch(()=>{});
        setTimeout(()=>{a.muted=false;say('audio mudo: '+a.muted);const c=new AudioContext();c.createOscillator().start();c.resume();setTimeout(()=>say('web audio: '+c.state+' '+c.currentTime),500);
        if(navigator.mediaDevices)navigator.mediaDevices.getUserMedia({audio:true}).then(()=>say('micrófono CONCEDIDO'),e=>say('micrófono '+e.name));else say('sin micrófono')},500);
        </script>
        """
        return "<meta name=viewport content='width=device-width'><body style='margin:0;padding:6px 16px;min-height:95vh;display:flex;flex-direction:column;justify-content:flex-end;font:600 16px -apple-system;color:#fff;text-shadow:0 1px 3px #000'>\(address.hasSuffix("sonido") ? sound : rows)"
    }

    static func pretend(_ broadcast: Broadcast) async {
        if ["aire", "chat", "abanico", "dividida", "transparente", "dividida-transparente", "selector"].contains(screen) { broadcast.engine.pretendLive() }
        // Cambia de cámara sin parar, para fotografiar el desenfoque.
        while screen == "cambio", !Task.isCancelled {
            await broadcast.swapCamera()
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    static func open(_ home: HomeView) async {
        guard let screen else { return }
        if UserDefaults.standard.bool(forKey: "horizontal"),
           let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        guard screen != "vacio" else { return }
        if home.library.sessions.isEmpty { _ = await home.library.create(name: "Calle") }
        guard screen != "nueva" else { return }
        if home.library.sessions.count == 1 {
            for name in ["Bici de noche", "Evento"] { _ = await home.library.create(name: name) }
            for (name, duration, age) in [("Calle", 5049.0, 60.0), ("Bici de noche", 4350, 90000), ("Evento", 7511, 400_000)] {
                guard var session = home.library.sessions.first(where: { $0.name == name }) else { continue }
                session.lastDuration = duration
                session.lastUsed = .now.addingTimeInterval(-age)
                home.library.save(session)
            }
        }
        guard let first = home.library.sessions.first else { return }
        switch screen {
        case "inicio": break
        case "enlace": home.showLink(first)
        case "todas": home.showAll()
        default:
            var session = first
            let isPanel = ["chat", "abanico", "dividida", "transparente", "dividida-transparente", "sonido", "ajustes-paneles"].contains(screen)
            session.panels = [Panel(name: "Chat", url: isPanel ? "demo:\(screen)" : "")]
            if isPanel { session.panels += ["Alertas", "Actividad", "Metas"].map { Panel(name: $0, url: "demo:otra") } }
            session.isChatTransparent = screen.hasSuffix("transparente")
            if screen == "ajustes-camara" { session.cameraSettings[session.cameras.a ?? ""] = CameraSettings(preset: .night) }
            home.open(session)
        }
    }
    #else
    static let showsSettings = false
    static let showsCameras = false
    static let showsFan = false
    static let panelMode = ViewerView.PanelMode.hidden
    static func page(_ address: String) -> String? { nil }
    static let settingsPage: SettingsView.Page? = nil
    static func pretend(_ broadcast: Broadcast) async {}
    static func open(_ home: HomeView) async {}
    #endif
}
