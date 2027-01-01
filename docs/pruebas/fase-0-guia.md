# Guía de pruebas de la fase 0

Cada paso dice en qué equipo se hace. Si algo no sale como dice aquí, anota el texto exacto del error o toma una captura y sigue con la siguiente prueba.

## Las cuatro pruebas en pocas palabras

| Prueba | Para qué sirve | Qué usas |
|---|---|---|
| 1. Instalar | Poner la app en los iPhone sin pagar a Apple y ver que se renueva | PC, cable, los dos iPhone |
| 2. Video | Ver la cámara del iPhone en OBS con datos móviles | PC con OBS, un iPhone |
| 3. Control | Cambiar escenas de OBS desde un panel | Solo la PC con OBS |
| 4. Gafas | Ver si las Ray-Ban dan una imagen fluida | Un iPhone y las gafas |

La 2 y la 4 necesitan la 1 terminada en el iPhone que uses. La 3 se puede hacer en cualquier momento.

## Prueba 1: instalar y renovar la app con AltStore

### Antes de empezar

**Qué es cada cosa**

| Nombre | Dónde va | Para qué sirve |
|---|---|---|
| iTunes | PC con Windows | Hace que la PC reconozca el iPhone. No se usa para música. |
| AltServer | PC con Windows | Pasa AltStore de la PC al iPhone y renueva las apps |
| AltStore | iPhone | La tienda desde la que se instala y actualiza IRLSuit Pruebas |
| IRLSuit Pruebas | iPhone | La app que vamos a probar |

**Qué se hace una vez y qué se repite**

| Parte | iPhone 1 | iPhone 2 |
|---|---|---|
| A. Preparar la PC | Una sola vez | No se repite |
| B. Conectar el iPhone a la PC | Sí | Sí |
| C. Instalar AltStore | Sí | Sí |
| D. Permitir AltStore en el iPhone | Sí | Sí |
| E. Instalar IRLSuit Pruebas | Sí | Sí |
| F. Comprobar | Sí | Sí |

**Qué cuenta usar**

- Usa **el mismo Apple ID en los dos iPhone** y en todos los pasos de esta guía: iTunes, AltServer y AltStore.
- No hace falta que sea el que ya tiene puesto cada iPhone en sus Ajustes, y **no cierres la sesión de iCloud** de ninguno.
- Puedes usar tu cuenta normal o crear una gratis solo para esto. AltStore dice que la contraseña se envía solo a Apple.
- Haz los dos iPhone **desde la misma PC**. Con otra PC, la misma cuenta puede dar problemas.

**Qué necesitas:** la PC con Windows, un cable USB-C que pase datos (algunos solo cargan) y que la PC y los iPhone estén en el mismo Wi-Fi.

### A. Preparar la PC (una sola vez, sin conectar ningún iPhone)

1. Abre **Microsoft Store**, escribe `iTunes` en el buscador y pulsa **Obtener** o **Instalar**.
2. Abre **iTunes** y acepta las condiciones.
3. En iTunes, menú **Cuenta → Iniciar sesión**: escribe tu Apple ID.
4. En el navegador, descarga AltServer: `https://cdn.altstore.io/file/altstore/altinstaller.zip`
5. En la carpeta **Descargas**, haz clic derecho en `altinstaller` → **Extraer todo** → **Extraer**.
6. En la carpeta que se abre, haz doble clic en **Setup.exe** y sigue los pasos.
7. En la búsqueda de Windows, abajo, escribe `AltServer`, haz clic derecho en el resultado y elige **Ejecutar como administrador**.
8. Si Windows pregunta por la red, marca **Redes privadas** y pulsa **Permitir acceso**.

**Es normal que no se abra ninguna ventana.** AltServer queda como un ícono con forma de rombo junto al reloj. Si no lo ves, pulsa la flecha **^**.

### B. Conectar el iPhone a la PC

Conecta **un solo iPhone a la vez**. Empieza por el iPhone 1.

1. Conecta el iPhone a la PC con el cable y desbloquéalo.
2. Si aparece **¿Confiar en esta computadora?**, toca **Confiar** y escribe el código del iPhone.
3. En la PC, abre iTunes y haz clic en el **dibujo pequeño de un teléfono**, arriba a la izquierda.
4. En la columna izquierda, haz clic en **Resumen**.
5. Baja con la rueda del ratón hasta **Opciones**. No se ve hasta que bajas.
6. Marca **Sincronizar con este iPhone mediante Wi-Fi** y pulsa **Aplicar**, abajo a la derecha.

Así se ve, en inglés y en una versión antigua de iTunes. El dibujo del teléfono está arriba a la izquierda, al lado de las flechas:

![iTunes: Resumen y Opciones](https://raw.githubusercontent.com/altstoreio/FAQ/main/.gitbook/assets/002_sync-iphone-over-wifi-1999751-0242f5c1b2814ecaac3b49815c365c59.webp)

**Si no aparece el dibujo del teléfono:** cambia de cable o de puerto USB, desbloquea el iPhone y vuelve a tocar **Confiar**. Si tienes instalada la app **Dispositivos Apple**, iTunes puede no mostrar el iPhone: ábrela, elige tu iPhone y busca la opción de Wi-Fi en **General**.

**Si no encuentras la opción de Wi-Fi,** sigue con la parte C. Para instalar basta el cable; el Wi-Fi solo hace falta para que la app se renueve sola.

### C. Instalar AltStore en el iPhone (desde la PC)

1. Deja el iPhone conectado por cable y desbloqueado.
2. Junto al reloj de Windows, haz clic en el rombo de **AltServer**.
3. Elige **Install AltStore** y luego el nombre de tu iPhone.
4. Escribe el correo y la contraseña del Apple ID. Si llega un código de verificación a tu iPhone, escríbelo en la PC.
5. Espera el aviso de Windows de que AltStore se instaló. En el iPhone aparece el ícono de **AltStore**; si no, reinícialo.

### D. Permitir AltStore (en el iPhone)

1. Abre **Ajustes → General → VPN y gestión de dispositivos**.
2. Toca tu correo y luego **Confiar**, dos veces.

![Confiar en el desarrollador](https://raw.githubusercontent.com/altstoreio/FAQ/main/.gitbook/assets/Trusting%20Developer%20%283%29.png)

3. Abre **Ajustes → Privacidad y seguridad** y baja hasta el final.
4. Toca **Modo de desarrollador** y actívalo. El iPhone se reinicia; al encender, acepta y escribe tu código.

![Modo de desarrollador](https://raw.githubusercontent.com/altstoreio/FAQ/main/.gitbook/assets/FcejvMRXgAE8k3R.jpg)

**El Modo de desarrollador solo aparece después de instalar AltStore.** Si no lo ves, termina antes la parte C.

### E. Instalar IRLSuit Pruebas (en el iPhone)

La PC debe estar encendida, con AltServer abierto y en el mismo Wi-Fi que el iPhone. Si falla, deja el cable conectado.

1. Abre **AltStore**, toca **Settings** e inicia sesión con **el mismo Apple ID**.
2. Ahí mismo, comprueba que **Background Refresh** esté activado. Es lo que renueva la app sola.
3. Toca la pestaña **Sources**, luego **+**, y pega esta dirección:

   ```
   https://github.com/Oscardw29/IRLSuit/releases/latest/download/apps.json
   ```

4. Abre la fuente **IRLSuit** e instala **IRLSuit Pruebas**.

### F. Comprobar (en el iPhone)

1. Abre **IRLSuit Pruebas → 1. Instalación**. Anota la fecha de **Caduca** y el número del **Contador**. Toca **Sumar 1** unas cuantas veces; el número exacto da igual.
2. Abre AltStore, pestaña **My Apps**. Junto a IRLSuit Pruebas hay un botón con los días que le quedan.
3. Toca **Refresh All** y espera a que termine sin errores.
4. Vuelve a abrir IRLSuit Pruebas: el contador debe seguir igual.

**No te fijes en si cambia la fecha de Caduca dentro de IRLSuit Pruebas.** Puede quedarse en la fecha de instalación aunque la renovación haya funcionado. Los días que cuentan son los de AltStore.

**Pasa si** se cumplen las dos cosas:

- Uno o dos días después, al tocar **Refresh All**, AltStore vuelve a marcar **7 días**.
- Pasada la fecha de **Caduca** que anotaste, la app **sigue abriendo** y conserva el contador.

### Ahora, el iPhone 2

Desconecta el iPhone 1, conecta el iPhone 2 y repite **desde la parte B hasta la F**, con la misma PC y el mismo Apple ID. La parte A no se repite. El iPhone 1 conserva su app.

En los días siguientes, abre la app de vez en cuando con la PC encendida y en el mismo Wi-Fi: en AltStore, los días deberían volver a **7** solos en los dos.

### Problemas comunes

Los marcados con ✔ nos pasaron y se resolvieron así.

| Qué ves | Dónde | Qué hacer |
|---|---|---|
| ✔ **AltServer could not be found**, al tocar **Free** | iPhone | Conecta el iPhone a la PC con el cable, desbloquéalo, toca **Confiar** si pregunta y vuelve a tocar **Free**. Suele pasar después de reiniciar el iPhone. Si sigue, mira la lista de abajo. |
| ✔ **Developer Mode** / pide modo de desarrollador al abrir AltStore | iPhone | Haz la parte D completa. Después de reiniciar hay que aceptar un aviso más, **Activar**. |
| ✔ No aparece el dibujo del teléfono en iTunes | PC | Conecta el iPhone por cable, desbloquéalo y toca **Confiar**. Prueba otro cable u otro puerto USB. |
| ✔ iTunes pregunta si quieres cifrar las copias (**Encrypt Backups**) | PC | Pulsa **Don't Encrypt**. |
| **An unknown error occurred (301)** al iniciar sesión en iTunes | PC | Es un fallo conocido de la tienda de iTunes. Pulsa **OK** y sigue sin iniciar sesión ahí. |
| iTunes no abre o se traba | PC | Para instalar no hace falta que abra: si el iPhone sale en **AltServer → Install AltStore**, sigue adelante. Para arreglarlo: **Ctrl + Shift + Esc**, busca iTunes, **Finalizar tarea** y ábrelo otra vez. Si no, reinicia la PC. |
| No se abre ninguna ventana al iniciar AltServer | PC | Es normal. Busca el rombo junto al reloj o dentro de la flecha **^**. |
| No aparece **Modo de desarrollador** en Ajustes | iPhone | Instala AltStore primero (parte C). |
| La fecha de **Caduca** no cambia tras **Refresh All** | iPhone | Es normal. Mira los días que marca AltStore en **My Apps**. |
| Te pasaste al tocar **Sumar 1** | iPhone | Da igual. Solo importa que el número no cambie solo. |
| Pregunta si quieres **revocar un certificado** (revoke) | PC o iPhone | No aceptes todavía: puede afectar la app del otro iPhone. Toma una captura y consulta. |

**Si "AltServer could not be found" sigue con el cable puesto,** prueba en este orden y toca **Free** después de cada paso:

1. *PC:* cierra AltServer y ábrelo con **Ejecutar como administrador**.
2. *iPhone:* comprueba que esté en el mismo Wi-Fi que la PC, sin VPN.
3. *iPhone:* **Ajustes → Privacidad y seguridad → Red local** → activa **AltStore**. Cierra AltStore y ábrela otra vez.
4. *PC:* busca `Permitir una aplicación a través de Firewall` en Windows y marca **Privada** en **AltServer**.
5. *PC:* reinicia, abre AltServer como administrador y conecta el iPhone desbloqueado.

## Prueba 2: video del iPhone a OBS

**Antes de empezar**

- Hazla con **un solo iPhone**, el que usarías de cámara. No hace falta repetirla en el otro.
- Ese iPhone ya debe tener IRLSuit Pruebas instalada (prueba 1). No necesita cable.
- La PC debe tener OBS abierto e internet. El iPhone usará **datos móviles**: 10 minutos pueden gastar unos 200 a 450 MB.
- No hace falta iniciar directo en Twitch ni en ninguna plataforma. Basta con ver la imagen en OBS.
- **No estés en una llamada** en ese iPhone, tampoco de WhatsApp o Discord: iOS no da el micrófono a dos apps y el sonido queda en 0 %.
- Mantén la app abierta y la pantalla encendida: si sales de la app, iOS apaga la cámara.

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

**Antes de empezar**

- No usa ningún iPhone ni AltStore.
- Necesitas al menos dos escenas en OBS. Si solo tienes una, en el cuadro **Escenas** pulsa **+** y crea otra.
- La contraseña de este panel es la del **servidor WebSocket de OBS**. No es la de tu Apple ID ni la de Twitch.
- Si te equivocas, pulsa **Cambiar contraseña** en el panel. Si dice **OBS no responde**, el servidor está apagado o no pulsaste **Aplicar**.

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

**Antes de empezar**

- Hazla con **el iPhone que ya tiene las gafas enlazadas** en la app Meta AI, y con IRLSuit Pruebas instalada en él (prueba 1).
- No usa la PC ni OBS: el video se ve en la pantalla del iPhone.
- Las gafas deben estar puestas, abiertas y con el Bluetooth del iPhone activado.
- El enlace con Meta AI usa tu cuenta de Meta, no tu Apple ID.

Carga las gafas al menos al 50 %. Si tienes Streamhand registrada con las gafas, puede que haya que quitarla: dicen que solo admiten una app externa a la vez.

### A. En el iPhone, app Meta AI

Desde diciembre de 2026, Meta exige una **cuenta de desarrollador verificada** para activar el modo desarrollador. Es gratis, pero según guías de terceros pide una identificación con foto y una selfi, y ser mayor de 18 años. Hazlo solo en el sitio oficial de Meta y no mandes tus documentos a nadie más.

1. *PC, navegador:* entra a `https://wearables.developer.meta.com/` con tu cuenta personal de Meta. La pantalla que pide un correo "de la organización" es para empresas: vuelve atrás.
2. *PC:* abre **Team → Verification** y, en **Individual Verification**, pulsa **Verify my identity**. Primero mira si tu país está en la lista: hay reportes de que solo admite 22.
3. *PC o teléfono:* sigue los pasos de **Persona**, la empresa que verifica para Meta. Pide una identificación oficial original y vigente, y posiblemente una selfi. Meta dice que la mayoría se resuelve en minutos.
4. *PC:* cuando diga que estás verificado, abre **Team → Members** y pulsa **Connect** en tu fila, bajo **Meta account**. Escribe el correo de la cuenta que usas en Meta AI, pulsa **Get link**, abre ese enlace con esa cuenta y acepta. Debe decir **Connected**.
5. *iPhone, app Meta AI:* **Ajustes → Información de la app**, toca cinco veces el número de versión y activa **Modo desarrollador**.

La verificación individual solo permite **una cuenta de Meta** de prueba.

Si prefieres no verificarte, salta esta prueba: el plan B es Streamhand.

### B. En el iPhone, IRLSuit Pruebas → 4. Gafas

1. Ponte las gafas.
2. Toca **Conectar con Meta AI**, autoriza y vuelve a la app.
3. Deja **504×896** y **24 fps**, y toca **Iniciar**. La primera vez Meta AI pide permiso de cámara.
4. Camina 5 minutos sin tocar la patilla: un toque pone el video en pausa y otro lo reanuda. Anota **Promedio**, **Pausa más larga** y **Tamaño recibido**.
5. Activa **Micrófono del iPhone a la vez**. La medición empieza de cero. Habla y comprueba que **Entrada** es el iPhone y que **Nivel** se mueve. Sigue 5 minutos y anota lo mismo.
6. Si el promedio quedó por debajo de 15 fps, toca **Detener**, elige **360×640** y repite.

**Pasa si** el promedio es de 15 fps o más en las dos partes y la imagen no se corta al activar el micrófono. Si aparece un error, anótalo completo: puede pedir una actualización de las gafas. Entre 7 y 15 fps, decides tú viendo la imagen.

**Anota también** la versión del software de las gafas, que está en Meta AI.
