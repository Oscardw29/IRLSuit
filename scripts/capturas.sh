#!/bin/bash
# Abre cada pantalla en el simulador y la fotografía en capturas/.
set -euo pipefail
app=com.irlsuit.app
mkdir -p capturas
shot() { # nombre pantalla horizontal
  xcrun simctl terminate "$SIMULATOR" $app 2>/dev/null || true
  xcrun simctl launch "$SIMULATOR" $app -pantalla "$2" -horizontal "$3" -AppleLanguages '(es)' -AppleLocale es_CO >/dev/null
  sleep "${4:-5}"
  xcrun simctl io "$SIMULATOR" screenshot "capturas/$1.png" >/dev/null
  [ "$3" = YES ] && sips -r 270 "capturas/$1.png" >/dev/null || true
}
xcrun simctl status_bar "$SIMULATOR" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 || true
xcrun simctl privacy "$SIMULATOR" grant camera $app; xcrun simctl privacy "$SIMULATOR" grant microphone $app
shot 1-vacio vacio NO 15
shot 2-nueva nueva NO
shot 3-inicio inicio NO
shot 5-aire aire NO
shot 7-selector selector NO
shot 34-zoom zoom NO 4
shot 35-apagada apagada NO
shot 36-aire-horizontal aire YES
shot 37-cierre cierre NO
shot 8-selector-horizontal selector YES
shot 10-ajustes-camara ajustes-camara NO
shot 11-enlace enlace NO
shot 21-chat chat NO 8
shot 22-chat-horizontal chat YES
shot 23-chat-vacio chat-vacio NO
shot 24-abanico abanico NO
shot 25-abanico-horizontal abanico YES
shot 26-dividida dividida NO
shot 27-dividida-horizontal dividida YES
shot 28-transparente transparente NO
shot 29-transparente-horizontal transparente YES
shot 30-dividida-transparente dividida-transparente NO
shot 31-sonido sonido NO 9
shot 32-ajustes-paneles ajustes-paneles NO
xcrun simctl ui "$SIMULATOR" content_size accessibility-large
shot 13-aire-texto-grande aire NO
shot 33-dividida-texto-grande dividida NO
ls -la capturas
