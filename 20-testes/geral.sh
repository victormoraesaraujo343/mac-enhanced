#!/usr/bin/env bash
# Visual inteiro em qualquer tela, com mouse, dedo e teclado de verdade: posições calculadas a
# partir do tamanho da tela e do que cada peça informa pelo DBus. Prints em /tmp/testes/geral-*.png.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1 ${3:+($(eval echo "$3"))}"; falhou=$((falhou+1)); fi; }
foto() { print "geral-$1" >/dev/null; }
L=$TELA_L; A=$TELA_A; DX=$((L - 1556))   # a Central é ancorada à direita: mesmas medidas do notebook, deslocadas
aberto() { pgrep -f "$1" >/dev/null; }
estado() { qdbus6 "org.redrix.$1" /Hud org.redrix.Hud.estado 2>/dev/null; }
vol() { wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print int($2*100+0.5)}'; }
longe() { ir $((L / 2)) $((A / 2)); sleep 0.3; }

echo "== barra"
longe; ir 25 14; clicar; sleep 1; confere "maçã abre o menu" 'aberto "menu-maca[.]qml"'; foto maca
tecla 1:1 1:0; sleep 0.5; confere "Esc fecha o menu da maçã" '! aberto "menu-maca[.]qml"'
longe; ir $((L - 60)) 14; clicar; sleep 1.2; confere "relógio abre as notificações" 'painel_aberto Notificacoes'; foto notificacoes
tecla 1:1 1:0; sleep 0.6; confere "Esc fecha as notificações" '! painel_aberto Notificacoes'

echo "== Central"
longe; ir $((L - 140)) 14; clicar; sleep 1.4; confere "ícone da barra abre a Central" 'painel_aberto Central'; foto central
ir $((1276 + DX)) 446; clicar; sleep 0.9; foto som
tecla 1:1 1:0; sleep 0.5; confere "Esc volta do Som para a grade" 'painel_aberto Central'
v0=$(vol); dedo arrastar $((1310 + DX)) 473 $((1400 + DX)) 473 300; sleep 0.8; v1=$(vol)
confere "arrastar o Som muda o volume" '[[ $v1 != $v0 ]]' '"$v0 -> $v1"'; wpctl set-volume @DEFAULT_AUDIO_SINK@ "${v0}%"
b0=$(bash ../13-central-controle/estado.sh | python3 -c 'import json,sys; print(json.load(sys.stdin)["brilho"])')
dedo arrastar $((1400 + DX)) 398 $((1340 + DX)) 398 300; sleep 1; b1=$(bash ../13-central-controle/estado.sh | python3 -c 'import json,sys; print(json.load(sys.stdin)["brilho"])')
confere "arrastar a Tela muda o brilho" '[[ $b1 != $b0 ]]' '"$b0 -> $b1"'
bash ../13-central-controle/estado.sh brilho "$b0" 2>/dev/null
f0=$(systemctl --user is-active foco.service); ir $((1430 + DX)) 308; clicar; sleep 1.2; f1=$(systemctl --user is-active foco.service)
confere "Foco liga pelo círculo" '[[ $f1 != $f0 ]]'; clicar; sleep 1
tecla 1:1 1:0; sleep 0.6; confere "Esc fecha a Central" '! painel_aberto Central'

echo "== Dock"
longe; liberar_dock; sleep 1; foto dock
Y=$((A - 40)); FINDER=$(icone_x org.kde.dolphin.desktop); APPS=$(icone_x apps-mac.desktop); DL=$(icone_x Downloads)
echo "   (Y=$Y Dolphin=$FINDER Apps=$APPS Downloads=$DL)"
ir "$APPS" "$Y"; sleep 0.5; foto dock-hover; clicar; sleep 1
confere "ícone do Apps abre o Apps" '[[ $(estado Apps) != fechada ]]' '$(estado Apps)'; foto apps
tecla 1:1 1:0; sleep 0.8; confere "Esc fecha o Apps" '[[ $(estado Apps) == fechada ]]' '$(estado Apps)'
ir "$DL" "$Y"; clicar; sleep 1; foto downloads; tecla 1:1 1:0; sleep 0.5; longe
n0=$(pgrep -c -x dolphin); ir "$FINDER" "$Y"; clicar; sleep 2; confere "ícone abre o Dolphin" '(( $(pgrep -c -x dolphin) >= 1 ))'; foto dolphin
devolver_janelas; sleep 0.8

echo "== ilha"
longe; ir $((L / 2)) 15; sleep 0.9; foto ilha-previa; clicar; sleep 1.3
confere "clique abre a ilha" '[[ $(estado Ilha) == true* ]]' '$(estado Ilha | cut -c1-30)'; foto ilha
qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.mostrar abrir 0 secoes; sleep 1; foto ilha-apps
w=504; ir $((L / 2 - 200)) 90; clicar; sleep 1.2; s=$(estado Ilha | cut -d'|' -f3); confere "tocar num app da grade abre o app" '[[ $s != secoes ]]' '$s'; foto ilha-app
qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.mostrar alternar 0 ""; sleep 0.8; longe

echo "== Spotlight"
tecla 56:1 57:1 57:0 56:0; sleep 1; confere "Alt+Espaço abre o Spotlight" '[[ $(estado Spotlight) == aberto* ]]' '$(estado Spotlight)'
if [[ $(estado Spotlight) == aberto* ]]; then
  ydotool type "dolphin"; sleep 2; foto spotlight
  n=$(estado Spotlight | cut -d'|' -f2); confere "a busca traz resultados" '(( ${n:-0} > 0 ))' '$n'
  tecla 1:1 1:0; sleep 0.3; tecla 1:1 1:0; sleep 0.6; confere "Esc fecha o Spotlight" '[[ $(estado Spotlight) == fechado ]]'
fi

echo "== alternador, HUD, balão, bloqueio"
ydotool key 125:1 15:1 15:0; sleep 0.9; foto alternador; ydotool key 125:0; sleep 0.5
v0=$(vol); tecla 115:1 115:0; sleep 0.5; foto hud; confere "tecla de volume muda o volume" '[[ $(vol) != $v0 ]]'; wpctl set-volume @DEFAULT_AUDIO_SINK@ "${v0}%"; sleep 1.5
notify-send -a Teste "Teste do visual" "Balão de notificação"; sleep 1; foto balao
timeout 4 /usr/lib/kscreenlocker_greet --testing >/tmp/bloqueio.log 2>&1 & sleep 2.5; foto bloqueio; wait $!
grep -iE "\.qml:|error|cannot" /tmp/bloqueio.log | head -5 | cut -c1-160

encerrar
echo; echo "resultado: $ok passaram, $falhou falharam"
