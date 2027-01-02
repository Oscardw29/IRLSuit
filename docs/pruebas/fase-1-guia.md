# Guía de la fase 1: la app IRLSuit

Necesitas lo mismo que en la [fase 0](fase-0-guia.md): la PC con AltServer abierto y AltStore en el iPhone. Si algo falla al instalar, mira ahí **Problemas comunes**.

Los nombres de los botones son los del diseño nuevo, desde la versión 0.1.16. Si tienes una anterior, actualiza primero.

## 1. Instalar IRLSuit

*En el iPhone, conectado por cable a la PC:*

1. Abre **AltStore → Sources → IRLSuit**. Desliza hacia abajo para refrescar.
2. Ahora salen dos apps: **IRLSuit** y **IRLSuit Pruebas**. Instala **IRLSuit**.
3. No borres IRLSuit Pruebas: falta ver su renovación y la prueba de las gafas.

Con cuenta gratis caben 3 apps por iPhone: AltStore, IRLSuit Pruebas e IRLSuit. Si AltStore dice que llegaste al límite, quita otra app que hayas instalado con él.

## 2. Crear una sesión y conectarla con OBS

1. *iPhone:* abre **IRLSuit**, toca **Nueva sesión** (o **+**, arriba a la derecha), ponle un nombre y toca **Crear**.
2. *iPhone:* toca **Enviar a mi PC** y mándate el enlace.
3. *PC, en OBS:* en **Fuentes**, pulsa **+ → Navegador**. Pega el enlace en **URL**, con **Ancho** `1920` y **Alto** `1080`.
4. *PC, en OBS:* marca la casilla para controlar el audio desde OBS y pulsa **Aceptar**.

Es un enlace nuevo, distinto al de IRLSuit Pruebas. La fuente se queda vacía y transparente hasta que transmitas.

## 3. Prueba corta, con Wi-Fi

Cuelga cualquier llamada. En el inicio, toca el botón rojo **Transmitir**: se abre la cámara y sale al aire sola. Si prefieres ver la cámara antes, toca el nombre de la sesión y luego **Transmitir**.

Arriba, en el centro, debe decir **Al aire** con el tiempo. Mira OBS mientras haces cada cosa:

| En el iPhone | En OBS debe pasar |
|---|---|
| Empezar | La imagen entra suave y se oye tu voz |
| **Cambiar** | Pasa a tu otra cámara sin cuadro negro. El desenfoque solo lo ves tú |
| Tocar el nombre de la cámara, girar el círculo y **Usar esta cámara** | Cambia sin cuadro negro |
| Apagar la cámara | La imagen sale suave y **tu voz sigue** |
| Silenciar | La imagen sigue y tu voz no |
| Ajustes (arriba a la derecha) → **Cámara** → mover el zoom | No se corta |
| Girar el iPhone | La imagen pasa de horizontal a vertical |
| Ajustes → **Video** → apagar **Girar automáticamente** y girar | La imagen sigue horizontal y derecha |
| Conectar tu micrófono por cable | Se oye ese micrófono |
| Ir a otra app 5 segundos y volver | La imagen sale y vuelve suave |
| Modo avión 15 segundos | La imagen sale y vuelve sola |
| Detener, llamar a alguien, **Transmitir** y colgar | La imagen sale durante la llamada; tu voz llega sola unos segundos después de colgar |
| Detener | La imagen y el sonido salen suave |

## 4. Prueba de una hora

Con datos móviles y fuera de casa. Durante la hora recibe una llamada, cambia de cámara y camina por sitios con mala señal.

**Pasa si** en OBS nunca hubo un cuadro negro ni una imagen congelada más de 2 segundos, y todo volvió solo.

**Anota:** la batería al empezar y al terminar, si se calentó y los **Datos** que marca el indicador de arriba en el centro al tocarlo.
