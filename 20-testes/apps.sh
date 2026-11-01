#!/usr/bin/env bash
# Roteiro do Apps (launcher): buscar pelo nome e abrir com Enter, vários apps seguidos.
# Só digita com o Apps na frente (a tecla nunca vai para outra janela).
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
for app in kcalc kwrite gwenview filelight; do
  pkill -x $app; sleep 0.4
  (~/.local/bin/apps-mac >/dev/null 2>&1 &); sleep 1
  if [[ $(janela_ativa) != *qml* ]]; then echo "  (pulado $app: o Apps não ficou na frente)"; ~/.local/bin/apps-mac; continue; fi
  ydotool type "$app"; sleep 0.6
  [[ $(janela_ativa) == *qml* ]] && tecla 28:1 28:0; sleep 4
  confere "Apps abre $app" 'pgrep -x $app >/dev/null'
  confere "Apps fecha depois de abrir $app" '[[ $(qdbus6 org.redrix.Apps /Hud org.redrix.Hud.estado 2>/dev/null || echo fechada) == fechada ]]'
  pkill -x $app
done
encerrar
echo; echo "resultado: $ok passaram, $falhou falharam"
