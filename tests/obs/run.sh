#!/bin/bash
# Instala y abre un OBS real en una pantalla virtual, con OBS WebSocket activo.
set -euo pipefail
sudo add-apt-repository -y ppa:obsproject/obs-studio >/dev/null
sudo apt-get update -qq
sudo apt-get install -y -qq obs-studio xvfb >/dev/null
dpkg-query -W obs-studio

config=$HOME/.config/obs-studio
mkdir -p "$config/plugin_config/obs-websocket"
printf '[General]\nFirstRun=true\n' | tee "$config/global.ini" > "$config/user.ini"
cat > "$config/plugin_config/obs-websocket/config.json" <<JSON
{"alerts_enabled": false, "auth_required": true, "first_load": false,
 "server_enabled": true, "server_port": 4455, "server_password": "prueba123"}
JSON

export LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=xcb
nohup xvfb-run -a -s "-screen 0 1280x720x24" \
  obs --multi --disable-shutdown-check --disable-updater --disable-missing-files-check > obs.log 2>&1 &
python3 -m http.server 8099 --directory web > /dev/null 2>&1 &
