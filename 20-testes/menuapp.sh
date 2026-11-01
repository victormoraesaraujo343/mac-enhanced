#!/usr/bin/env bash
# Roteiro do menu do app na barra (org.redrix.menuapp): ler, abrir, trocar no hover, clicar num item.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
espera() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.2; done; return 1; }
estado() { qdbus6 org.redrix.MenuApp /Hud org.redrix.Hud.estado; }
dolphins() { echo 'print("R " + workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow).length)' > /tmp/n.js; local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/n.js n$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 0.2; journalctl --user -n 10 -o cat | grep "^R \|js: R " | tail -1 | grep -oE "[0-9]+$"; }
pkill -x dolphin; sleep 0.5; setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 3
confere "lê os menus do app da frente" 'espera "[[ \$(estado) == *\"|Dolphin|\"* && \$(estado | cut -d\"|\" -f3) -ge 5 ]]"'
recorte menu-barra 0 0 900 34 >/dev/null
ir 146 12; clicar; sleep 0.8
confere "clicar em Arquivo abre o menu" '[[ $(estado) == *"aberto=0|"* ]]'
recorte menu-nome 0 0 300 34 >/dev/null
confere "o menu continua sendo o do app (Dolphin)" '[[ $(estado) == *"|Dolphin|"* ]]'
recorte menu-arquivo 0 0 700 520 >/dev/null
passar 62 0; sleep 0.6
confere "passar sobre Editar troca de menu (como no Mac)" '[[ $(estado) == *"aberto=1|"* ]]'
passar -62 0; sleep 0.6
for k in $(seq 12); do passar 3 6; sleep 0.03; done; sleep 0.4    # desce até "Nova janela"
recorte menu-item 0 0 700 520 >/dev/null
clicar; sleep 2.5
confere "clicar em Nova janela abre outra janela do Dolphin" '[[ $(dolphins) == 2 ]]'
confere "e o menu fecha" '[[ $(estado) == *"aberto=-1|"* ]]'
ir 146 12; clicar; sleep 0.8; ir 600 600; clicar; sleep 0.8
confere "clique fora fecha" '[[ $(estado) == *"aberto=-1|"* ]]'
pkill -x dolphin
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
