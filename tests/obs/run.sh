#!/bin/bash
# Instala y abre un OBS real en una pantalla virtual, con OBS WebSocket activo.
set -euo pipefail
# El paquete oficial de GitHub, porque el PPA va atrasado y su Chromium es más viejo que el de Windows.
gh release download --repo obsproject/obs-studio --pattern '*Ubuntu-24.04*.deb' --dir /tmp/obs
ls /tmp/obs
sudo apt-get update -qq
sudo apt-get install -y -qq $(ls /tmp/obs/*.deb | grep -v dbgsym) xvfb dbus-x11 openbox moreutils >/dev/null
dpkg-query -W obs-studio

config=$HOME/.config/obs-studio
mkdir -p "$config/plugin_config/obs-websocket"
printf '[General]\nFirstRun=true\nBrowserHWAccel=false\n' | tee "$config/global.ini" > "$config/user.ini"
cat > "$config/plugin_config/obs-websocket/config.json" <<JSON
{"alerts_enabled": false, "auth_required": true, "first_load": false,
 "server_enabled": true, "server_port": 4455, "server_password": "prueba123"}
JSON

export LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=xcb
mkdir -p "$config/basic/scenes"
cat > /tmp/start-obs.sh <<'SH'
openbox &
sleep 1
obs --multi --disable-shutdown-check --disable-updater --disable-missing-files-check
echo "OBS terminó con código $?"
SH
nohup xvfb-run -a -s "-screen 0 1280x720x24" dbus-run-session bash /tmp/start-obs.sh 2>&1 | ts '%H:%M:%.S' > obs.log &
python3 -m http.server 8099 --directory web > /dev/null 2>&1 &
