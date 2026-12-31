# Guía de pruebas de la fase 0

Cada paso dice en qué equipo se hace. Si algo no sale como dice aquí, anota el texto exacto del error o toma una captura y sigue con la siguiente prueba.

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

1. Abre **IRLSuit Pruebas → 1. Instalación**. Anota la fecha de **Caduca**.
2. Toca **Sumar 1** hasta que el contador marque **5**.
3. En AltStore, pestaña **My Apps**, toca **Refresh All**.
4. Vuelve a abrir IRLSuit Pruebas.

**Pasa si** la fecha de caducidad avanzó y el contador sigue en 5, en los dos iPhone.

En los días siguientes, sin tocar nada, abre la app de vez en cuando con la PC encendida y en el mismo Wi-Fi: la fecha de **Caduca** debería avanzar sola.
