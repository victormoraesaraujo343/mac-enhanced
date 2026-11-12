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

# setas (#31): na tela inicial a primeira seta seleciona o primeiro ícone; direita/esquerda andam um,
# baixo/cima mudam de linha mantendo a coluna; ao buscar, o primeiro resultado já vem selecionado
sel() { qdbus6 org.redrix.Apps /Hud org.redrix.Hud.estado 2>/dev/null | cut -d'|' -f2; }
(~/.local/bin/apps-mac >/dev/null 2>&1 &); sleep 1
if [[ $(janela_ativa) == *qml* ]]; then
  confere "Apps abre sem nada selecionado" '[[ $(sel) == -1 ]]' "$(sel)"
  tecla 106:1 106:0; sleep 0.2; confere "primeira seta seleciona o primeiro" '[[ $(sel) == 0 ]]' "$(sel)"
  tecla 106:1 106:0; sleep 0.2; confere "direita anda um" '[[ $(sel) == 1 ]]' "$(sel)"
  tecla 108:1 108:0; sleep 0.2; confere "baixo desce uma linha" '(( $(sel) > 1 ))' "$(sel)"   # 8 com 7 mais usados ou sem eles
  tecla 103:1 103:0; sleep 0.2; confere "cima volta" '[[ $(sel) == 1 ]]' "$(sel)"
  tecla 105:1 105:0; tecla 105:1 105:0; sleep 0.2; confere "esquerda para na borda" '[[ $(sel) == 0 ]]' "$(sel)"
  pkill -x kcalc; ydotool type "kcalc"; sleep 0.6
  confere "ao buscar, o primeiro resultado vem selecionado" '[[ $(sel) == 0 ]]' "$(sel)"
  tecla 106:1 106:0; sleep 0.2; confere "com um resultado só, a seta não sai dele" '[[ $(sel) == 0 ]]' "$(sel)"
  tecla 28:1 28:0; sleep 4; confere "Enter abre o selecionado" 'pgrep -x kcalc >/dev/null'
  pkill -x kcalc
else echo "  (pulado: o Apps não ficou na frente)"; ~/.local/bin/apps-mac; fi
encerrar
echo; echo "resultado: $ok passaram, $falhou falharam"
