#!/usr/bin/env bash
# Instala a janela Apps (sem sudo): comando apps-mac e o atalho no menu.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.local/bin ~/.local/share/applications
ln -sf "$HERE/apps-mac" ~/.local/bin/apps-mac
sed "s|^Exec=.*|Exec=$HOME/.local/bin/apps-mac|" "$HERE/apps-mac.desktop" > ~/.local/share/applications/apps-mac.desktop
install -Dm644 "$HERE/apps-mac.svg" ~/.local/share/icons/hicolor/scalable/apps/apps-mac.svg
update-desktop-database ~/.local/share/applications 2>/dev/null || true
# residente: abre na hora (o processo fica carregado e só mostra/esconde a janela)
REPO=$(cd "$HERE/.." && pwd); mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/apps.service" > ~/.config/systemd/user/apps.service
systemctl --user daemon-reload; systemctl --user enable apps.service; systemctl --user restart apps.service
echo "Apps instalado: ~/.local/bin/apps-mac (residente: apps.service)"
