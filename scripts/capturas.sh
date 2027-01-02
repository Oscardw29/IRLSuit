#!/bin/bash
# Abre cada pantalla en el simulador y la fotografía en capturas/.
set -euo pipefail
app=com.irlsuit.app
mkdir -p capturas
shot() { # nombre pantalla horizontal
  xcrun simctl terminate "$SIMULATOR" $app 2>/dev/null || true
  xcrun simctl launch "$SIMULATOR" $app -pantalla "$2" -horizontal "$3" -AppleLanguages '(es)' -AppleLocale es_CO >/dev/null
  sleep "${4:-6}"
  xcrun simctl io "$SIMULATOR" screenshot "capturas/$1.png" >/dev/null
  [ "$3" = YES ] && sips -r 270 "capturas/$1.png" >/dev/null || true
}
xcrun simctl status_bar "$SIMULATOR" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 || true
xcrun simctl privacy "$SIMULATOR" grant camera $app; xcrun simctl privacy "$SIMULATOR" grant microphone $app
shot 1-vacio vacio NO 15
shot 2-nueva nueva NO
shot 3-inicio inicio NO
shot 4-visor visor NO
shot 5-aire aire NO
shot 6-aire-horizontal aire YES
shot 7-selector selector NO
shot 8-selector-horizontal selector YES
shot 9-ajustes ajustes NO
shot 10-ajustes-camara ajustes-camara NO
shot 11-enlace enlace NO
shot 14-todas todas NO
shot 15-ajustes-audio ajustes-audio NO
shot 16-ajustes-obs ajustes-obs NO
shot 17-cambio cambio NO
for n in 18 19 20; do xcrun simctl io "$SIMULATOR" screenshot "capturas/$n-cambio.png" >/dev/null; done
xcrun simctl ui "$SIMULATOR" content_size accessibility-large
shot 12-inicio-texto-grande inicio NO
shot 13-aire-texto-grande aire NO
ls -la capturas
