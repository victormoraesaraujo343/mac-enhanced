#!/usr/bin/env bash
# Ícone da Lixeira do Dock conforme o conteúdo, como no Mac: vazia (user-trash) ou cheia (user-trash-full).
# Chamado pelo lixeira.path (systemd) sempre que a pasta da lixeira muda.
set -u
D="$HOME/.local/share/applications/lixeira.desktop"
T="$HOME/.local/share/Trash/files"
if [ -n "$(ls -A "$T" 2>/dev/null)" ]; then novo=user-trash-full; else novo=user-trash; fi
atual=$(sed -n 's/^Icon=//p' "$D")
[ "$atual" = "$novo" ] && exit 0
sed -i "s/^Icon=.*/Icon=$novo/" "$D"
kbuildsycoca6 >/dev/null 2>&1   # avisa o Plasma que o .desktop mudou (o Dock troca o ícone)
