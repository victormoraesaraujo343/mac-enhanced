#!/usr/bin/env bash
# Instala o pack de ícones Phosphor (MIT, https://phosphoricons.com) em ~/.local/share/icones/phosphor
# com os pesos fill, regular e bold. É o pack aberto mais próximo do SF Symbols do macOS.
set -euo pipefail
VERSAO=v2.0.8
D=~/.local/share/icones/phosphor
T=$(mktemp -d)
curl -fsSL -o "$T/core.tar.gz" "https://codeload.github.com/phosphor-icons/core/tar.gz/refs/tags/$VERSAO"
tar -xzf "$T/core.tar.gz" -C "$T"
rm -rf "$D"; mkdir -p "$D"
for peso in fill regular bold; do cp -r "$T"/core-*/assets/$peso "$D/"; done
cp "$T"/core-*/LICENSE "$D/LICENSE"
rm -rf "$T"
echo "Phosphor $VERSAO instalado em $D ($(ls "$D/fill" | wc -l) ícones por peso)"
