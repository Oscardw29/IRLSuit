# Fase 2: chat y pantalla dividida. Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Leer el chat y los paneles de OBS dentro de la app, en un globo sobre la cámara o en pantalla dividida, sin afectar la transmisión.

**Architecture:** Cada panel es una página web (`WKWebView`) que vive en un almacén ligado a la transmisión abierta, no a la vista: cambiar de pestaña, de globo a pantalla dividida o girar mueve la misma página, sin recargarla. El tamaño de cada zona lo calcula `Core`. El visor sigue usando la misma capa de video, solo cambia su marco.

**Tech Stack:** SwiftUI, WebKit, `IRLSuitCore`.

**Aprobado:** 2027-01-02, tal como se ve en el prototipo interactivo de la fase 2.

**Spec:** `docs/superpowers/specs/2026-12-31-irlsuit-design.md` (Visor, Pantalla dividida). Aspecto: el prototipo aprobado y `app/IRLSuit/UI/Theme.swift`.

## Global Constraints

- iOS 26.0, solo iPhone, sin entitlements. Textos en español. Negro, vidrio gris y rojo pleno solo en la acción principal; sin contornos brillantes.
- Los enlaces de los paneles pueden llevar claves: se guardan en la sesión del iPhone, nunca en registros, capturas ni en el repositorio.
- Solo `https` y `http`. Sin permisos de cámara, micrófono ni ubicación para las páginas.
- Las páginas van **sin sonido**: el altavoz entraría por el micrófono y abrir audio podría quitárselo a la transmisión.
- La pestaña OBS llega en la fase 3; aquí no se muestra.

## Review Focus

1. Una página reproduce sonido o pide el micrófono: no suena y la transmisión conserva el suyo. Tarea 2.
2. iOS cierra una página por memoria: se recarga sola y la cámara no se entera. Tarea 2.
3. Aparece el teclado para escribir en el chat: la cámara no cambia de tamaño ni se corta. Tarea 4.
4. Sin conexión o enlace mal escrito: mensaje claro con "Reintentar", no una página en blanco. Tarea 2.
5. Girar con la pantalla dividida abierta: la página sigue donde estaba y el divisor respeta los mínimos. Tarea 4.

---

### Task 1: Paneles en la sesión y cálculo de zonas

**Files:** Create `app/Core/Sources/IRLSuitCore/Panel.swift`, `SplitLayout.swift`, `app/Core/Tests/IRLSuitCoreTests/PanelTests.swift`. Modify `Session.swift`.

**Interfaces — Produces:**
- `struct Panel: Codable, Identifiable, Equatable, Sendable { id: UUID; name: String; url: String; zoom: Double }`, zoom inicial 1, entre 0,5 y 2
- `Session.panels: [Panel]` (inicial: uno llamado "Chat" con `url` vacía) y `Session.splitRatio: Double` (parte del panel, inicial 0,5)
- `enum PanelLink { static func normalize(_ text: String) -> URL? }`
- `struct SplitLayout { init(size: CGSize, ratio: Double); let panel: CGRect; let viewer: CGRect; static func ratio(at point: CGPoint, in size: CGSize) -> Double }`

- [ ] **1.** Pruebas: una sesión vieja sin `panels` carga con el panel Chat; `normalize("twitch.tv/popout/x/chat")` añade `https://`; rechaza vacío, `javascript:` y `file:`; conserva la consulta y el fragmento; en horizontal el panel va a la izquierda y en vertical abajo; la proporción se limita a 0,3–0,68; duplicar una sesión copia los paneles.
- [ ] **2.** Verlas fallar, implementar, verlas pasar. Commit.

### Task 2: Páginas que no molestan a la transmisión

**Files:** Create `app/IRLSuit/Panels/PanelStore.swift`, `app/IRLSuit/Panels/WebPanel.swift`.

**Interfaces — Produces:** `@MainActor @Observable final class PanelStore { func page(for: Panel) -> PanelPage; func forget(_ id: UUID) }`; `PanelPage { state: .empty/.loading/.ready/.failed(String); func reload(); func goBack() }`; `struct WebPanel: View { init(page: PanelPage) }`.

- [ ] **1.** `WKWebView` con sesión persistente para conservar tu inicio de sesión, fondo transparente, vídeo dentro de la página y nada que arranque solo.
- [ ] **2.** Silencio: guion al inicio de cada marco que silencia audio y video y suspende Web Audio. Denegar captura de cámara y micrófono.
- [ ] **3.** Ventanas emergentes de inicio de sesión se abren en la misma página, con botón de volver. Caída del proceso: recarga una vez; si vuelve a caer, mensaje y "Reintentar".
- [ ] **4.** Página local de prueba con sonido y fallo de carga en el simulador; captura de cada estado. Commit.

### Task 3: Círculo del chat, abanico y globo

**Files:** Create `app/Core/Sources/IRLSuitCore/Press.swift`, `FloatingSpot.swift`, `app/IRLSuit/UI/FloatingChat.swift`, `PanelContainer.swift`. Modify `ViewerView.swift`, `Demo.swift`, `scripts/capturas.sh`.

- [ ] **1.** El chat sale de los controles. Un círculo flotante abre el globo; se arrastra y se pega al borde más cercano; su sitio se guarda en la sesión. Con el globo abierto se aparta para no tapar el título.
- [ ] **2.** Mantenerlo presionado (0,33 s) abre las otras pestañas en abanico. **Nacen del círculo y vuelven a él.** Se elige deslizando y soltando, o soltando y tocando.
- [ ] **3.** Todo globo lleva arriba a la derecha el botón de pantalla dividida y el de cerrar.
- [ ] **4.** Sin enlace: campo para pegarlo ahí mismo y dónde encontrarlo en OBS. Commit.

### Task 3b: Chat transparente

- [ ] **1.** Ajuste **Panel de chat transparente** en Ajustes → Paneles. El chat va sobre la cámara sin fondo y deja pasar los toques; sigue a la vista con los controles ocultos.
- [ ] **2.** El círculo desaparece y los controles ganan **Pestañas**: un toque abre la pantalla dividida; presionado, las pestañas salen lado a lado, se desliza y al soltar se abre la elegida. En este modo no hay globos.

### Task 3c: Cámara a la mano

**Files:** Create `app/Core/Sources/IRLSuitCore/CameraPreset.swift`. Modify `CameraCapture.swift`, `CameraDial.swift`, `ControlBar.swift`, `SettingsView.swift`, `Broadcast.swift`.

- [ ] **1.** La rueda de cámaras solo oscurece un poco: la transmisión se sigue viendo, sin desenfoque.
- [ ] **2.** Mantener **Cambiar** y deslizar hace zoom: 95 puntos duplican el aumento. El zoom alcanza su valor poco a poco.
- [ ] **3.** Presets Auto, Playa, Atardecer, Noche, Interior, Concierto y Deporte. Cambian en 1,4 s sin salto de brillo. Cada uno pone a la exposición automática de iOS un tiempo máximo, una compensación y una temperatura de color; iOS sigue ajustando la ISO a la luz. Mover un control a mano sale del preset con los valores del momento.

### Task 4: Pantalla dividida

**Files:** Create `app/IRLSuit/UI/SplitPanel.swift`. Modify `ViewerView.swift`, `ControlBar.swift`.

- [ ] **1.** Un solo árbol de vistas que cambia de marco entre globo y dividida. Cámara completa con bandas negras; controles solo con ícono y sin círculo de chat.
- [ ] **2.** Divisor arrastrable con `SplitLayout`, guardado en la sesión. El teclado solo encoge el panel.
- [ ] **3.** Pestañas en cápsula de vidrio; con más de cuatro se deslizan. **+** agrega una; mantener pulsada abre renombrar, cambiar enlace, tamaño del texto, recargar y quitar.
- [ ] **4.** Capturas en vertical, horizontal y girando con la dividida abierta. Commit.

### Task 5: Ajustes, detalles pendientes y publicación

- [ ] **1.** Sección **Paneles** en ajustes: orden, nombre, enlace y tamaño.
- [ ] **2.** Arreglar los íconos azules de la pantalla del enlace.
- [ ] **3.** Revisión independiente de toda la fase; un solo pase de arreglos con prueba previa.
- [ ] **4.** Enviar capturas al usuario, publicar 0.2.x con `[publicar]`, escribir `docs/pruebas/fase-2-guia.md` y pasar lo no probado a `docs/pruebas/pendientes.md`.

## Se da por buena cuando

Chat y cámara a la vez durante 20 minutos en directo, girando y cambiando de pestaña, sin que OBS note nada.
