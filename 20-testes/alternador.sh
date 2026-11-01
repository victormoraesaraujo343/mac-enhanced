#!/usr/bin/env bash
# Roteiro do ⌘Tab: um ícone por app, troca de app, ⌘` entre janelas do mesmo app.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
cap() { echo 'print("R " + workspace.activeWindow.caption)' > /tmp/cap.js; local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/cap.js c$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 0.2; journalctl --user -n 10 -o cat | grep "^R \|js: R " | tail -1 | sed 's/^js: //; s/^R //'; }
pkill -x kcalc; pkill -x dolphin; sleep 0.5
setsid -f kcalc >/dev/null 2>&1; sleep 2
setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 2
setsid -f dolphin --new-window ~/Pictures >/dev/null 2>&1; sleep 2.5
confere "Dolphin na frente" '[[ $(janela_ativa) == org.kde.dolphin ]]'
tecla 125:1 15:1 15:0 && { sleep 0.8; recorte alternador 300 380 956 280 >/dev/null; ydotool key 125:0; sleep 0.8; }
confere "⌘Tab vai para o app anterior (Calculadora)" '[[ $(janela_ativa) == org.kde.kcalc ]]'
# volta (a Calculadora não é terminal; a tecla passa)
tecla 125:1 15:1 15:0 125:0; sleep 0.8
confere "⌘Tab de novo volta ao Dolphin" '[[ $(janela_ativa) == org.kde.dolphin ]]'
# no teclado interno o keyd transforma Pesquisa+` em Meta+F19 (o ydotool passa por fora do keyd)
c0=$(cap); tecla 125:1 189:1 189:0 125:0; sleep 0.8; c1=$(cap)
confere "⌘\` troca de janela dentro do app ($c0 → $c1)" '[[ $c0 != "$c1" && $(janela_ativa) == org.kde.dolphin ]]'
pkill -x kcalc; pkill -x dolphin
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
