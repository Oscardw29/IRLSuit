# Fase 2: chat y pantalla dividida. Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Leer el chat y los paneles de OBS dentro de la app, en un globo sobre la cámara o en pantalla dividida, sin afectar la transmisión.

**Architecture:** Cada panel es una página web (`WKWebView`) que vive en un almacén ligado a la transmisión abierta, no a la vista: cambiar de pestaña, de globo a pantalla dividida o girar mueve la misma página, sin recargarla. El tamaño de cada zona lo calcula `Core`. El visor sigue usando la misma capa de video, solo cambia su marco.

**Tech Stack:** SwiftUI, WebKit, `IRLSuitCore`.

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

### Task 3: Globo de chat

**Files:** Create `app/IRLSuit/UI/ChatBubble.swift`. Modify `ControlBar.swift`, `ViewerView.swift`, `Demo.swift`, `scripts/capturas.sh`.

- [ ] **1.** Botón **Chat** entre Cambiar y el teléfono. Abre el globo con botones de ampliar y cerrar. En horizontal va a la izquierda y los controles se corren a la derecha para que nada quede tapado.
- [ ] **2.** Sin enlace: campo para pegarlo ahí mismo y dónde encontrarlo en OBS (**Paneles → Paneles de navegador personalizados**).
- [ ] **3.** Capturas en vertical, horizontal y texto grande. Commit.

### Task 4: Pantalla dividida

**Files:** Create `app/IRLSuit/UI/SplitPanel.swift`. Modify `ViewerView.swift`, `ControlBar.swift`.

- [ ] **1.** Un solo árbol de vistas que cambia de marco entre globo y dividida. Cámara completa con bandas negras; controles solo con ícono y sin botón de chat.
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
