#!/usr/bin/env bash
# Indicador de volume/brilho do Mac no lugar do popup do Plasma (sem sudo).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.config/systemd/user
for u in hud hud-ouvinte; do sed "s|@REPO@|$REPO|g" "$HERE/$u.service" > ~/.config/systemd/user/$u.service; done
systemctl --user daemon-reload
# com a sessão (32-sessao) o HUD roda dentro dela: só o ouvinte fica separado
if [[ -f ~/.config/systemd/user/redrix-sessao.service ]]; then systemctl --user enable --now hud-ouvinte.service
else systemctl --user enable --now hud.service hud-ouvinte.service; fi
# o popup do Plasma sai (o indicador recebe as mesmas mensagens); desfazer: Enabled=true
kwriteconfig6 --file plasmarc --group OSD --key Enabled false
echo "indicador ativo"
