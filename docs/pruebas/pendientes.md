# Pruebas pendientes

Lo que ya está hecho, pero todavía no se ha comprobado en el iPhone. Se actualiza cada vez que se avanza sin probar algo.

Última actualización: 2 de enero de 2027, con IRLSuit 0.1.22 (fase 2).

## Antes de usar la app en un directo de verdad

Necesitas: el iPhone 17 Pro Max con IRLSuit 0.1.18 o posterior, y en la PC, OBS con la fuente IRLSuit puesta.

| # | En el iPhone | Debe pasar |
|---|---|---|
| ☐ 1 | Tocar el nombre de la cámara, elegir **Frontal** y ponerlo de pie y en horizontal | En OBS la imagen sale derecha las dos veces |
| ☐ 2 | Lo mismo con **Frontal ancha** | Igual |
| ☐ 3 | **Ajustes → Video → Estabilización** encendida y mover la mano frente a la cámara | El visor te sigue sin retraso |
| ☐ 4 | Llamar a alguien, tocar **Transmitir**, colgar y hablar | Tu voz llega a OBS sola en unos segundos |
| ☐ 5 | Transmitir y **recibir** una llamada; contestar y colgar | El video sigue y tu voz vuelve sola |
| ☐ 6 | **Cambiar** varias veces seguidas | Sin cuadro negro en OBS |
| ☐ 7 | Apagar **Cámara** | La imagen sale suave y tu voz sigue |
| ☐ 8 | **Ajustes → Video** → apagar **Girar automáticamente** y girar | La imagen conserva su forma y sigue derecha |
| ☐ 9 | Modo avión 15 segundos | La imagen sale y vuelve sola |
| ☐ 10 | Ir a otra app 5 segundos y volver | La imagen sale y vuelve suave |
| ☐ 11 | Conectar el DJI por cable y elegirlo en **Ajustes → Audio → Micrófono** | Se oye ese micrófono |
| ☐ 12 | Desconectar el DJI en directo | Avisa y sigue con el micrófono del iPhone |
| ☐ 13 | Cambiar ganancia, puerta de ruido y latencia en directo | Se nota el cambio y no se corta |

## La prueba larga de la fase 1

- ☐ **14.** Una hora en la calle con datos móviles, cambiando de cámara, con una llamada y con mala señal. En OBS no debe haber cuadros negros ni imagen congelada más de 2 segundos. Anota batería al empezar y al terminar, si se calentó y los **Datos** que salen al tocar el indicador de arriba.

## De la fase 2

Pasos para preparar los paneles: [guía de la fase 2](fase-2-guia.md).

| # | En el iPhone | Debe pasar |
|---|---|---|
| ☐ 17 | Pegar el enlace de tu chat de siempre y abrir el círculo | Se ve el chat; si inicias sesión, puedes escribir |
| ☐ 18 | En directo, tocar cosas que suenen dentro de un panel, como una alerta de prueba | En el iPhone y en OBS no se oye nada del panel, y tu voz sigue |
| ☐ 19 | En directo, tocar un enlace del chat | Se abre dentro del panel, sin salir de IRLSuit, y el video sigue en OBS |
| ☐ 20 | Mantener el círculo presionado, de pie y en horizontal | Las pestañas salen de él y ninguna se sale de la pantalla |
| ☐ 21 | Mantener **Cambiar** y deslizar | Zoom suave, también entre lentes con **Trasera automática** |
| ☐ 22 | Probar los siete presets en la calle y en un cuarto, mirando OBS | El cambio es gradual, también al volver a Auto |
| ☐ 23 | Chat transparente con tu chat sin fondo | Se lee sobre la cámara y los toques pasan |
| ☐ 24 | Mantener **Pestañas**, deslizar y soltar | Se abre esa pestaña en pantalla dividida |
| ☐ 25 | Escribir en el chat en pantalla dividida | El teclado no tapa el texto y la cámara no cambia en OBS |
| ☐ 26 | Cerrar el chat 5 minutos y volver a abrirlo | Aparecen los mensajes nuevos |
| ☐ 27 | 20 minutos en directo con el chat abierto, girando y cambiando de pestaña | OBS no nota nada. Anota si el iPhone se calienta |

## De la fase 0

- ☐ **15. Renovación con AltStore, en los dos iPhone.** Con AltServer abierto en la PC: **AltStore → My Apps → Refresh All**. Debe volver a marcar 7 días. La firma caduca el **viernes 8 de enero**: 4:47 p. m. en el primer iPhone y 5:12 p. m. en el 15 Pro Max.
- ☐ **16. Ray-Ban.** Espera tu verificación de desarrollador con Meta. No frena nada hasta la fase 5.

## Ya confirmado por ti

- Video del iPhone a OBS con imagen y sonido, estable en H.264 a 1080p.
- OBS se controla desde el panel.
- IRLSuit se instala con AltStore en los dos iPhone.
