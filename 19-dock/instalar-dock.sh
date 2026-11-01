#!/usr/bin/env bash
# Troca o Dock do KDE (painel de baixo) pelo Dock próprio (sem sudo). Guarda a configuração antes.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
# backup só na primeira vez: rodar de novo não pode apagar a configuração original do KDE
if [[ ! -f ~/.config/antes-dock/plasmashellrc ]]; then
  mkdir -p ~/.config/antes-dock
  cp ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.config/plasmashellrc ~/.config/antes-dock/
fi
# o serviço aponta para onde este repositório estiver (notebook ou PC)
REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/dock.service" > ~/.config/systemd/user/dock.service
systemctl --user daemon-reload
sed "s|@REPO@|$REPO|g" "$HERE/selos.service" > ~/.config/systemd/user/selos.service
systemctl --user daemon-reload
systemctl --user enable --now dock.service selos.service
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript 'panels().forEach(function (p) { if (p.location === "bottom") p.remove(); });'
echo "Dock instalado (configuração anterior em ~/.config/antes-dock)"
