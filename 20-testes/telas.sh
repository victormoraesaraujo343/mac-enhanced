#!/usr/bin/env bash
# Duas telas (#35): barra em cada tela, Dock na tela em foco, Central, menus da barra, Spotlight e
# Apps na tela do mouse. Precisa de duas telas ligadas (monitor de verdade, ou um virtual:
# krfb-virtualmonitor --name teste --resolution 1280x800 --password <senha> --port 5911, que abre uma
# porta VNC enquanto roda). Mouse e dedo de verdade; devolve as janelas como estavam.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1 ($3)"; falhou=$((falhou+1)); fi; }
js() { kwin_js "$1"; }
# telas na ordem do KWin: nome x y largura altura
mapfile -t TELAS < <(js 'print("R " + workspace.screens.map(s => [s.name, s.geometry.x, s.geometry.y, s.geometry.width, s.geometry.height].join(" ")).join(";"))' | tr ';' '\n')
(( ${#TELAS[@]} >= 2 )) || { echo "precisa de duas telas ligadas (há ${#TELAS[@]})"; exit 2; }
read -r N1 X1 Y1 L1 A1 <<< "${TELAS[0]}"; read -r N2 X2 Y2 L2 A2 <<< "${TELAS[1]}"
echo "tela 1: $N1 ${L1}x$A1 em $X1,$Y1 · tela 2: $N2 ${L2}x$A2 em $X2,$Y2"
# em que tela está a superfície de camada de um processo (no KWin elas não têm título: acha pelo pid)
tela_pid() { js "const w = workspace.stackingOrder.find(w => w.pid == ${1:-0} && !w.deleted); print(\"R \" + (w ? w.output.name : \"nenhuma\"))"; }
pid_de() { case $1 in
  Dock) systemctl --user show -p MainPID --value dock.service;;
  Central) p=$(pgrep -f "central[.]qml" | head -1); echo "${p:-$(systemctl --user show -p MainPID --value redrix-sessao.service)}";;   # menu da barra ou a Central (no redrix-sessao)
  Sessao) systemctl --user show -p MainPID --value redrix-sessao.service;;   # Spotlight e Apps
esac; }
x_pid() { js "const w = workspace.stackingOrder.find(w => w.pid == ${1:-0} && !w.deleted); print(\"R \" + (w ? Math.round(w.frameGeometry.x) : -1))"; }
no_meio() { ir $(( $2 + $4 / 2 )) $(( $3 + $5 / 2 )); sleep 0.4; }   # no_meio nome x y l a
liberar_dock   # minimiza as janelas abertas (devolvidas no fim)

echo "== barra"
n=$(qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript 'var t = {}; panels().forEach(function (p) { if (p.location === "top") t[p.screen] = 1; }); print(Object.keys(t).length)')
confere "barra de cima em cada tela" '(( n >= ${#TELAS[@]} ))' "$n de ${#TELAS[@]}"

echo "== Dock na tela em foco"
setsid -f dolphin >/dev/null 2>&1; sleep 2.5
foco_em() {  # leva a janela de teste para a tela e ativa
  js "const w = workspace.windowList().find(w => w.resourceClass == \"org.kde.dolphin\" && w.normalWindow); const s = workspace.screens.find(s => s.name == \"$1\"); workspace.sendClientToScreen(w, s); workspace.activeWindow = w; print(\"R ok\")" >/dev/null
  sleep 1.5
}
foco_em "$N2"; t=$(tela_pid "$(pid_de Dock)"); confere "janela ativa na tela 2 leva o Dock junto" '[[ $t == "$N2" ]]' "$t"
foco_em "$N1"; t=$(tela_pid "$(pid_de Dock)"); confere "voltar para a tela 1 traz o Dock de volta" '[[ $t == "$N1" ]]' "$t"
js 'workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow).forEach(w => w.closeWindow()); print("R ok")' >/dev/null

echo "== Central, Spotlight e Apps na tela do mouse"
for n in 2 1; do
  eval "nome=\$N$n; x=\$X$n; y=\$Y$n; l=\$L$n; a=\$A$n"
  no_meio "$nome" "$x" "$y" "$l" "$a"
  setsid -f central-controle >/dev/null 2>&1; sleep 1.4
  t=$(tela_pid "$(pid_de Central)"); confere "Central com o mouse na tela $n" '[[ $t == "$nome" ]]' "$t"
  pkill -f "central[.]qml"; sleep 0.4
  spotlight >/dev/null 2>&1; sleep 1
  t=$(tela_pid "$(pid_de Sessao)"); confere "Spotlight com o mouse na tela $n" '[[ $t == "$nome" ]]' "$t"
  spotlight >/dev/null 2>&1; sleep 0.6
  apps-mac >/dev/null 2>&1; sleep 1
  t=$(tela_pid "$(pid_de Sessao)"); confere "Apps com o mouse na tela $n" '[[ $t == "$nome" ]]' "$t"
  apps-mac >/dev/null 2>&1; sleep 0.6
done

echo "== menu da barra da tela 2"
# Wi-Fi fica a 177 px da borda direita da barra (no notebook, em 1379 de 1556)
ir $(( X2 + L2 - 177 )) $(( Y2 + 12 )); clicar; sleep 1.4
t=$(tela_pid "$(pid_de Central)"); confere "Wi-Fi da barra da tela 2 abre o menu na tela 2" '[[ $t == "$N2" ]]' "$t"
x=$(x_pid "$(pid_de Central)")
confere "o menu fica embaixo do ícone (x dentro da tela 2)" '(( x >= X2 && x <= X2 + L2 ))' "$x"
tecla 1:1 1:0; sleep 0.6

devolver_janelas
echo; echo "resultado: $ok passaram, $falhou falharam"
