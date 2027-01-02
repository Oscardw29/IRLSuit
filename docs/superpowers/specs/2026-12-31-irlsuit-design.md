# IRLSuit: diseño

Fecha: 2026-12-31. Estado: aprobado el 2026-12-31.

## Qué es y para qué

IRLSuit es una app de iPhone para transmitir en exteriores. El creador manda a su OBS, desde cualquier lugar, la cámara del teléfono, unas gafas Ray-Ban Meta o la pantalla. Desde el mismo teléfono, o desde un segundo, lee el chat y controla OBS.

La idea de fondo: salir a la calle con uno o dos teléfonos y no depender de nadie frente a la computadora.

## Objetivos

1. Cámara y micrófono del iPhone hacia OBS por internet, sin abrir puertos ni pagar servidor.
2. La fuente en OBS aparece y desaparece con fade sobre fondo transparente, también cuando se cae la conexión.
3. Chat, paneles y control de OBS dentro de la app, sin salir de la cámara.
4. Segundo teléfono como control remoto del primero.
5. Ray-Ban Meta como una cámara más de la lista.
6. Cámara y micrófono se eligen por separado.
7. Sesiones guardadas en el dispositivo con toda su configuración.
8. Interfaz limpia, estilo iOS 26 (Liquid Glass), en vertical y horizontal.

## Fuera de alcance

- Transmitir directo a Twitch, Kick o YouTube sin pasar por OBS.
- Android y iPad.
- App Store y TestFlight.
- Sumar varias redes a la vez (bonding).
- Cuentas de usuario, nube o sincronización entre teléfonos.

## Lo que sería un fracaso aunque funcione

- Que abrir ajustes, rotar, cambiar de cámara o abrir el chat corte o congele la transmisión.
- Que en OBS se vea un cuadro negro, un ícono de carga o el último fotograma congelado al perder señal.
- Una pantalla cargada de botones.
- Que alguien ajeno pueda controlar tu OBS o entrar a tu cámara.

## Límites que condicionan el diseño

| Límite | Consecuencia |
|---|---|
| Sin cuenta Apple Developer de pago | Se instala con AltStore y un Apple ID gratis. La firma dura 7 días y AltServer la renueva en segundo plano en el mismo Wi-Fi. |
| No hay Mac | Se compila en GitHub Actions (runners macOS), gratis mientras el repositorio sea público. |
| iOS apaga la cámara cuando la app pasa a segundo plano | Por eso chat y paneles viven dentro de la app. El audio sí puede seguir. |
| Las Ray-Ban por Wi-Fi exigen permisos que Apple no da a cuentas gratis | Se usan por Bluetooth Classic, con menos calidad. Ver "Ray-Ban". |
| El micrófono de las gafas corta su cámara | Con las gafas como cámara, el audio sale del iPhone o de otro micrófono. |
| Hasta donde sabemos, iOS solo acepta cámaras USB en el iPad (sin verificar para iOS 27) | La lista tiene las cámaras del iPhone, las gafas y la pantalla. |

## Alternativas consideradas

**Forma de la app**

| Opción | A favor | En contra |
|---|---|---|
| **Nativa con AltStore (elegida)** | Control completo de cámara y audio, gafas, pantalla, diseño nativo | Hay que renovar cada 7 días (automático en casa) |
| App web | Sin instalación ni caducidad | Sin gafas, sin compartir pantalla, control manual muy limitado |
| Nativa con cuenta de pago | Un año de firma, gafas en buena calidad | 99 USD al año; descartada por el usuario |

**Camino del video**

| Opción | A favor | En contra |
|---|---|---|
| **Red de VDO.Ninja con su SDK (elegida)** | Sin servidor ni costo, funciona con datos móviles | Dependemos de su servicio y condiciones |
| Servidor propio | Control total | Costo y mantenimiento |

**Control de OBS desde fuera de casa** (elección del diseño)

| Opción | A favor | En contra |
|---|---|---|
| **Página puente dentro de OBS (propuesta)** | No se abren puertos; la contraseña de OBS no sale de la PC | Hay que comprobar que OBS le permita hablar con su propio WebSocket |
| Conexión directa a OBS WebSocket | Sencilla | Solo sirve en el mismo Wi-Fi o con VPN |
| Programa para Windows | La más robusta | Otra cosa que instalar y mantener. Es el plan B. |

## Arquitectura

```
  iPhone 1 (cámara)                        PC con OBS
 ┌──────────────────┐   video + audio    ┌─────────────────────────┐
 │ App IRLSuit      │ ─────────────────► │ Página "fuente"         │
 │  cámara / gafas  │      WebRTC        │  fade + transparencia   │
 │  micrófono       │                    ├─────────────────────────┤
 │  sesión          │ ◄────────────────► │ Página "puente" (panel) │
 └────────▲─────────┘  órdenes + estado  │   │ ws://127.0.0.1:4455 │
          │            + vista del lienzo│   ▼                     │
          │ órdenes + estado + visor     │ OBS WebSocket           │
 ┌────────▼─────────┐                    └────────────▲────────────┘
 │ iPhone 2         │ ◄───────────────────────────────┘
 │ (control)        │        órdenes + estado de OBS
 └──────────────────┘
      VDO.Ninja solo presenta a los equipos; el video va cifrado entre ellos
      (o por su retransmisor cuando la red no permite conexión directa).
```

| Pieza | Qué hace | Tecnología |
|---|---|---|
| App | Captura, visor, paneles, sesiones, control | Swift 6, SwiftUI, iOS 26+ |
| Núcleo | Modelos, protocolo de mensajes, reglas; sin interfaz ni cámara, para probarlo solo | Paquete Swift |
| Extensión de pantalla | Captura la pantalla del iPhone | ReplayKit |
| Página fuente | Recibe el video en OBS | Web, SDK de VDO.Ninja para JavaScript |
| Página puente | Une el teléfono con OBS WebSocket | Web, el mismo SDK |

Las páginas se publican en GitHub Pages desde este repositorio.

## La app, pantalla por pantalla

### Inicio

Lista de sesiones guardadas, "Nueva sesión" y "Controlar otro teléfono". Tocar una sesión abre el visor con su configuración, todavía sin transmitir. Se puede renombrar, duplicar y borrar.

Al crear una sesión se genera su enlace para OBS, con botones de copiar y compartir y una guía corta.

### Visor (mockup 1)

![Visor](../../mockups/1-visor.webp)

De izquierda a derecha: micrófono, cámara, intercambiar, lista de cámaras, chat, teléfono, ajustes.

- **Tocar la imagen** oculta o muestra los controles.
- **Micrófono:** silencia. El botón cambia de verde a gris con el ícono tachado.
- **Cámara:** la apaga. En OBS la imagen se va con fade y el audio sigue.
- **Intercambiar:** alterna entre la cámara A y la B, que se eligen en ajustes. Mantenerlo presionado y deslizar hace zoom.
- **Lista:** todas las cámaras disponibles, incluidas las gafas y "Pantalla del iPhone".
- **Chat (cambiado el 2027-01-02):** círculo flotante que se arrastra. Un toque abre el globo; mantenerlo presionado abre las demás pestañas en abanico. Con **chat transparente**, el chat va sobre la cámara sin fondo, el círculo se cambia por el botón Pestañas y las pestañas solo se abren en pantalla dividida.
- **Teléfono:** verde para empezar a transmitir, rojo para detener.
- **Ajustes:** ventana encima de todo que oscurece el fondo. La transmisión no se interrumpe.

Arriba, un indicador pequeño muestra estado, calidad de red y tiempo al aire.

### Pantalla dividida (mockup 2)

![Pantalla dividida](../../mockups/2-pantalla-dividida.webp)

- Se activa con el botón de ampliar del globo de chat y se cierra desde la barra de pestañas.
- En horizontal, panel a la izquierda y visor a la derecha. En vertical, visor arriba y panel abajo. El divisor se arrastra.
- El visor muestra el cuadro exacto que se envía (16:9, 9:16 o el que sea), con bandas negras si hacen falta.
- El botón de chat desaparece del visor.
- Pestañas: Chat y OBS fijas, más las que agregues con nombre y enlace. Las pestañas siguen cargadas al cambiar entre ellas.

### Pestaña OBS

- **Arriba:** vista en vivo del lienzo de OBS.
- **Escenas:** lista vertical; tocar una la pone al aire.
- **Fuentes** de la escena actual: tocar una la muestra u oculta.
- **Audio:** lista desplegable de fuentes con audio, medidor en vivo, volumen y silencio.
- **Transmisión:** iniciar y detener el directo principal de OBS y la grabación. Iniciar y detener el directo pide confirmación.
- **Panel personalizado:** si haces multistream, esa columna se sustituye por el enlace que indiques.

### Doble teléfono (mockup 3)

![Doble teléfono](../../mockups/3-doble-telefono.png)

- **La primera vez** el segundo teléfono escanea un código QR en los ajustes del primero. Quedan emparejados.
- **Después**, en el segundo se toca "Controlar otro teléfono" y el primero pasa solo a modo cámara. El primero debe tener la app abierta en la sesión.
- **El primero** muestra solo el visor. Un toque deja ver "Controlado por otro teléfono" y el botón para salir.
- **El segundo**, en vertical: arriba un panel intercambiable (visor de la cámara, OBS u otra pestaña), en medio el chat y abajo los controles.
- Con el panel de OBS arriba, el ojo de la esquina despliega los controles de OBS sobre el chat, dejando ver una parte del chat debajo.
- Si se pierde el segundo teléfono, el primero sigue transmitiendo y recupera sus controles con un toque.
- El visor del segundo recibe una copia ligera (360p) para no gastar el doble de datos ni quitarle calidad a OBS.
- **Lo que solo el segundo puede hacer sin riesgo (pedido el 2027-01-02):** ahí no hay cámara que perder, así que los enlaces del chat se abren en su app o en Safari, se puede salir de IRLSuit y los paneles suenan con normalidad, con un botón para activar o quitar el sonido. En el teléfono que transmite, los enlaces se quedan dentro del panel y los paneles van siempre mudos: no deben oírse en el directo.

### Ajustes

| Sección | Opciones |
|---|---|
| Video | Resolución (720p, 1080p, 4K si la cámara puede), fps (24, 30, 60), bitrate máximo, estabilización, y qué cuidar cuando la red no alcanza: fluidez (inicial, baja la resolución) o nitidez (mantiene la resolución, bajan los fps) |
| Cámara | Zoom, ISO, exposición, enfoque y balance de blancos; los cuatro últimos con botón Auto. Cámaras A y B. Presets por situación con transición gradual. |
| Orientación | "Rotar automáticamente" (activado). Desactivado, conserva la relación de aspecto del momento. |
| Audio | Entrada, ganancia, cancelación de ruido, puerta de ruido, cancelación de eco, frecuencia, latencia |
| Chat y paneles | Enlace de chat, pestañas, panel personalizado |
| OBS | Enlaces de la fuente y del puente, duración del fade, regenerar enlaces |
| Segundo teléfono | Emparejar, desemparejar |
| Gafas | Conectar Ray-Ban, estado y batería |

Las opciones que una cámara o un micrófono no admite se muestran desactivadas con el motivo.

## Comportamientos que importan

### Fade en OBS

- **Entrada:** el fade empieza cuando ya se dibujó el primer fotograma, nunca antes.
- **Pérdida de señal:** 1,5 s sin fotogramas nuevos inicia la salida. El audio baja a la par.
- **Detener:** el teléfono avisa y la salida empieza al instante.
- **Recuperación:** reconecta sola, sin límite de intentos, y vuelve a entrar con fade.
- Duración inicial de 500 ms, ajustable. Fondo siempre transparente, sin textos ni íconos.

### Rotación

- **Automática:** al girar el teléfono, el envío pasa de 16:9 a 9:16 y al revés.
- **Bloqueada:** se conserva la relación de aspecto. La imagen sigue derecha: se recorta del sensor en vez de salir acostada.
- La interfaz gira siempre, en los dos casos.

### Cambio de cámara

Hay una sola salida de video y se cambia lo que la alimenta, sin reconectar. El último fotograma se mantiene hasta que llega el primero de la nueva cámara.

### Salir de la app o recibir una llamada

El audio sigue al aire si iOS lo permite. El video se va con fade, porque iOS apaga la cámara, y vuelve con fade al regresar. Nunca se corta la sesión.

### Audio

- La app no reproduce sonido, así que no hay eco que cancelar. Ese ajuste se añade cuando la app reproduzca algo, como el sonido del chat o de OBS.
- Durante una llamada, iOS no da el micrófono a otra app. El video sigue, la app avisa que el micrófono está ocupado y el sonido vuelve solo al terminar la llamada.
- El micrófono elegido se respeta aunque se conecte otro. Si se desconecta, se avisa y se usa el del iPhone.
- **Latencia** tiene tres niveles: baja, equilibrada (inicial) y estable. Ajusta el búfer del teléfono y el de la página en OBS. Más latencia aguanta mejor una red mala.
- Si iOS no permite ajustar la ganancia de un micrófono, se aplica por software.

### Escuchar OBS con audífonos (pedido el 2027-01-02)

- **Dos teléfonos:** el segundo reproduce el sonido de OBS completo y el de los paneles, por su altavoz o por audífonos. El primero no suena nunca.
- **Un teléfono:** lo mismo, pero **solo con audífonos conectados**. Sin ellos se calla al instante, para que nada entre por el micrófono. Opción apagada de inicio.
- **Cómo sale de OBS:** OBS WebSocket no envía sonido. Hace falta llevar el audio de monitoreo de OBS a un cable de audio virtual en la PC y que la página puente lo envíe. Los documentos de VDO.Ninja describen ese camino (https://docs.vdo.ninja/guides/audio). Hay que probarlo en la fase 3, porque la página dentro de OBS puede necesitar una opción de arranque para leer audio; si no funciona, se abre en el navegador.
- **Riesgo a medir:** reproducir y grabar a la vez en el iPhone, sobre todo con audífonos Bluetooth, no debe quitarle el micrófono a la transmisión.

### Ray-Ban Meta

- Usan el SDK oficial de Meta por **Bluetooth Classic**, que no requiere permisos de pago.
- Meta no publica cifras para esta vía y avisa de menos resolución y fps. Hay reportes de terceros muy dispares, desde 7 fps. Se pide 504×896 y se mide en la fase 0.
- Su imagen siempre es vertical. En una sesión 16:9 se verá centrada, con los lados transparentes en OBS.
- El micrófono de las gafas no se ofrece mientras ellas son la cámara.
- Requieren la app Meta AI con el modo desarrollador activado, que puede apagarse tras actualizar las gafas. Desde diciembre de 2026, Meta exige además una cuenta de desarrollador verificada con identificación para activarlo.
- Según otro proyecto, las gafas solo admiten una app externa registrada a la vez: al usar IRLSuit habría que quitar Streamhand, y al revés.
- **Plan B:** la app Streamhand, que ya transmite desde estas gafas y se lleva a OBS con un enlace. Ese enlace es de su plan de pago y las gafas no aparecerían en la lista de cámaras de IRLSuit.

### Compartir pantalla

Se elige en la lista de cámaras y iOS pide confirmación. La cámara se detiene, el micrófono sigue y se puede salir de la app. Al terminar, vuelve la cámara anterior.

### Seguridad

- Cada sesión tiene identificador y clave aleatorios. La clave va tras el `#` del enlace, que el navegador no envía al servidor web, y en el llavero del iPhone.
- La contraseña de OBS WebSocket se escribe en la página puente y se queda en la PC.
- "Regenerar enlaces" invalida los anteriores.
- Los enlaces dan acceso: la app avisa que no se muestren en directo.
- El repositorio y los instalables son públicos, así que nunca contienen claves.

## Instalación y actualizaciones

1. GitHub Actions compila cada versión y la publica en Releases.
2. El repositorio ofrece una "fuente" de AltStore. Se agrega una vez y las versiones nuevas aparecen ahí.
3. AltStore firma e instala con el Apple ID del usuario, en cada teléfono.

## Fases

Cada fase termina en algo que se puede usar y tiene su propio plan.

| Fase | Contenido | Se da por buena cuando |
|---|---|---|
| **0. Pruebas de riesgo** | Cuatro pruebas desechables (abajo) | Hay respuesta a las cuatro |
| **1. Cámara a OBS** | Visor, controles, cámaras A/B, micrófonos, ajustes, rotación, sesiones, fade | Una hora de directo con datos móviles, con caídas de red provocadas y sin cuadros negros |
| **2. Chat y pantalla dividida** | Globo de chat, pestañas, divisor, vertical y horizontal | Chat y visor a la vez sin afectar la transmisión |
| **3. Panel de OBS** | Página puente y pestaña OBS completa | Cambio de escena, volumen y directo desde fuera de casa |
| **4. Doble teléfono** | Emparejado, modo cámara, modo control | El segundo controla todo; si se cae, el primero sigue al aire |
| **5. Ray-Ban** | Gafas en la lista de cámaras | Gafas como cámara con otro micrófono, 20 minutos seguidos |
| **6. Compartir pantalla** | Extensión de pantalla | Pantalla en OBS mientras se usa otra app |

### Pruebas de la fase 0

| Prueba | Si falla |
|---|---|
| Una app vacía se instala y se renueva con AltStore en los dos iPhone | Probar SideStore; si tampoco, replantear la forma de la app antes de seguir |
| El iPhone envía video a una página en OBS con el SDK de VDO.Ninja | Usar solo la parte de protocolo del SDK con WebRTC propio |
| La página puente dentro de OBS controla OBS WebSocket | Programa pequeño para Windows |
| Las gafas dan video por Bluetooth Classic con firma gratuita | Plan B con Streamhand |

## Decisiones propuestas en este documento

Las puso el diseño, no el usuario; conviene revisarlas:

1. **Caja de texto del chat.** El mockup 3 tiene una propia con botón de enviar. Se propone usar la que ya trae el panel de chat, porque una propia exige conectar tu cuenta de cada plataforma.
2. **Botón de teléfono** verde para iniciar y rojo para detener.
3. **Pantalla dividida** se abre desde el globo de chat.
4. **Rotación bloqueada** con la imagen derecha y recortada.
5. **Apagar la cámara** la quita de OBS con fade y deja el audio.
6. **Orden de las fases**, con las gafas en la quinta porque su prueba de riesgo ya va en la primera.

## Lo que queda al criterio de quien construya

- Formato del guardado local, estructura de carpetas y nombres.
- Códec de video, con preferencia por el que acelera el iPhone por hardware.
- Cadencia de la vista del lienzo de OBS y del medidor de audio.
- Forma de los mensajes entre teléfonos y puente, siempre con número de versión.
- Fijar el SDK de VDO.Ninja a una revisión concreta: su paquete Swift se distribuye sin versiones.

## Pendiente antes de la fase 3

Qué plugin de multistream se usa en OBS. Si no ofrece un panel web ni acepta órdenes por OBS WebSocket, la columna de transmisión solo controlará el directo principal.

## Fuentes

- SDK de VDO.Ninja: https://github.com/steveseguin/ninjasdk
- SDK de Meta: https://github.com/meta/meta-wearables-dat-ios
- MetaStream, app abierta parecida que exige cuenta de pago para las gafas por Wi-Fi: https://github.com/saeedkolivand/meta-stream
- Bluetooth Classic con cuenta gratis, recomendado por un mantenedor de Meta: https://github.com/meta/meta-wearables-dat-ios/issues/276
- Micrófono de las gafas y cámara a la vez: https://github.com/facebook/meta-wearables-dat-ios/issues/354
- Protocolo de OBS WebSocket: https://github.com/obsproject/obs-websocket/blob/master/docs/generated/protocol.md
- AltStore: https://github.com/altstoreio/AltStore
- Streamhand: https://thestreamhand.com/
