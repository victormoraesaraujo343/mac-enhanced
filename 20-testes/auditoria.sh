#!/usr/bin/env bash
# Auditoria visual: passa por TODAS as peças, em todos os estados (hover, clique direito, submenus,
# rolagem, listas cheias), com mouse, dedo e teclado de verdade, e deixa um print de cada estado em
# /tmp/testes/a-*.png, em resolução real, para revisar um a um. Não confere nada sozinha: o
# geral.sh confere a lógica; esta mostra o que a lógica não vê (corte, vazamento, sobreposição).
# Vale em qualquer tela. Deixe a ponte desligada: o harness encosta nas bordas.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
L=$TELA_L; A=$TELA_A; DX=$((L - 1556)); M=$((L / 2))
rm -f "$SAIDA"/a-*.png
f() { recorte "a-$1" "$2" "$3" "$4" "$5" >/dev/null; }                 # f nome x y l a
tela() { print "a-$1" >/dev/null; }
longe() { ir "$M" $((A / 2)); sleep 0.25; }
esc() { ydotool key 1:1 1:0; sleep 0.45; }
ilha() { qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.mostrar "$@" >/dev/null; }
fecha_central() { pgrep -f "central[.]qml" | xargs -r kill; sleep 0.3; }
direita=$((L - 460))

echo "== janelas de teste"
setsid -f kcalc >/dev/null 2>&1; setsid -f konsole >/dev/null 2>&1; setsid -f pavucontrol >/dev/null 2>&1; setsid -f kate -n >/dev/null 2>&1; sleep 3
kwin_js 'let y=70, x=40; workspace.windowList().forEach(w=>{ if(["kcalc","konsole","pavucontrol","kate"].some(c=>w.resourceClass.toLowerCase().includes(c))){ w.frameGeometry={x:x,y:y,width:Math.max(620,w.frameGeometry.width),height:Math.max(420,w.frameGeometry.height)}; x+=660; if(x>1800){x=40;y+=560} } }); print("R ok")' >/dev/null
sleep 0.5; tela janelas-varias

echo "== cantos e botões das janelas (janela ativa)"
for c in konsole kcalc pavucontrol kate; do
  g=$(kwin_js "workspace.windowList().forEach(w=>{ if(w.resourceClass.toLowerCase().includes('$c')){ workspace.activeWindow=w; print('R '+Math.round(w.x)+' '+Math.round(w.y)+' '+Math.round(w.width)+' '+Math.round(w.height)); } });")
  read -r x y w h <<<"$g"; sleep 0.4
  [[ -n $x ]] || continue
  ir $((x + w - 40)) $((y + 16)); sleep 0.5   # botões à direita
  f "$c-topo" $((x + w - 300)) "$y" 300 60
  ir "$M" $((A / 2)); sleep 0.2
  f "$c-canto-ie" $((x - 8)) $((y + h - 40)) 60 60
  f "$c-canto-id" $((x + w - 52)) $((y + h - 40)) 60 60
  f "$c-canto-sd" $((x + w - 52)) $((y - 8)) 60 60
done
# botão verde: menu de mover e redimensionar
g=$(kwin_js "workspace.windowList().forEach(w=>{ if(w.resourceClass.toLowerCase().includes('kate')){ workspace.activeWindow=w; print('R '+Math.round(w.x)+' '+Math.round(w.y)+' '+Math.round(w.width)); } });")
read -r x y w <<<"$g"; if [[ -n $x ]]; then ir $((x + w - 50)) $((y + 16)); sleep 1.3; f menu-verde $((x + w - 400)) "$y" 400 300; longe; fi

echo "== barra: menus do app"
kwin_js "workspace.windowList().forEach(w=>{ if(w.resourceClass.toLowerCase().includes('kate')) workspace.activeWindow=w; });" >/dev/null; sleep 0.6
f barra-esq 0 0 900 30; f barra-dir $direita 0 460 30
echo "   menu: $(qdbus6 org.redrix.MenuApp /Hud org.redrix.Hud.estado | cut -c1-80)"
ir 110 14; clicar; sleep 0.7; f menu-1 0 0 900 520
passar 90 0; sleep 0.7; f menu-2 0 0 900 520
passar 90 0; sleep 0.7; f menu-3 0 0 1100 700
esc; esc

echo "== maçã e submenu"
ir 25 14; clicar; sleep 0.7; f maca 0 0 720 420
ir 150 160; sleep 0.8; f maca-sub 0 0 720 520
esc; esc; longe

echo "== bandeja e relógio"
ir $((L - 172)) 14; clicar; sleep 1; f bandeja $((L - 700)) 0 700 500
esc; esc; longe
ir $((L - 60)) 14; clicar; sleep 1.2; f notif-vazio $((L - 500)) 0 500 900; esc; longe

echo "== Central: grade e cada detalhe"
central() { fecha_central; longe; setsid -f central-controle >/dev/null 2>&1; sleep 1.4; }
central; f central $((L - 420)) 0 420 660
for d in "148 1335 bt" "231 1339 localsend" "232 1430 telas" "308 1354 teclado" "308 1473 foco" "370 1275 tela" "446 1276 som" "605 1392 editar"; do
  read -r yy xx n <<<"$d"; central; dedo toque $((xx + DX)) "$yy"; sleep 1; f "central-$n" $((L - 420)) 0 420 760
done
fecha_central

echo "== notificações: balão, pilha, ×"
longe
notify-send -a Auditoria "Título bem comprido para ver se ele corta ou passa por cima do horário da notificação" "Corpo comprido com várias palavras para ver a quebra de linha, o limite de duas linhas e a margem direita do cartão de notificação"; sleep 1; f balao $((L - 500)) 0 500 220
notify-send -a Auditoria -i firefox "Com ícone" "Curto"; sleep 0.4
notify-send -a Auditoria "Terceira" "Empilhada"; sleep 1.2; f balao-3 $((L - 500)) 0 500 400
ir $((L - 250)) 80; sleep 0.5; f balao-hover $((L - 500)) 0 500 220; longe; sleep 6
ir $((L - 60)) 14; clicar; sleep 1.2; f notif-pilha $((L - 500)) 0 500 900
ir $((L - 200)) 100; sleep 0.5; f notif-x $((L - 500)) 0 500 400
clicar; sleep 0.8; f notif-aberta $((L - 500)) 0 500 900
esc; longe

echo "== Dock (sem janelas por cima)"
liberar_dock; sleep 1
Y=$((A - 40)); J=$((M - 700)); recorta() { f "$1" "$J" $((A - 640)) 1400 640; }
recorta dock
for ic in org.kde.dolphin.desktop firefox.desktop apps-mac.desktop Downloads Lixo; do
  X=$(icone_x "$ic"); [[ -n $X && $X != -1 ]] || continue
  ir "$X" "$Y"; sleep 0.6; recorta "dock-hover-${ic%%.*}"
  clicar dir; sleep 0.8; recorta "dock-direito-${ic%%.*}"; esc; esc
done
X=$(icone_x firefox.desktop); ir "$X" "$Y"; sleep 1.6; recorta dock-previa; longe
sleep 1; X=$(icone_x Downloads); ir "$X" "$Y"; sleep 0.4; clicar; sleep 1.1; recorta dock-downloads; esc; longe
tela mesa
ydotool mousemove --absolute -x 0 -y 0; ir 900 500; clicar dir; sleep 0.9; f mesa-direito 800 400 800 700; esc; longe

echo "== Apps: rolar, categoria, busca"
qdbus6 org.redrix.Apps /Hud org.redrix.Hud.alternar; sleep 1; tela apps
ir "$M" $((A / 2 + 100)); dedo roda -6; sleep 1; tela apps-rolado
dedo roda -30; sleep 1; tela apps-fim
ydotool type "fire"; sleep 1.2; tela apps-busca
esc; esc; [[ $(qdbus6 org.redrix.Apps /Hud org.redrix.Hud.estado) != fechada ]] && qdbus6 org.redrix.Apps /Hud org.redrix.Hud.alternar; sleep 0.6; longe

echo "== Spotlight: lista longa e conta"
ydotool key 56:1 57:1 57:0 56:0; sleep 0.9; f spot-vazio $((M - 500)) 150 1000 200
ydotool type "2+2"; sleep 1.2; f spot-conta $((M - 500)) 150 1000 600
ydotool key 14:1 14:0 14:1 14:0 14:1 14:0; ydotool type "a"; sleep 1.5; f spot-lista $((M - 500)) 150 1000 800
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do ydotool key 108:1 108:0; sleep 0.05; done; sleep 0.5; f spot-rolado $((M - 500)) 150 1000 800
esc; esc; longe

echo "== alternador e HUD"
ydotool key 125:1 15:1 15:0; sleep 0.9; tela alternador; ydotool key 125:0; sleep 0.5
v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print int($2*100+0.5)}'); ydotool key 115:1 115:0; sleep 0.5; f hud $((L - 500)) 0 500 120; wpctl set-volume @DEFAULT_AUDIO_SINK@ "$v%"; sleep 1.5
ydotool key 225:1 225:0; sleep 0.5; f hud-brilho $((L - 500)) 0 500 120; sleep 1.5

echo "== ilha: pílula, hover e cada app"
devolver_janelas; sleep 0.8; longe; sleep 0.8
f pilula $((M - 500)) 0 1000 60
ir "$M" 15; sleep 0.9; f ilha-previa $((M - 600)) 0 1200 300; longe; sleep 0.5
clique_dir() { ir "$M" 15; clicar dir; sleep 1; f ilha-direito $((M - 600)) 0 1200 420; esc; }
clique_dir
for a in secoes musica prateleira timer agentes notas sistema downloads celular rede area camera foco lembretes ajustes som; do
  ilha abrir 0 "$a"; sleep 1.4; f "ilha-$a" $((M - 700)) 0 1400 520
done
ilha abrir 0 ajustes; sleep 1
ilha alternar 0 ""; sleep 0.8

echo "== bloqueio"
timeout 4 /usr/lib/kscreenlocker_greet --testing >/tmp/bloqueio.log 2>&1 & sleep 2.5; tela bloqueio; wait $!

pkill -x kcalc; pkill -x pavucontrol; pkill -x kate
python3 - <<'P'
import json, os
a = os.path.expanduser("~/.local/share/redrix-notificacoes.json")
try:
    d = json.load(open(a)); json.dump([x for x in d if x.get("app") != "Auditoria"], open(a, "w"))
except (OSError, ValueError):
    pass
P
encerrar
echo "== fim: $(ls "$SAIDA"/a-*.png | wc -l) prints"
journalctl --user --since -6min --no-pager -o cat | grep -E "(redrix-visual-mac|org\.redrix)[^ ]*:[0-9]+" | grep -vE "propertyCache|Binding loop" | sed -E 's#^.*(redrix-visual-mac/|plasmoids/)##' | cut -c1-150 | sort | uniq -c | sort -rn | head -25
