# Fase 0: pruebas de riesgo. Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Responder con pruebas reales a las cuatro dudas que pueden tumbar IRLSuit, antes de construir la app.

**Architecture:** Una app desechable, "IRLSuit Pruebas", con una pantalla por duda, compilada en GitHub Actions y distribuida por una fuente de AltStore. Dos páginas web publicadas en GitHub Pages hacen de receptor y de puente dentro de OBS. El puente se prueba además contra un OBS real en GitHub Actions.

**Tech Stack:** SwiftUI, XcodeGen, Xcode 26.6 (`macos-26`), SDK de VDO.Ninja (Swift y JavaScript 1.6.2), Meta DAT 1.2.0, JavaScript sin framework, `node --test`, Python 3.

**Spec:** `docs/superpowers/specs/2026-12-31-irlsuit-design.md`

## Global Constraints

- iOS 26.0 como mínimo, solo iPhone.
- Apple ID gratis: la app no declara ningún entitlement.
- El repositorio es público: ni claves ni contraseñas en código, registros o instalables.
- Gafas solo por Bluetooth Classic: no declarar `NSBonjourServices`, `NSLocalNetworkUsageDescription`, Hotspot ni Wi-Fi Aware.
- `MetaAppID` y `ClientToken` vacíos (modo desarrollador de Meta).
- Señalización y TURN solo mediante el SDK de VDO.Ninja, nunca con WebSocket directo. Salt explícito `vdo.ninja` en los dos extremos.
- Identificadores en letras minúsculas y números: el SDK reemplaza los demás caracteres.
- Textos visibles en español; nombres de código en inglés.
- Es código desechable: modo de lenguaje Swift 5 y pruebas solo donde se indican. Sobreviven a la fase 0 `web/common`, `scripts/` y los flujos de GitHub Actions.

## Review Focus

1. Enlace pegado a medias o con espacios: la página queda transparente y `diag` dice "Enlace incompleto". Prueba en la tarea 2.
2. Contraseña de OBS equivocada: el puente dice "Contraseña incorrecta" y no reintenta sin fin. Prueba en la tarea 2.
3. OBS cerrado o WebSocket apagado: el puente dice "OBS no responde" y reintenta cada 3 s. Prueba en la tarea 2.
4. Permiso de cámara o micrófono denegado: la app lo explica y ofrece abrir Ajustes. Revisión manual en la tarea 4.
5. App sin perfil de firma (simulador): la pantalla de instalación dice "Sin firma" y no se cierra. Prueba en la tarea 1.

## Archivos

| Archivo | Responsabilidad |
|---|---|
| `app/project.yml` | Proyecto de XcodeGen: destino `Pruebas`, pruebas y paquetes |
| `app/Pruebas/Info.plist` | Permisos, modos de fondo, claves de Meta |
| `app/Pruebas/PruebasApp.swift` | Entrada y menú de las tres pantallas |
| `app/Pruebas/Install/` | Pantalla 1 y `ProvisioningInfo` |
| `app/Pruebas/Video/` | Pantalla 2, `SessionLink` y `VideoTest` |
| `app/Pruebas/Glasses/` | Pantalla 3, `FrameMeter` y `GlassesTest` |
| `app/PruebasTests/` | Pruebas de `ProvisioningInfo`, `SessionLink` y `FrameMeter` |
| `scripts/fetch_ninjasdk.sh` | Descarga el SDK Swift en `Vendor/ninjasdk`, en un commit fijo |
| `scripts/altstore_source.py` | Genera `apps.json` leyendo el propio IPA |
| `web/vendor/` | SDK JavaScript 1.6.2 sin modificar, con su licencia |
| `web/common/link.js`, `web/common/obs.js` | Enlace de sesión y cliente de OBS WebSocket |
| `web/fuente/`, `web/puente/` | Las dos páginas |
| `tests/obs/` | OBS real en Linux contra la página puente |
| `docs/pruebas/fase-0-guia.md` | Pasos para el usuario |
| `docs/pruebas/fase-0-resultados.md` | Resultado y decisión de cada prueba |

---

### Tarea 1: App instalable con AltStore (prueba 1)

**Files:** Create `app/project.yml`, `app/Pruebas/Info.plist`, `app/Pruebas/PruebasApp.swift`, `app/Pruebas/Install/*`, `app/PruebasTests/ProvisioningInfoTests.swift`, `scripts/altstore_source.py`, `scripts/test_altstore_source.py`, `.github/workflows/app.yml`, `docs/pruebas/fase-0-guia.md`

**Interfaces — Produces:**
- `struct ProvisioningInfo { let expiration: Date; init?(mobileprovision: Data) }`
- `python3 scripts/altstore_source.py --ipa X.ipa --url URL --icon URL --date AAAA-MM-DD --out apps.json`
- Identificador `com.irlsuit.pruebas`, versión `0.0.<run_number>`, etiqueta `pruebas-<run_number>`
- Fuente de AltStore: `https://github.com/Oscardw29/IRLSuit/releases/latest/download/apps.json`

- [ ] **1. Pruebas del generador.** IPA de ejemplo creado en la prueba, con un `Info.plist` que tiene dos claves `NS…UsageDescription`:

```python
app = source["apps"][0]
self.assertEqual(app["bundleIdentifier"], "com.irlsuit.pruebas")
self.assertEqual(app["appPermissions"], {"entitlements": [], "privacy": {
    "NSCameraUsageDescription": "Cámara", "NSMicrophoneUsageDescription": "Micrófono"}})
version = app["versions"][0]
self.assertEqual((version["version"], version["buildVersion"], version["minOSVersion"]), ("0.0.7", "7", "26.0"))
self.assertEqual(version["size"], os.path.getsize(ipa))
```

- [ ] **2.** `python3 -m unittest scripts/test_altstore_source.py` → falla por módulo inexistente.
- [ ] **3. Implementar el generador.** Permisos, versión e identificador salen del `Info.plist` dentro del IPA, porque AltStore rechaza la app si no coinciden.
- [ ] **4.** Repetir el paso 2 → pasa.
- [ ] **5. Pruebas de `ProvisioningInfo`:** `readsExpirationFromSignedBlob` (plist con `ExpirationDate` 2027-01-07T12:00:00Z rodeado de bytes binarios, como en un `.mobileprovision` real) y `returnsNilWithoutPlist`.
- [ ] **6. Implementar `ProvisioningInfo` y la pantalla "Instalación".** Muestra versión, fecha y hora en que caduca la firma, y un contador que sube con cada toque y se guarda en `UserDefaults` junto con la fecha de la primera apertura. Sin perfil, el texto es "Sin firma".
- [ ] **7. Flujo `app.yml`** en `macos-26`, al subir cambios en `app/**` o `scripts/**`: `xcodegen generate`; pruebas en simulador; `xcodebuild archive` con `CODE_SIGNING_ALLOWED=NO`; empaquetar `Payload/` como `IRLSuitPruebas.ipa`; generar `apps.json`; publicar ambos en una versión de GitHub marcada como la más reciente. Permiso `contents: write`.
- [ ] **8.** Commit y push. Esperado: flujo en verde y la versión con sus dos archivos.
- [ ] **9. Guía, prueba 1.** Cada paso dice en qué equipo, dónde y qué valor poner:
  - *PC:* instalar iTunes desde Microsoft Store; descargar AltServer de `https://altstore.io`; ejecutar `Setup.exe`; abrir AltServer como administrador y permitir redes privadas.
  - *PC con el iPhone por cable:* confiar en el equipo; en iTunes iniciar sesión y activar la sincronización por Wi-Fi; ícono de AltServer → Install AltStore → el iPhone.
  - *iPhone:* confiar en el desarrollador (Ajustes → General → VPN y gestión de dispositivos) y activar Modo de desarrollador (Ajustes → Privacidad y seguridad).
  - *iPhone, AltStore:* agregar la fuente con la dirección de arriba e instalar "IRLSuit Pruebas".
  - *Repetir en el segundo iPhone.*
  - *Comprobar:* subir el contador a 5, anotar la caducidad, pulsar "Refresh All" en AltStore y volver a abrir.
- [ ] **10. El usuario hace la prueba 1.** Pasa si en los dos iPhone la caducidad avanza y el contador sigue en 5. La renovación automática se observa los días siguientes y no frena las demás tareas. Si AltStore no instala o no renueva, se repite con SideStore; si tampoco, se detiene el plan y se replantea la forma de la app.

### Tarea 2: Páginas fuente y puente

**Files:** Create `web/vendor/*`, `web/common/link.js`, `web/common/obs.js`, `web/fuente/index.html`, `web/puente/index.html`, `web/tests/link.test.mjs`, `web/tests/obs.test.mjs`, `.github/workflows/pages.yml`

**Interfaces — Produces:**
- Enlace: `https://oscardw29.github.io/IRLSuit/fuente/#v=1&r=<sala>&s=<stream>&k=<clave>`; `r` y `s` de 16 caracteres, `k` de 32. Con `&diag=1` muestra datos técnicos.
- `parseSessionLink(hash: string): { room, stream, key, diag } | null`
- `computeAuth(password, salt, challenge): Promise<string>`
- `class ObsClient { constructor({ url, password, WebSocketImpl }); connect(): Promise<void>; request(type, data): Promise<object>; close(); onstate }` con estados `connecting`, `ready`, `wrong-password`, `unreachable`
- Mensajes por canal de datos: `{ type: "ping", t }` responde `{ type: "pong", t }`

- [ ] **1. Pruebas de `link.js`:** enlace válido; recorta espacios al final; devuelve `null` si falta `k`, si `r` contiene un guion o si `v` no es `1`.
- [ ] **2. Pruebas de `obs.js`** con un WebSocket falso:

```js
assert.equal(await computeAuth('supersecretpassword', 'lM1GncleQOaCu9lT1yeUZhFYnqhsLLP1G5lAGo3ixaI=',
  '+IxH4CnCiqpX1rM9scsNynZzbOe4KhDeYcTNS3PDaeY='), '1Ct943GAT+6YQUUX47Ia/ncufilbe6+oD6lY+5kaCu4=');
```

  Además: tras `Hello` (op 0) envía `Identify` (op 1, `rpcVersion: 1`); el cierre 4009 deja `wrong-password` y no reintenta; el rechazo de conexión deja `unreachable` y reintenta a los 3 s; dos `request` simultáneos se resuelven por `requestId`.
- [ ] **3.** `node --test web/tests/` → falla. Implementar ambos módulos. Repetir → pasa.
- [ ] **4. Página fuente.** `new VDONinjaSDK({ password: key, salt: 'vdo.ninja' })`, `connect`, `joinRoom({ room })`, `view(stream, { audio: true, video: true })`. Fondo transparente; el video es invisible hasta el evento `playing` y vuelve a ocultarse al perder al emisor. `diag` muestra resolución, fps, códec, tipo de ruta y latencia.
- [ ] **5. Página puente.** Pide la contraseña, la guarda en `localStorage`, conecta a `ws://127.0.0.1:4455` y lista las escenas (`GetSceneList`) como botones que llaman a `SetCurrentProgramScene`. Con `#auto=<escena>&p=<contraseña>` cambia sola a esa escena; solo lo usa la tarea 3.
- [ ] **6. Flujo `pages.yml`:** pruebas de Node y publicación de `web/`. Commit y push.
- [ ] **7. Paso del usuario** (PC, navegador): en `https://github.com/Oscardw29/IRLSuit/settings/pages`, sección "Build and deployment", poner **Source: GitHub Actions**. Esperado: el flujo queda en verde y `/fuente/` abre en blanco.

### Tarea 3: El puente controla OBS (prueba 3)

**Files:** Create `tests/obs/run.sh`, `tests/obs/check.py`, `tests/obs/Pruebas.json`, `.github/workflows/obs.yml`. Modify `docs/pruebas/fase-0-guia.md`

**Interfaces — Consumes:** página puente publicada, `#auto` y `#p`.

- [ ] **1. Colección de OBS** `Pruebas.json`: escenas `A` y `B`; en `A`, una fuente de navegador con la página puente publicada y `#auto=B&p=prueba123`.
- [ ] **2. `run.sh`** en `ubuntu-24.04`: OBS desde `ppa:obsproject/obs-studio`, pantalla virtual `xvfb`, WebSocket en el puerto 4455 con contraseña `prueba123`. Imprime la versión de OBS.
- [ ] **3. `check.py`:** se conecta a OBS WebSocket, comprueba que la escena inicial es `A` y espera hasta 60 s a que sea `B`. Sale con 0 si cambia; si no, con 1 y el registro de OBS.
- [ ] **4. Dos variantes** en el flujo: página publicada y la misma página como archivo local. La primera dice si OBS permite que un sitio de internet hable con la propia PC.
- [ ] **5.** Commit, push y anotar ambos resultados. Si solo pasa la local, el puente se distribuye como archivo. Si no pasa ninguna, programa para Windows.
- [ ] **6. Guía, prueba 3** (PC, OBS 33 o posterior): activar el servidor en Herramientas → Ajustes del servidor WebSocket, copiar la contraseña, agregar un panel de navegador personalizado con `https://oscardw29.github.io/IRLSuit/puente/`, pegar la contraseña y cambiar de escena desde el panel. Pasa si cambia en OBS.

### Tarea 4: Video del iPhone a OBS (prueba 2)

**Files:** Create `scripts/fetch_ninjasdk.sh`, `app/Pruebas/Video/SessionLink.swift`, `VideoTest.swift`, `VideoTestView.swift`, `app/PruebasTests/SessionLinkTests.swift`. Modify `app/project.yml`, `Info.plist`, `app.yml`, la guía

**Interfaces — Produces:**
- `struct SessionLink: Equatable { let room, stream, key: String; static func random() -> SessionLink; func url(base: URL) -> URL; init?(url: URL) }`, con el mismo formato que la tarea 2
- `@MainActor @Observable final class VideoTest { enum State { case idle, connecting, live, failed(String) }; func start(link: SessionLink) async; func stop() async; func ping() }`

- [ ] **1. SDK.** El paquete está en la subcarpeta `swift/` y no hay manifiesto en la raíz, así que se clona y se usa como paquete local. El commit queda fijo en el script.
- [ ] **2. Pruebas de `SessionLink`:** `random()` cumple longitudes y alfabeto; `url` e `init?(url:)` son inversos; un enlace sin `k` da `nil`.
- [ ] **3. Implementar `SessionLink`** (aleatorio con `SystemRandomNumberGenerator`; la sesión se guarda para no cambiar el enlace en cada apertura).
- [ ] **4. Implementar `VideoTest`:** `VDONinjaOptions` con `password`, `salt: "vdo.ninja"` y `label: "IRLSuit"`; pistas creadas con `vdo.factory`; `RTCCameraVideoCapturer` con la cámara trasera principal en el formato más cercano a 1920×1080 a 30 fps; `publish(tracks:streamId:room:)`.
- [ ] **5. Pantalla "Video a OBS":** vista previa, botones Iniciar, Detener, Compartir enlace y Ping, con estado y tiempo de respuesta. Si se niega un permiso, texto explicativo y botón a Ajustes.
- [ ] **6.** Commit y push. Esperado: flujo en verde y versión nueva visible en AltStore.
- [ ] **7. Guía, prueba 2:** *iPhone:* actualizar la app, compartir el enlace a la PC. *PC, OBS:* Fuentes → + → Navegador, pegar el enlace con `&diag=1`, ancho 1920, alto 1080. *iPhone:* apagar el Wi-Fi, usar datos móviles, Iniciar, 10 minutos, Ping.
- [ ] **8. El usuario hace la prueba 2.** Pasa con 10 minutos seguidos a 25 fps o más, a 720p o más, y con respuesta al ping. Se anotan códec, ruta y latencia.

### Tarea 5: Ray-Ban por Bluetooth Classic (prueba 4)

**Files:** Create `app/Pruebas/Glasses/FrameMeter.swift`, `GlassesTest.swift`, `GlassesTestView.swift`, `app/PruebasTests/FrameMeterTests.swift`. Modify `app/project.yml`, `Info.plist`, `PruebasApp.swift`, la guía

**Interfaces — Produces:**
- `struct FrameMeter { mutating func add(time: TimeInterval, width: Int, height: Int); func fps(now: TimeInterval) -> Double; var averageFPS: Double; var longestGap: TimeInterval; var size: (width: Int, height: Int)? }`; `fps` usa una ventana de 5 s
- `@MainActor @Observable final class GlassesTest { func register() async; func start(resolution: StreamingResolution, frameRate: UInt) async; func stop() }`

- [ ] **1. Pruebas de `FrameMeter`:** 75 fotogramas en 5 s dan 15 fps; sin fotogramas durante 5 s da 0; una pausa de 2 s queda en `longestGap`; un cambio de tamaño se refleja en `size`.
- [ ] **2. Implementar `FrameMeter`.**
- [ ] **3. Paquete y permisos.** `MWDATCore` y `MWDATCamera` en la versión exacta 1.2.0. En `Info.plist`: `UISupportedExternalAccessoryProtocols` con `com.meta.ar.wearable`; `UIBackgroundModes` con `processing`, `bluetooth-central`, `bluetooth-peripheral`, `audio` y `external-accessory`; `LSApplicationQueriesSchemes` con `fb-viewapp`; `NSBluetoothAlwaysUsageDescription`; esquema `irlsuitpruebas` y diccionario `MWDAT` con `AppLinkURLScheme` = `irlsuitpruebas://`.
- [ ] **4. Implementar `GlassesTest`:** `Wearables.configure()` al abrir; registro y `handleUrl` filtrando por `metaWearablesAction`; permiso `.camera`; `createSession`, esperar `.started`, `addCamera` con códec `.raw`. Los errores del SDK se muestran con su texto.
- [ ] **5. Pantalla "Gafas":** imagen en vivo, fps actual y promedio, tamaño, pausa más larga, selector 504×896 / 360×640 y 15 / 24 / 30 fps, e interruptor "Micrófono del iPhone a la vez", que captura con el micrófono interno para comprobar que no corta la cámara.
- [ ] **6.** Commit y push. Esperado: flujo en verde.
- [ ] **7. Guía, prueba 4:** *iPhone, app Meta AI:* activar Modo desarrollador en los ajustes de las gafas. *iPhone, IRLSuit Pruebas:* registrar, conceder permiso, 5 minutos a 504×896 y 24 fps, y otros 5 con el micrófono activado. Si va por debajo de 15 fps, repetir a 360×640.
- [ ] **8. El usuario hace la prueba 4.** 15 fps o más de promedio, sin cortes: pasa. Entre 7 y 15: decide el usuario viendo la imagen. Menos de 7, sin imagen o con cortes al activar el micrófono: plan B con Streamhand.

### Tarea 6: Resultados y decisión

**Files:** Create `docs/pruebas/fase-0-resultados.md`. Modify la especificación

- [ ] **1.** Una fila por prueba: resultado, cifras medidas, versión de iOS, de OBS y del firmware de las gafas, y decisión.
- [ ] **2.** Actualizar la especificación con lo que haya cambiado.
- [ ] **3.** Commit, push y presentar al usuario la decisión de cada prueba antes de planear la fase 1.
