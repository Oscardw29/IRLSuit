# Guía de la fase 2: chat, pestañas, zoom y presets

Para IRLSuit posterior a la 0.1.22.

Actualiza IRLSuit en **AltStore → My Apps → Update**, con el iPhone conectado por cable a la PC y AltServer abierto. No la borres: perderías tus sesiones y el enlace de OBS.

## 1. Poner tu chat

1. *PC, en OBS:* abre **Paneles → Paneles de navegador personalizados** y copia la **URL** de tu chat.
2. *PC:* mándate ese enlace al iPhone. No lo muestres en directo: puede dar acceso a tu cuenta.
3. *iPhone, en IRLSuit:* abre una sesión y toca el **círculo del chat**. Pega el enlace.
4. Para agregar más paneles: **Ajustes → Paneles → Agregar panel**. El primero siempre es el chat.

## 2. Gestos

| Haz esto en el iPhone | Debe pasar |
|---|---|
| Tocar el círculo | Se abre el chat |
| Arrastrar el círculo y soltarlo | Se pega al borde más cercano |
| Mantener presionado el círculo | Tus otras pestañas salen de él. Desliza hasta una y suelta, o suelta y tócala |
| En un globo, el botón de flechas de arriba a la derecha | Pantalla dividida |
| En la pantalla dividida, arrastrar la raya del medio | Cambia el espacio de cada lado |
| Mantener **Cambiar** y deslizar a la derecha o a la izquierda | Zoom suave. Un toque corto sigue cambiando de cámara |
| Tocar el nombre de la cámara | La rueda se abre y tu cámara se sigue viendo |
| **Ajustes → Cámara**, elegir un preset | La imagen cambia en segundo y medio, sin saltos |

Para el zoom usa **Trasera automática**: pasa de un lente a otro. En las demás es digital y pierde nitidez.

## 3. Chat transparente

1. *PC, en OBS:* en **Fuentes**, abre las propiedades de tu fuente de chat y copia la **URL**. Tiene que ser un chat sin fondo; el chat emergente de Twitch o Kick suele traerlo.
2. *iPhone:* en **Ajustes → Paneles**, toca **Chat**, pega ese enlace y toca **Guardar**.
3. *iPhone:* activa **Panel de chat transparente**.

El chat queda sobre la cámara y deja pasar los toques: sirve para leer. El círculo se cambia por el botón **Pestañas**. Mantenlo presionado, desliza hasta una y suelta.

## 4. Lo nuevo después de la 0.1.22

| En el iPhone | Qué hace |
|---|---|
| Inicio | Tu batería y, después de transmitir un rato sin cargador, cuánto directo te queda. Cada sesión muestra su última imagen |
| **Ajustes → Video → Información de la transmisión** | Tamaño, fps, kb/s, códec, respuesta, pérdida y batería, arriba a la derecha |
| **Ajustes → Video → Cuadrícula** y **Nivelador** | Guías que solo ves tú. La línea se pone amarilla al estar derecho |
| Tocar **Cámara** | La imagen sale de OBS y tú la sigues viendo, oscura |
| Tocar un enlace del chat | Se abre encima del chat. **Volver** lo cierra |

## Problemas comunes

| Qué ves | Qué hacer |
|---|---|
| La app se cerró sola | Ábrela: en el inicio sale **Enviar informe**. No lleva enlaces ni mensajes |
| 4K se ve igual que 1080p en OBS | Es normal si tu fuente y tu lienzo de OBS están en 1920×1080. Mira el tamaño real en **Información de la transmisión** |
| El panel pide iniciar sesión | Hazlo ahí mismo: se recuerda. Con Google o YouTube puede fallar, porque Google suele bloquearlo dentro de otras apps |
| El panel se abrió en otra página | Toca la flecha **Volver**, arriba a la izquierda del panel |
| El panel quedó en blanco | Toca su nombre → **Recargar** |
| Un panel no suena | Es a propósito: se colaría por tu micrófono al directo |
