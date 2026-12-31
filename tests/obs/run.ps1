# Descarga el OBS oficial en modo portátil y lo abre con OBS WebSocket activo.
$ErrorActionPreference = 'Stop'
$obs = "$env:RUNNER_TEMP\obs"
gh release view --repo obsproject/obs-studio --json tagName,assets --jq '.tagName, .assets[].name'
gh release download --repo obsproject/obs-studio --pattern 'OBS-Studio-*-Windows-x64.zip' --dir "$env:RUNNER_TEMP\zip"
Expand-Archive (Get-Item "$env:RUNNER_TEMP\zip\*.zip").FullName $obs
New-Item "$obs\portable_mode.txt" -ItemType File | Out-Null

$config = "$obs\config\obs-studio"
New-Item "$config\plugin_config\obs-websocket" -ItemType Directory -Force | Out-Null
Set-Content "$config\global.ini", "$config\user.ini" "[General]`nFirstRun=true`nBrowserHWAccel=false"
Set-Content "$config\plugin_config\obs-websocket\config.json" @'
{"alerts_enabled": false, "auth_required": true, "first_load": false,
 "server_enabled": true, "server_port": 4455, "server_password": "prueba123"}
'@

Start-Process "$obs\bin\64bit\obs64.exe" -WorkingDirectory "$obs\bin\64bit" `
  -ArgumentList '--portable', '--multi', '--disable-shutdown-check', '--disable-updater', '--disable-missing-files-check'
Start-Process python -ArgumentList '-m', 'http.server', '8099', '--directory', 'web' -WindowStyle Hidden
