#!/usr/bin/env bash
# Dolphin com jeito de Finder (macOS 27), só configuração do próprio Dolphin (sem sudo):
# - barra lateral: atalhos corrigidos para as pastas reais e na ordem dos Favoritos do Finder;
# - barra de ferramentas: ‹ ›, caminho, modos de exibição, ordenar, busca e "⋯" (dolphinui.rc,
#   cópia do arquivo do Dolphin 26.08.2 com só a barra principal mudada).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
pkill -x dolphin 2>/dev/null && sleep 1 || true
python3 "$HERE/lugares.py"
install -Dm644 "$HERE/dolphinui.rc" ~/.local/share/kxmlgui5/dolphin/dolphinui.rc
# Visualização Rápida: comando, ação de contexto (o KIO exige que seja executável) e Espaço
mkdir -p ~/.local/bin ~/.local/share/kio/servicemenus
ln -sf "$HERE/olhar" ~/.local/bin/olhar
sed "s|@OLHAR@|$HOME/.local/bin/olhar|" "$HERE/redrix-olhar.desktop" > ~/.local/share/kio/servicemenus/redrix-olhar.desktop
chmod +x ~/.local/share/kio/servicemenus/redrix-olhar.desktop
bash "$HERE/menus-contexto.sh"
echo "pronto: abra o Dolphin"
