#!/usr/bin/env bash
# Com a ponte LIGADA: o uso normal encosta nas bordas o tempo todo (barra em cima, Dock embaixo). A
# borda não pode engolir o clique nem prender o cursor. Só movimentos relativos, sem pular.
cd "$(dirname "$0")"; source mouse.sh; iniciar
L=$TELA_L; A=$TELA_A
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1 ${3:+($(eval echo "$3"))}"; falhou=$((falhou+1)); fi; }
aberto() { pgrep -f "$1" >/dev/null; }
vai() { local x y; read -r x y < <(pos); ydotool mousemove -x $(( $1 - ${x%.*} )) -y $(( $2 - ${y%.*} )); sleep 0.1; }
ponte() { qdbus6 org.redrix.Ponte /Hud org.redrix.Hud.estado 2>/dev/null; }

vai $((L / 2)) 400; sleep 0.3
# a captura só entra depois do primeiro toque na borda: os movimentos a mais é que a acionam
empurra() { ydotool mousemove -x 0 -y -150; sleep 0.03; for i in 1 2 3 4; do ydotool mousemove -x 0 -y "-$1"; sleep 0.02; done; }
echo "== clicar na maçã durante o empurrão: o clique não se perde e o cursor não pula"
for t in 1 2 3; do
  vai 25 80; empurra 8; f=$(ponte); ydotool click 0xC0; sleep 0.9; p=$(pos)
  confere "tentativa $t abre a maçã (fenda $f)" 'aberto "menu-maca[.]qml"' '"cursor $p"'
  confere "tentativa $t: cursor continua na barra" '(( ${p##* } < 6 ))' '"cursor $p"'
  ydotool key 1:1 1:0; sleep 0.5
done
echo "== só encostar e parar: sem salto"
vai 300 80; empurra 8; sleep 0.6; p=$(pos); confere "encostar de leve não joga o cursor para baixo" '(( ${p##* } < 6 ))' '"cursor $p"'
echo "== empurrão de verdade e desistir: recua"
vai 300 80; ydotool mousemove -x 0 -y -150; sleep 0.03; for i in 1 2 3 4 5 6 7 8; do ydotool mousemove -x 0 -y -30; sleep 0.03; done; sleep 0.7; p=$(pos); confere "desistir depois de empurrar recua o cursor" '(( ${p##* } > 15 ))' '"cursor $p"'
echo "== deslizar pela borda de cima"
vai 300 80; empurra 3; a=$(pos); for i in 1 2 3 4 5 6 7 8 9 10; do ydotool mousemove -x 40 -y 0; sleep 0.04; done; sleep 0.5; b=$(pos)
confere "o cursor desliza pela borda (não prende)" '(( ${b%%[. ]*} - ${a%%[. ]*} > 250 ))' '"$a -> $b; ponte: $(ponte)"'
echo "== descer até o Dock e clicar"
vai $((L / 2)) 400; X=$(icone_x apps-mac.desktop); vai "$X" $((A - 60)); ydotool mousemove -x 0 -y 200; sleep 0.8; p=$(pos); d=$(qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado | python3 -c 'import json,sys; print(json.load(sys.stdin).get("recolhido"))')
confere "encostar embaixo mostra o Dock" '[[ $d == False ]]' '"recolhido=$d cursor $p; ponte: $(ponte)"'
X=$(icone_x apps-mac.desktop); read -r x y < <(pos); ydotool mousemove -x $((X - ${x%.*})) -y -30; sleep 0.5; ydotool click 0xC0; sleep 1
s=$(qdbus6 org.redrix.Apps /Hud org.redrix.Hud.estado); confere "clicar no Dock abre o Apps" '[[ $s != fechada ]]' '"$s"'
[[ $s != fechada ]] && qdbus6 org.redrix.Apps /Hud org.redrix.Hud.alternar
sleep 0.4; vai $((L / 2)) 400; sleep 0.3
encerrar
echo "== $ok passaram, $falhou falharam"
journalctl --user -u app-de.feschber.LanMouse@redrix --since -1min --no-pager -o cat | grep -E "push|enter|releas" | grep -v "entered this device" | tail -8 | cut -c1-110
