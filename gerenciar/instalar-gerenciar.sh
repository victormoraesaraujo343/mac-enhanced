#!/usr/bin/env bash
# Comando macos-enhanced (status, reiniciar, consertar) e o grupo macos-enhanced.target (sem sudo).
# Roda por último no instalar-tudo.sh: confere e acerta o que os instaladores deixaram.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
chmod +x "$HERE/macos-enhanced"
mkdir -p ~/.local/bin
ln -sf "$HERE/macos-enhanced" ~/.local/bin/macos-enhanced
"$HERE/macos-enhanced" consertar || true
