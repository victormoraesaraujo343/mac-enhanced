#!/usr/bin/env bash
# Instala a Ilha como serviço do usuário (sobe junto com a sessão do KDE).
# Uso (sem sudo): bash ~/Documents/Projetos/redrix-visual-mac/11-ilha/instalar-ilha.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
# o serviço aponta para onde este repositório estiver (notebook ou PC)
REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/ilha.service" > ~/.config/systemd/user/ilha.service
sed "s|@REPO@|$REPO|g" "$HERE/eq.service" > ~/.config/systemd/user/redrix-eq.service   # a ilha liga só com música
systemctl --user daemon-reload
systemctl --user enable --now ilha.service
systemctl --user --no-pager status ilha.service | head -5
