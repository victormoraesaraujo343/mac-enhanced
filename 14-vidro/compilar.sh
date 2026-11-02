#!/usr/bin/env bash
# Compila o módulo QML org.redrix.vidro e instala em ~/.local/lib/qt6/qml (sem sudo).
# Os apps (ilha, Apps, Central de Controle) rodam com QML_IMPORT_PATH apontando para lá.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
B=$(mktemp -d)
G=(); command -v ninja >/dev/null && G=(-G Ninja)   # sem ninja: make
cmake -S "$HERE" -B "$B" "${G[@]}" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$B" -j"$(nproc)" >/dev/null
D=~/.local/lib/qt6/qml/org/redrix/vidro
rm -rf "$D"; mkdir -p "$D"
cp -r "$B"/qml/org/redrix/vidro/. "$D"/
rm -rf "$B"
echo "módulo instalado em $D"
ls "$D"
