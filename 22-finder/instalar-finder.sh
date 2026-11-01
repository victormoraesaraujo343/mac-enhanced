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
echo "pronto: abra o Dolphin"
