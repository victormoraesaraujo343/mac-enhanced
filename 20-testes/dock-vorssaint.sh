#!/usr/bin/env bash
# Roteiro das funções do Vorssaint no Dock: clique no app da frente e prévia das janelas.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
js() { echo "$1" > /tmp/js-dv.js; local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/js-dv.js dv$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 0.25; journalctl --user -n 20 -o cat | grep "^R \|js: R " | tail -1 | sed 's/^js: //; s/^R //'; }
minim() { js 'print("R " + workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin" && w.minimized).length)'; }
cap() { js 'print("R " + (workspace.activeWindow ? workspace.activeWindow.caption : "-"))'; }
FINDER="464 996"
liberar_dock   # o Dock à vista (ele desvia das janelas)
pkill -x dolphin; sleep 0.5; setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 3
confere "Dolphin na frente" '[[ $(janela_ativa) == org.kde.dolphin ]]'
F=$(icone_x org.kde.dolphin.desktop)
ir 700 600; andar $F 996; clicar; sleep 1.2
confere "clicar no app da frente (uma janela) minimiza" '[[ $(minim) == 1 ]]'
andar $((F + 6)) 996; clicar; sleep 1.2
confere "clicar de novo traz de volta" '[[ $(minim) == 0 && $(janela_ativa) == org.kde.dolphin ]]'
setsid -f dolphin --new-window ~/Pictures >/dev/null 2>&1; sleep 3
c0=$(cap); andar $F 996; clicar; sleep 1.2; c1=$(cap)
confere "com duas janelas, alterna entre elas ($c0 → $c1)" '[[ -n $c1 && $c1 != - && $c0 != "$c1" && $(minim) == 0 ]]'
andar 700 700; sleep 0.6; andar $F 996; sleep 1.6; recorte previa 200 500 1156 537 >/dev/null
confere "parar no ícone mostra a prévia das janelas" '[[ $(qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado) != "" && -s /tmp/testes/previa.png ]]'
pkill -x dolphin; ir 778 600
restaurar_areas; devolver_janelas
echo; echo "resultado: $ok passaram, $falhou falharam"
