# Resultados de la fase 0

Actualizado: 2027-01-01. Pasos de cada prueba: [guía](fase-0-guia.md).

| Prueba | Estado | Decisión |
|---|---|---|
| 1. AltStore en los dos iPhone | Se instala en los dos iPhone. En el primero conserva los datos tras Refresh All. Falta la comprobación en el segundo y confirmar la renovación en los dos. | — |
| 2. Video del iPhone a OBS | El video del iPhone llega a OBS. Falta confirmar sonido, datos móviles y 10 minutos seguidos | — |
| 3. Controlar OBS desde una página | Superada en OBS 33 de prueba, publicada y como archivo local; falta el panel en la PC del usuario | Página publicada, con el archivo local de reserva. El programa para Windows no hace falta. |
| 4. Ray-Ban por Bluetooth Classic | Frenada: Meta exige [cuenta de desarrollador verificada](https://developers.meta.com/blog/submissions-open-ai-glasses/) para el modo desarrollador desde el 9 de diciembre de 2026 | El usuario decide si se verifica. No frena las fases 1 a 4. |

## Comprobado en automático

Con OBS 33.1.0 oficial en Windows, OBS WebSocket 5.7.6 y Chromium 150, en `tests/obs`:

- **Video en la fuente de navegador:** con H.264 y con VP8, por la red real de VDO.Ninja, la fuente empieza transparente, muestra el video con el sonido activo aunque el teléfono llegue 25 s después, responde al ping por el canal de datos y vuelve a quedar transparente al cortar. Chrome hizo de teléfono, así que no mide calidad ni datos móviles.
- **Reconexión:** con un servidor simulado, cerrar la app a la fuerza y reabrirla recupera el video, y perder solo la señalización no lo corta ni lo duplica.
- **App:** compila con los SDK de VDO.Ninja y de Meta, abre en el simulador y sus pruebas pasan. Las gafas no tienen prueba automática.
- **Página puente abierta como archivo local:** cambia la escena de su propio OBS. Al principio falló porque Chromium no da `crypto.subtle` a las páginas locales; el cálculo de la contraseña ya no depende de eso.
- **Página puente publicada en internet:** también cambia la escena. Chromium 150 bloquea que un sitio de internet hable con la propia PC, pero [OBS hizo una excepción para WebSocket](https://github.com/obsproject/obs-browser/pull/538). Sus desarrolladores planean pedir permiso al usuario en una versión futura, así que `tests/obs` debe repetirse con cada versión grande de OBS.

## Mediciones del usuario

| Dato | Valor |
|---|---|
| Versión de iOS (iPhone 1 / iPhone 2) | |
| Prueba 1: caducidad antes → después, contador | iPhone 1: caduca el 2027-01-08 a las 16:47, igual tras Refresh All el mismo día; contador 128 → 128. iPhone 2: caduca el 2027-01-08 a las 17:12; contador sin anotar. La fecha sale del perfil incluido al instalar, que AltStore posiblemente no toca al renovar. |
| Prueba 2: resolución, fps, códec, ruta, latencia, cortes | 1280×720 a 30 fps, VP8, ruta directa (srflx/srflx), 33 ms, 1 paquete perdido. Al detener e iniciar varias veces, a veces sale 1920×1080 con H.264. |
| Prueba 2: ida y vuelta del ping y si se oye en OBS | |
| Prueba 3: ¿cambia de escena desde el panel? | |
| Prueba 4: software de las gafas | |
| Prueba 4: promedio, pausa más larga y tamaño, sin micrófono | |
| Prueba 4: lo mismo con el micrófono del iPhone | |

## Para la fase 1

- **Cambio de H.264 a VP8 a media transmisión, con caída de fps:** lo vio el usuario en la página 6edb5c1, que ya pedía H.264 primero. Hipótesis: Chromium anuncia H.264 de nivel 3.1 (720p a 30 fps) y el codificador del iPhone falla al subir a 1080p. Desde que la página anuncia nivel 5.2 (ce8be3a), el usuario confirma que se mantiene en H.264 también a 1920×1080.
- **Resolución variable:** WebRTC la ajusta según la red. Hay que dar un bitrate inicial y máximo acordes a la resolución elegida. El usuario ve que baja a 720p con mucho movimiento. Añadir en ajustes qué priorizar: nitidez (resolución fija) o fluidez.
- **Sonido en cero, causa encontrada:** el iPhone estaba en una llamada y iOS no da el micrófono a otra app mientras dura. La 0.0.7 lo mostró como "Session activation failed"; sin la llamada, funciona. La app real debe seguir enviando el video, avisar "Micrófono ocupado por una llamada" y recuperar el sonido sola al colgar.
- **Caídas a 2-5 fps durante unos segundos:** causa sin confirmar. La 0.0.7 muestra si frena la red o el procesador y guarda el peor momento. La página de OBS ya pide H.264 primero.
