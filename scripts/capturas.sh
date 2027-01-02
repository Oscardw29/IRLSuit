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
xcrun simctl ui "$SIMULATOR" appearance light
shot 1-vacio vacio NO 15
shot 2-inicio inicio NO
xcrun simctl ui "$SIMULATOR" appearance dark
shot 3-inicio-oscuro inicio NO
shot 4-enlace enlace NO
shot 5-visor visor NO
shot 6-visor-horizontal visor YES
shot 7-ajustes ajustes NO
shot 8-ajustes-horizontal ajustes YES
xcrun simctl ui "$SIMULATOR" content_size accessibility-large
shot 9-ajustes-texto-grande ajustes NO
shot 10-inicio-texto-grande inicio NO
ls -la capturas
