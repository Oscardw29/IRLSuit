# Fase 1: cámara a OBS. Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La app IRLSuit de verdad: abrir una sesión, encuadrar y transmitir cámara y micrófono a OBS, con fade, cambio rápido de cámara, ajustes y rotación.

**Architecture:** Un paquete Swift sin interfaz (`Core`) guarda modelos, reglas y cálculos y se prueba en Linux. La app captura con su propio `AVCaptureSession`, recorta cada fotograma a la forma de salida y entrega el mismo fotograma al visor y a una única fuente de WebRTC, así que cambiar de cámara o girar no reconecta. La página de OBS hace los fades a partir de mensajes del teléfono y de la falta de fotogramas.

**Tech Stack:** Swift 6, SwiftUI con Liquid Glass, AVFoundation, Core Image, SDK Swift de VDO.Ninja (commit `3079275`), WebRTC 137, XcodeGen, página web sin framework.

**Spec:** `docs/superpowers/specs/2026-12-31-irlsuit-design.md`. Lo aprendido: `docs/pruebas/fase-0-resultados.md`.

## Global Constraints

- iOS 26.0, solo iPhone, modo de lenguaje Swift 6. Sin entitlements. Identificador `com.irlsuit.app`.
- Textos en español; nombres de código en inglés. Claves solo en el llavero, nunca en registros.
- Salt `vdo.ninja`; `r` y `s` de 16 caracteres `[a-z0-9]`, `k` de 32 `[A-Za-z0-9]`.
- H.264 primero, anunciado con nivel 5.2; VP8 de reserva.
- Fade inicial de 500 ms. 1,5 s sin fotogramas es pérdida de señal. Fondo siempre transparente.
- Fluidez por defecto: baja la resolución antes que los fps.
- Cada iPhone admite 3 apps con cuenta gratis: AltStore, IRLSuit Pruebas e IRLSuit llenan el cupo. Pruebas se mantiene hasta cerrar las pruebas 1 y 4.
- Fuera de esta fase: chat y pantalla dividida, panel de OBS, doble teléfono, gafas y pantalla del iPhone. Sus botones no se muestran todavía.

## Review Focus

1. Entra una llamada en directo: el video sigue, se avisa "Micrófono ocupado por una llamada" y el sonido vuelve solo al colgar. Prueba en la tarea 5, con la regla pura en `Core`.
2. Se desconecta el micrófono USB en directo: pasa al del iPhone, avisa y no corta. Prueba en la tarea 7.
3. OBS abre la página sin internet o antes que el teléfono: se conecta sola después. Prueba en la tarea 2.
4. Archivo de sesión dañado o de una versión futura: las demás sesiones cargan y ese archivo no se borra. Prueba en la tarea 1.
5. La cámara B no existe o no admite la resolución elegida: usa la más cercana y lo dice, sin pantalla negra. Prueba en la tarea 4.

## Archivos

| Ruta | Responsabilidad |
|---|---|
| `app/Core/Sources/IRLSuitCore/` | `Session`, `SessionStore`, `SessionLink`, `FrameGeometry`, `FormatPicker`, `SendingPolicy`, `MicrophonePolicy`, `PeerMessage`, `NoiseGate` |
| `app/IRLSuit/Capture/` | `CameraCatalog`, `CameraCapture`, `FrameRenderer` |
| `app/IRLSuit/Stream/` | `StreamEngine` (SDK y WebRTC), `KeychainStore` |
| `app/IRLSuit/Audio/` | `MicrophoneController` |
| `app/IRLSuit/UI/` | Inicio, visor, controles, lista de cámaras, ajustes |
| `web/common/fader.js` | Regla de cuándo entra y sale la imagen |
| `app/Pruebas/` | Se congela en la 0.0.8 y deja de compilarse |

---

### Task 1: Núcleo y sesiones guardadas

**Files:** Create `app/Core/Package.swift`, `Session.swift`, `SessionStore.swift`, `SessionLink.swift` (se mueve desde Pruebas) y sus pruebas; `.github/workflows/core.yml`

**Interfaces — Produces:**
- `struct Session: Codable, Identifiable, Equatable, Sendable { id: UUID; name: String; link: LinkIDs; video: VideoSettings; cameras: CameraPair; camera: [String: CameraSettings]; audio: AudioSettings; lockAspect: Bool; fadeMilliseconds: Int; lastUsed: Date }`. La clave no está en el modelo.
- `VideoSettings { resolution: .p720/.p1080/.p2160; fps: 24/30/60; maxKbps: Int?; priority: .smooth/.sharp; stabilization: Bool }`; inicial: 1080p, 30, automático, `.smooth`, activada
- `CameraSettings { zoom: Double; iso, exposure, focus, whiteBalance: Auto<Double> }` con `enum Auto<T> { case auto, manual(T) }`
- `AudioSettings { inputID: String?; gainDB: Double; noiseSuppression, echoCancellation: Bool; gateDB: Double?; sampleRate: Int; latency: .low/.balanced/.stable }`
- `actor SessionStore { init(directory: URL); func all() -> [Session]; func save(_:) throws; func delete(_:) throws; func duplicate(_:) throws -> Session }`

- [ ] **1.** Pruebas: ida y vuelta en disco; `all()` ordena por `lastUsed`; duplicar cambia `id`, nombre ("Calle 2") y enlace; un JSON dañado y uno con `version: 99` se omiten sin borrarse; un campo nuevo ausente toma su valor inicial; las pruebas actuales de `SessionLink` más `f=<ms>` en el enlace.
- [ ] **2.** Verlas fallar, implementar (un archivo por sesión, escritura atómica, `version: 1`), verlas pasar.
- [ ] **3.** `core.yml`: `swift test` en cada cambio de `app/Core`. Commit.

### Task 2: Fades en la página de OBS

**Files:** Create `web/common/fader.js`, `web/tests/fader.test.mjs`. Modify `web/common/receiver.js`, `link.js`, `web/fuente/*`, `tests/obs/video.mjs`

**Interfaces — Produces:**
- `class Fader { constructor({ stallMs = 1500 }); frame(now); message(msg); disconnected(); tick(now): boolean }`; devuelve si la imagen debe verse
- Mensajes del teléfono: `{ v: 1, type: "video", on: bool }`, `{ v: 1, type: "bye" }`; los desconocidos se ignoran

- [ ] **1.** Pruebas de `Fader`: no se ve antes del primer fotograma; a 1499 ms se ve y a 1501 ms no; `video off` y `bye` la ocultan al instante; un fotograma posterior a `video on` la muestra; tras `bye`, un fotograma tardío no la revive.
- [ ] **2.** Implementar. La opacidad se anima con CSS durante `f` ms y el volumen sigue la misma curva. El último fotograma permanece mientras se desvanece; solo después se suelta el video.
- [ ] **3.** Reintento sin límite de la conexión inicial, con esperas de 1, 2, 4 y luego 8 s. Prueba: falla tres veces y conecta a la cuarta.
- [ ] **4.** Ampliar `video.mjs` en el OBS real: opacidad intermedia durante la entrada y la salida; corte brusco del emisor sin `bye` → transparente en menos de 4 s; reaparece al volver. Commit y push.

### Task 3: App nueva, inicio y distribución

**Files:** Create `app/IRLSuit/*` (entrada, `UI/HomeView.swift`, `Stream/KeychainStore.swift`), `scripts/pruebas-entry.json`. Modify `app/project.yml`, `scripts/altstore_source.py` y su prueba, `app.yml`

**Interfaces — Consumes:** `SessionStore`. **Produces:** `KeychainStore.key(for: UUID) -> String`, `delete(for:)`; fuente de AltStore con dos apps.

- [ ] **1.** Prueba del generador: con `--extra pruebas-entry.json`, IRLSuit sale primero y Pruebas después, apuntando siempre a la versión `pruebas-8`.
- [ ] **2.** Inicio: lista con nombre y último uso; crear, renombrar, duplicar y borrar con confirmación; estado vacío con un solo botón "Nueva sesión". Al crear: enlace para OBS con Copiar y Compartir, y tres pasos cortos.
- [ ] **3.** El flujo compila IRLSuit, toma capturas del simulador en vertical y horizontal, claro y oscuro, y las adjunta a una versión preliminar `capturas` para poder mostrarlas antes de instalar.
- [ ] **4.** Commit, push, revisar capturas y enseñárselas al usuario.

### Task 4: Cámaras, encuadre y rotación

**Files:** Create `Core/FrameGeometry.swift`, `Core/FormatPicker.swift`, `Capture/*` y pruebas

**Interfaces — Produces:**
- `FrameGeometry.output(sensor: Size, uprightRotation: Int, aspect: Aspect, height: Int) -> Crop`, con `enum Aspect { landscape, portrait }`
- `FormatPicker.best(from: [CameraFormat], for: VideoSettings) -> (CameraFormat, exact: Bool)?`
- `final class CameraCapture { var onFrame: (CVPixelBuffer, CMTime) -> Void; func select(cameraID:) async; func apply(_: CameraSettings); func setOrientation(_:, locked:) }`; `CameraCatalog.all: [CameraDescriptor]` con nombre en español ("Trasera 1×", "Ultra gran angular", "Frontal")

- [ ] **1.** Pruebas de geometría: 16:9 desde un sensor 4:3 horizontal; lo mismo con el teléfono en vertical y aspecto bloqueado da 16:9 derecho y centrado; nunca se sale del sensor; dimensiones pares.
- [ ] **2.** Pruebas de `FormatPicker`: exacto cuando existe; 4K60 sin soporte baja primero fps y avisa (`exact: false`); lista vacía da `nil`.
- [ ] **3.** Implementar captura y `FrameRenderer` (Core Image sobre Metal, con una reserva de búferes). Al cambiar de cámara se sigue entregando el último fotograma hasta el primero de la nueva.
- [ ] **4.** Cámara sintética en el simulador (barras con reloj) para capturas y pruebas. Commit.

### Task 5: Transmisión

**Files:** Create `Stream/StreamEngine.swift`, `Core/SendingPolicy.swift`, `Core/MicrophonePolicy.swift`, `Core/PeerMessage.swift` y pruebas

**Interfaces — Produces:**
- `@MainActor @Observable final class StreamEngine { enum State { idle, connecting, live(since: Date), reconnecting, failed(String) }; func start(_: Session) async; func stop() async; func setVideo(on: Bool); func setMuted(_: Bool); var health: StreamHealth }`
- `SendingPolicy.kbps(for: VideoSettings) -> (start: Int, max: Int)`: 720p30 2500/4000, 1080p30 4000/8000, 1080p60 6000/12000, 2160p30 10000/20000; `maxKbps` del usuario manda
- `MicrophonePolicy.next(event:) -> Action`, con eventos `interrupted`, `resumed`, `inputLost`, `denied`

- [ ] **1.** Pruebas de `SendingPolicy` con esos valores, de `MicrophonePolicy` (llamada → avisar y reintentar; fin → reactivar; entrada perdida → micrófono del iPhone) y de codificación de `PeerMessage`.
- [ ] **2.** Implementar `StreamEngine`: una sola `RTCVideoSource` alimentada por `onFrame`; bitrate y preferencia aplicados al conectar cada receptor; `bye` antes de cerrar; reconexión sin límite; pantalla siempre encendida en directo.
- [ ] **3.** Al salir de la app: `video off` y el audio sigue. Al volver: `video on`. Commit.

### Task 6: Visor y ajustes de video. Primera versión instalable

**Files:** Create `UI/ViewerView.swift`, `UI/ControlBar.swift`, `UI/CameraListView.swift`, `UI/SettingsView.swift`. Modify `docs/` con la guía de la fase 1

- [ ] **1.** Visor según `docs/mockups/1-visor.webp`: imagen completa con bandas negras; micrófono, cámara, intercambiar A/B, lista, teléfono (verde inicia, rojo detiene) y ajustes. Un toque en la imagen oculta o muestra los controles. Botones de 44 pt o más, con etiqueta para VoiceOver, y estado apagado distinguible sin depender solo del color.
- [ ] **2.** Indicador discreto: estado, tiempo al aire y calidad de red. Tocarlo abre el detalle que tenía Pruebas: fps, resolución, freno y temperatura.
- [ ] **3.** Ajustes como ventana que oscurece el fondo sin detener nada: Video, Cámara (Auto en ISO, exposición, enfoque y blancos; lo no admitido, desactivado con su motivo), Orientación, OBS (enlace, fade, regenerar con confirmación).
- [ ] **4.** Capturas en vertical y horizontal con texto grande; enseñarlas al usuario y corregir antes de publicar.
- [ ] **5.** Publicar `0.1.0`. El usuario la instala y repite la prueba 2 con ella.

### Task 7: Audio

**Files:** Create `Audio/MicrophoneController.swift`, `Core/NoiseGate.swift`, sección Audio de ajustes y pruebas

**Interfaces — Produces:** `MicrophoneController { var inputs: [MicrophoneInput]; func select(id: String?); func apply(_: AudioSettings) async; var level: Float }`

- [ ] **1.** Pruebas de `NoiseGate`: cierra bajo el umbral tras 200 ms, abre en menos de 10 ms, sin saltos bruscos entre muestras.
- [ ] **2.** Comprobar si el SDK de VDO.Ninja acepta una fábrica de WebRTC propia, necesaria para la puerta de ruido y la frecuencia. Si no, aplicar un parche mínimo al SDK fijado y publicarlo en el repositorio, como pide su licencia MPL-2.0.
- [ ] **3.** Entradas del iPhone, USB y Bluetooth con su nombre; la elegida se respeta aunque se conecte otra. Ganancia por hardware si iOS lo permite y, si no, por software. Ruido, eco, puerta, frecuencia y los tres niveles de latencia, que ajustan también el búfer de la página de OBS.
- [ ] **4.** Publicar `0.2.0` y probar con los micrófonos del usuario.

### Task 8: Prueba de una hora y revisión

- [ ] **1.** Revisión independiente de toda la rama y corrección de lo importante.
- [ ] **2.** El usuario transmite una hora con datos móviles, y durante ella cambia de cámara, gira el teléfono, abre ajustes, pone modo avión 20 s y recibe una llamada.
- [ ] **3.** Pasa si en OBS nunca hubo cuadro negro ni imagen congelada más de 2 s, todo volvió solo y el sonido se recuperó. Anotar batería, temperatura y datos gastados.
