#!/usr/bin/env bash
# Junta HUD, menu verde, Apps e Spotlight num processo (redrix-sessao.service) e desliga os quatro
# serviços separados. Rode depois dos instaladores de cada peça (instalar-tudo.sh faz isso).
# Desfazer: bash instalar-sessao.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
SEPARADOS="hud.service menu-verde.service apps.service spotlight.service"
if [[ ${1:-} == desfazer ]]; then
  systemctl --user disable --now redrix-sessao.service || true
  systemctl --user enable --now $SEPARADOS
  echo "peças em processos separados de novo"; exit 0
fi
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/sessao.service" > ~/.config/systemd/user/redrix-sessao.service
systemctl --user daemon-reload
systemctl --user disable --now $SEPARADOS 2>/dev/null || true
systemctl --user enable redrix-sessao.service; systemctl --user restart redrix-sessao.service
echo "sessão: HUD, menu verde, Apps e Spotlight em um processo"
