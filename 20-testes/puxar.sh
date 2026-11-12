#!/usr/bin/env bash
# Deslizar o dedo para abrir painéis, como no iPad (#38, #39, #40): Central de Controle do canto de
# cima à direita, Notificações do resto do topo, Spotlight descendo no meio da Mesa (nunca em cima de
# uma janela). O painel segue o dedo; soltar cedo e devagar volta; peteleco abre. Dedo de verdade
# (dedo.py); devolve as janelas como estavam.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
L=$TELA_L; A=$TELA_A
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); return 1; fi; }
estado() { qdbus6 "org.redrix.$1" /Hud org.redrix.Hud.estado 2>/dev/null; }
fechado() { [[ $(estado "$1") == fechad* ]]; }
aberto() { [[ $(estado "$1") == abert* ]]; }
fechar() { qdbus6 "org.redrix.$1" /Hud org.redrix.Hud.mostrar fechar 0 "" >/dev/null 2>&1; sleep 0.6; }
fora() { ir $((L / 2)) $((A / 2)); sleep 0.3; }
liberar_dock; fora
CX=$((L * 86 / 100)); NX=$((L * 40 / 100))   # topo: à direita (Central) e no meio (Notificações)

echo "== Central de Controle: do canto de cima à direita"
dedo arrastar $CX 4 $CX 420 320; sleep 1.2
confere "deslizar abre a Central" 'aberto Central'
dedo toque $((L / 3)) $((A / 2)); sleep 1
confere "tocar fora fecha" 'fechado Central'
dedo arrastar $CX 4 $CX 70 600; sleep 1.2
confere "deslize curto e devagar volta" 'fechado Central'
dedo arrastar $CX 4 $CX 90 60; sleep 1.2
confere "peteleco abre" 'aberto Central'
fechar Central
( sleep 0.16; print puxar-central-meio >/dev/null ) & dedo arrastar $CX 4 $CX 300 500; wait; sleep 1
fechar Central

echo "== Central de Notificações: do topo"
dedo arrastar $NX 4 $NX 460 320; sleep 1.2
confere "deslizar abre as Notificações" 'aberto Notificacoes'
confere "a Central de Controle não abre junto" 'fechado Central'
dedo toque $((L / 4)) $((A * 2 / 3)); sleep 1
confere "tocar fora fecha" 'fechado Notificacoes'
dedo arrastar $NX 4 $NX 60 600; sleep 1.2
confere "deslize curto e devagar volta" 'fechado Notificacoes'
( sleep 0.16; print puxar-notif-meio >/dev/null ) & dedo arrastar $NX 4 $NX 400 500; wait; sleep 1
fechar Notificacoes

echo "== Spotlight: descendo no meio da Mesa"
SX=$((L / 2 - 200)); SY=$((A / 3))
dedo arrastar $SX $SY $SX $((SY + 220)) 300; sleep 1.2
confere "deslizar na Mesa abre o Spotlight" 'aberto Spotlight'
esc; sleep 0.8
confere "Esc fecha" 'fechado Spotlight'
dedo arrastar $SX $SY $SX $((SY + 40)) 600; sleep 1.2
confere "deslize curto e devagar volta" 'fechado Spotlight'
dedo arrastar $SX $SY $((SX + 200)) $((SY + 60)) 300; sleep 1.2
confere "deslize de lado não abre" 'fechado Spotlight'
dedo arrastar $SX $((SY + 220)) $SX $SY 300; sleep 1.2
confere "deslize para cima não abre" 'fechado Spotlight'
( sleep 0.16; print puxar-spot-meio >/dev/null ) & dedo arrastar $SX $SY $SX $((SY + 160)) 500; wait; sleep 1
esc; sleep 0.6
antes=$(kwin_js 'print("R " + workspace.windowList().map(w => w.internalId.toString()).join(","))')
setsid -f konsole >/dev/null 2>&1; sleep 2
JID=$(kwin_js "const a = '$antes'.split(','); const w = workspace.windowList().find(w => w.resourceClass == 'org.kde.konsole' && w.normalWindow && a.indexOf(w.internalId.toString()) < 0); if (w) { workspace.activeWindow = w; w.setMaximize(true, true); } print('R ' + (w ? w.internalId.toString() : ''))")
sleep 1
dedo arrastar $SX $SY $SX $((SY + 220)) 300; sleep 1.2
confere "em cima de uma janela não abre (é rolagem do app)" 'fechado Spotlight'
[[ -n $JID ]] && kwin_js "const w = workspace.windowList().find(w => w.internalId.toString() == '$JID'); if (w) w.closeWindow(); print('R ok')" >/dev/null
sleep 0.8

echo "== pelo mouse continua igual (atalhos da barra)"
central-controle; sleep 1.2; confere "central-controle abre a Central" 'aberto Central'
central-controle; sleep 1.2; confere "de novo fecha" 'fechado Central'
central-notificacoes; sleep 1.2; confere "central-notificacoes abre as Notificações" 'aberto Notificacoes'
central-controle; sleep 1.2; confere "abrir a Central fecha as Notificações" 'aberto Central && fechado Notificacoes'
fechar Central

fora; devolver_janelas
echo; echo "resultado: $ok passaram, $falhou falharam"
