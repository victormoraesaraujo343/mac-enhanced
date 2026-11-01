#!/usr/bin/env bash
# Instala a Central de Controle (sem sudo): comando, ícone e atalho.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.local/bin ~/.local/share/applications
ln -sf "$HERE/central-controle" ~/.local/bin/central-controle
install -Dm644 "$HERE/central-controle.svg" ~/.local/share/icons/hicolor/scalable/apps/central-controle.svg
sed "s|^Exec=.*|Exec=$HOME/.local/bin/central-controle|" "$HERE/central-controle.desktop" > ~/.local/share/applications/central-controle.desktop
# o serviço aponta para onde este repositório estiver (notebook ou PC)
REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/foco.service" > ~/.config/systemd/user/foco.service
systemctl --user daemon-reload
gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor 2>/dev/null || true
echo "Central de Controle instalada"
