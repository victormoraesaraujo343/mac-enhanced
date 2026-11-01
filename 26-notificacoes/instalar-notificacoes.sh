#!/usr/bin/env bash
# Central de Notificações (sem sudo): histórico + painel + clique na data abre o painel.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.local/bin ~/.config/systemd/user
ln -sf "$HERE/central-notificacoes" ~/.local/bin/central-notificacoes
sed "s|@REPO@|$REPO|g" "$HERE/registro.service" > ~/.config/systemd/user/notificacoes-registro.service
systemctl --user daemon-reload
systemctl --user enable --now notificacoes-registro.service
echo "Central de Notificações instalada"
