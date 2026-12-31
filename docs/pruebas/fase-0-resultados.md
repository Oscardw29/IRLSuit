# Resultados de la fase 0

Actualizado: 2026-12-31. Pasos de cada prueba: [guía](fase-0-guia.md).

| Prueba | Estado | Decisión |
|---|---|---|
| 1. AltStore en los dos iPhone | Pendiente del usuario | — |
| 2. Video del iPhone a OBS | Parte automática superada; falta con iPhone y datos móviles | — |
| 3. Controlar OBS desde una página | Superada como archivo local; falta la página publicada | El programa para Windows no hace falta |
| 4. Ray-Ban por Bluetooth Classic | Pendiente del usuario | — |

## Comprobado en automático

Con OBS 33.1.0 oficial en Windows, OBS WebSocket 5.7.6 y Chromium 150, en `tests/obs`:

- **Video en la fuente de navegador:** con H.264 y con VP8, la fuente empieza transparente, muestra el video, responde al ping por el canal de datos y vuelve a quedar transparente al cortar. Chrome hizo de teléfono, así que no mide calidad ni datos móviles.
- **Página puente abierta como archivo local:** cambia la escena de su propio OBS. Al principio falló porque Chromium no da `crypto.subtle` a las páginas locales; el cálculo de la contraseña ya no depende de eso.
- **Página puente publicada en internet:** sin probar. Necesita GitHub Pages activado, y puede que Chromium 150 no le permita conectarse a la propia PC.

## Mediciones del usuario

| Dato | Valor |
|---|---|
| Versión de iOS (iPhone 1 / iPhone 2) | |
| Prueba 1: caducidad antes → después, contador | |
| Prueba 2: resolución, fps, códec, ruta, latencia, cortes | |
| Prueba 2: ida y vuelta del ping | |
| Prueba 3: ¿cambia de escena desde el panel? | |
| Prueba 4: software de las gafas | |
| Prueba 4: promedio, pausa más larga y tamaño, sin micrófono | |
| Prueba 4: lo mismo con el micrófono del iPhone | |
