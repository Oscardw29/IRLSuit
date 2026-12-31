# Guía de pruebas de la fase 0

Cada paso dice en qué equipo se hace. Si algo no sale como dice aquí, anota el texto exacto del error o toma una captura y sigue con la siguiente prueba.

## Antes de empezar: publicar las páginas

Hace falta para las pruebas 2 y 3. Se hace una sola vez, en el navegador de la PC, con tu cuenta de GitHub iniciada:

1. Abre `https://github.com/Oscardw29/IRLSuit/settings/pages`
2. En **Build and deployment**, abre la lista **Source** y elige **GitHub Actions**. Se guarda solo.
3. Avísame, para que yo lance la publicación y compruebe que quedó.

## Prueba 1: instalar y renovar la app con AltStore

Usa el mismo Apple ID gratis en los dos iPhone. AltStore envía la contraseña solo a Apple; si prefieres, crea un Apple ID aparte para esto.

### A. En la PC con Windows (una sola vez)

1. Abre **Microsoft Store**, busca **iTunes** e instálalo.
2. En el navegador, descarga AltServer: `https://cdn.altstore.io/file/altstore/altinstaller.zip`
3. Extrae el archivo `altinstaller.zip` y ejecuta **Setup.exe**.
4. En la búsqueda de Windows escribe **AltServer**, haz clic derecho y elige **Ejecutar como administrador**.
5. Si Windows pregunta por el firewall, marca **Redes privadas** y acepta.

AltServer no abre ninguna ventana: queda como un ícono de rombo junto al reloj, a veces dentro de la flecha **^**.

### B. En la PC, con el iPhone conectado por cable

Haz esta parte y la C con el iPhone 1, y luego repítelas con el iPhone 2.

1. Desbloquea el iPhone y toca **Confiar** cuando lo pregunte.
2. En **iTunes**, inicia sesión con tu Apple ID.
3. En iTunes, haz clic en el ícono pequeño del iPhone, baja a **Opciones**, marca **Sincronizar con este iPhone mediante Wi-Fi** y pulsa **Aplicar**.
4. Junto al reloj, haz clic en el ícono de AltServer → **Install AltStore** → el nombre de tu iPhone.
5. Escribe el correo y la contraseña de tu Apple ID.
6. Espera el aviso de que AltStore quedó instalado.

### C. En el iPhone

1. **Ajustes → General → VPN y gestión de dispositivos** → toca tu correo → **Confiar**.
2. **Ajustes → Privacidad y seguridad → Modo de desarrollador** → actívalo. El iPhone se reinicia y vuelve a preguntar: acepta.
3. Abre **AltStore** → pestaña **Settings** → inicia sesión con el mismo Apple ID y deja activado **Background Refresh**.
4. En AltStore, abre la pestaña **Sources**, toca **+** y pega esta dirección:

   ```
   https://github.com/Oscardw29/IRLSuit/releases/latest/download/apps.json
   ```

5. Abre la fuente **IRLSuit** e instala **IRLSuit Pruebas**. El iPhone y la PC deben estar en el mismo Wi-Fi, con AltServer abierto.

### D. Comprobar

1. Abre **IRLSuit Pruebas → 1. Instalación**. Anota el día y la hora de **Caduca**.
2. Toca **Sumar 1** hasta que el contador marque **5**.
3. En AltStore, pestaña **My Apps**, toca **Refresh All**.
4. Vuelve a abrir IRLSuit Pruebas.

**Pasa si** la caducidad avanzó (si renuevas el mismo día, solo cambia la hora) y el contador sigue en 5, en los dos iPhone.

En los días siguientes, sin tocar nada, abre la app de vez en cuando con la PC encendida y en el mismo Wi-Fi: la fecha de **Caduca** debería avanzar sola.

## Prueba 2: video del iPhone a OBS

Necesitas la versión de IRLSuit Pruebas que tiene la opción **2. Video a OBS**. Si no la ves, actualiza la app en AltStore, pestaña **My Apps**.

### A. En el iPhone

1. Abre **IRLSuit Pruebas → 2. Video a OBS**.
2. Toca **Compartir enlace con datos técnicos** y mándatelo a la PC (por ejemplo, por tu chat de WhatsApp contigo mismo).

El enlace da acceso a tu cámara: no lo publiques ni lo muestres en directo. Si se escapa, toca **Crear un enlace nuevo**.

### B. En la PC, en OBS

1. En **Fuentes**, pulsa **+ → Navegador** (Browser), ponle de nombre `IRLSuit` y acepta.
2. En **URL**, pega el enlace completo.
3. **Ancho:** `1920`. **Alto:** `1080`.
4. Marca la casilla que permite controlar el audio desde OBS, para ver el sonido en el mezclador.
5. Deja sin marcar **Apagar fuente cuando no sea visible** y pulsa **Aceptar**.

Arriba a la izquierda de la fuente debe decir **Esperando al teléfono**. Si dice **Error** o no cambia, selecciona la fuente y pulsa **Actualizar**.

### C. En el iPhone

1. Apaga el Wi-Fi desde **Ajustes → Wi-Fi**, para usar datos móviles.
2. Pon el iPhone en horizontal, toca **Iniciar** y permite cámara y micrófono.
3. Déjalo 10 minutos en horizontal, apuntando a algo que se mueva, y habla de vez en cuando. Cada tanto mira en OBS la línea de resolución y fps.
4. Toca **Ping** y anota **Ida y vuelta** y **Sonido en OBS**.
5. Toca **Detener**: la imagen debe desaparecer de OBS y dejar ver lo que haya detrás.

**Pasa si** se mantuvo 10 minutos a 25 fps o más, a 1280×720 o más, el ping respondió y **tu voz se oye** en OBS (la barra de la fuente se mueve en el mezclador).

**Anota:** las líneas de datos que muestra OBS y si hubo cortes.

## Prueba 3: controlar OBS desde una página

Todo en la PC, con OBS 33 o posterior (**Ayuda → Acerca de** muestra la versión).

1. **Herramientas → Ajustes del servidor WebSocket**.
2. Marca **Habilitar servidor WebSocket**. El **Puerto del servidor** debe ser `4455`.
3. Pulsa **Aplicar**, luego **Mostrar información de conexión**, y junto a **Contraseña del servidor** pulsa **Copiar**.
4. **Paneles → Paneles de navegador personalizados…**
5. **Nombre del panel:** `IRLSuit`. **URL:** `https://oscardw29.github.io/IRLSuit/puente/`. Pulsa **Aplicar**.
6. En el panel que aparece, pega la contraseña y pulsa **Conectar**.
7. Pulsa una escena distinta de la actual.

**Pasa si** el panel muestra tus escenas y OBS cambia a la que pulsaste. Si se queda en **OBS no responde**, con el servidor habilitado, anótalo: ya hay una alternativa probada.

La contraseña se guarda solo en ese panel, en tu PC.

## Prueba 4: Ray-Ban Meta

Carga las gafas al menos al 50 %. Si tienes Streamhand registrada con las gafas, puede que haya que quitarla: dicen que solo admiten una app externa a la vez.

### A. En el iPhone, app Meta AI

1. Abre los ajustes de tus gafas y activa **Modo desarrollador** (Developer Mode). Si no aparece, actualiza la app y las gafas.

### B. En el iPhone, IRLSuit Pruebas → 4. Gafas

1. Ponte las gafas.
2. Toca **Conectar con Meta AI**, autoriza y vuelve a la app.
3. Deja **504×896** y **24 fps**, y toca **Iniciar**. La primera vez Meta AI pide permiso de cámara.
4. Camina 5 minutos sin tocar la patilla: un toque pone el video en pausa y otro lo reanuda. Anota **Promedio**, **Pausa más larga** y **Tamaño recibido**.
5. Activa **Micrófono del iPhone a la vez**. La medición empieza de cero. Habla y comprueba que **Entrada** es el iPhone y que **Nivel** se mueve. Sigue 5 minutos y anota lo mismo.
6. Si el promedio quedó por debajo de 15 fps, toca **Detener**, elige **360×640** y repite.

**Pasa si** el promedio es de 15 fps o más en las dos partes y la imagen no se corta al activar el micrófono. Si aparece un error, anótalo completo: puede pedir una actualización de las gafas. Entre 7 y 15 fps, decides tú viendo la imagen.

**Anota también** la versión del software de las gafas, que está en Meta AI.
