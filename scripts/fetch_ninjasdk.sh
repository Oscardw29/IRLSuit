#!/bin/bash
# Descarga el SDK Swift de VDO.Ninja (MPL-2.0) en Vendor/ninjasdk.
# El paquete vive en la subcarpeta swift/ y no publica versiones, así que se
# clona y se fija a un commit.
set -euo pipefail
REVISION=30792750f6cc7481573c781515d15778dc14ccea
target="$(dirname "$0")/../Vendor/ninjasdk"
rm -rf "$target"
git clone --quiet https://github.com/steveseguin/ninjasdk "$target"
git -C "$target" checkout --quiet "$REVISION"
echo "ninjasdk en $(git -C "$target" rev-parse HEAD)"
