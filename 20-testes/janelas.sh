#!/usr/bin/env bash
# Roteiro das janelas: atalhos do Mac (teclas de verdade) e folha. Usa só janelas do Dolphin
# abertas pelo próprio teste (as do Victor não são tocadas: nenhuma tecla vai com outra em foco).
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
js() {   # roda um trecho no KWin e devolve o que ele imprimir com print("R ...")
  echo "$1" > /tmp/js-teste.js
  local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/js-teste.js "t$RANDOM")
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run; sleep 0.25
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.stop
  journalctl --user -n 30 -o cat | grep '^js: R \|^R ' | tail -1 | sed 's/^js: //; s/^R //'
}
dolphins() { js 'print("R " + workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow).length)'; }
minimizados() { js 'print("R " + workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin" && w.minimized).length)'; }
ativa_dolphin() { [[ $(janela_ativa) == org.kde.dolphin ]]; }
abrir2() {
  pkill -x dolphin; sleep 0.8
  setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 2
  setsid -f dolphin --new-window ~/Pictures >/dev/null 2>&1; sleep 3
}
cmd() { ativa_dolphin || { echo "  (pulado: Dolphin não está na frente)"; return 1; }; tecla 125:1 "$1":1 "$1":0 125:0; sleep 1; }

abrir2; confere "duas janelas do Dolphin abertas" '[[ $(dolphins) == 2 ]]'
cmd 17; confere "⌘W fecha só a janela da frente" '[[ $(dolphins) == 1 ]]'
setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 2
cmd 50; confere "⌘M minimiza" '[[ $(minimizados) == 1 ]]'
js 'workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin").forEach(w => { w.minimized = false; workspace.activeWindow = w; }); print("R ok")' >/dev/null; sleep 0.5
cmd 35; confere "⌘H oculta as duas janelas do app" '[[ $(minimizados) == 2 ]]'
js 'workspace.windowList().filter(w => w.resourceClass == "org.kde.dolphin").forEach(w => { w.minimized = false; workspace.activeWindow = w; }); print("R ok")' >/dev/null; sleep 0.5

# folha: "Criar nova pasta" (Ctrl+Shift+N) é um diálogo modal do Dolphin; tem que encostar no topo
ativa_dolphin && { tecla 29:1 42:1 49:1 49:0 42:0 29:0; sleep 1.5; }
f=$(js 'const d = workspace.activeWindow; const m = d && d.transientFor; print("R " + (m ? Math.round(d.frameGeometry.y - m.clientGeometry.y) + " " + Math.round((d.frameGeometry.x + d.frameGeometry.width/2) - (m.frameGeometry.x + m.frameGeometry.width/2)) : "sem"))')
recorte folha 0 0 $TELA_L 800 >/dev/null
confere "folha encostada no topo e centralizada ($f)" '[[ $f != sem && ${f% *} -ge -2 && ${f% *} -le 2 && ${f#* } -ge -2 && ${f#* } -le 2 ]]'
[[ $(janela_ativa) == org.kde.dolphin ]] && { tecla 1:1 1:0; sleep 0.6; }

echo "== botão verde"
[[ $(janela_ativa) == org.kde.dolphin ]] && { tecla 1:1 1:0; sleep 0.5; }   # fecha a folha
pkill -x dolphin; sleep 0.8; setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 2.5   # uma janela só
js 'const w = workspace.windowList().find(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow); w.setMaximize(false, false); w.frameGeometry = { x: 400, y: 200, width: 760, height: 577 }; print("R ok")' >/dev/null; sleep 0.6
menu() { qdbus6 org.redrix.MenuVerde /Hud org.redrix.Hud.estado; }
geo() { js 'const w = workspace.windowList().find(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow); print("R " + [w.frameGeometry.x, w.frameGeometry.y, w.frameGeometry.width, w.frameGeometry.height].map(Math.round).join(" "))'; }
ate() { local n=12 i; for i in $(seq $n); do passar $(( $1 / n )) $(( $2 / n )); sleep 0.03; done; }
verde() { read fx fy fw fh < <(geo); ir $((fx + fw - 50)) $((fy + 18)); sleep 1; }   # botões à direita
verde; recorte menu-verde $((fx + fw - 400)) $fy 400 300 >/dev/null
confere "parar no botão verde abre o menu" '[[ $(menu) == aberto ]]'
ate -180 72; clicar; sleep 1; read fx fy fw fh < <(geo)
confere "Mover e Redimensionar › Esquerda ($fx $fw)" '[[ $fx -le 2 && $fw -gt $((TELA_L / 2 - 78)) && $fw -lt $((TELA_L / 2 + 22)) ]]'
verde; ate -168 168; clicar; sleep 1; read fx fy fw fh < <(geo)
confere "Centralizar ($fx $fw)" '[[ $fx -gt 50 && $(( fx + fw / 2 )) -ge $((TELA_L / 2 - 8)) && $(( fx + fw / 2 )) -le $((TELA_L / 2 + 8)) ]]'
verde; ate -168 142; clicar; sleep 1; read fx fy fw fh < <(geo)
confere "Preencher ($fw)" '[[ $fw -gt $((TELA_L - 56)) ]]'
verde; ate -168 142; clicar; sleep 1     # desfaz o Preencher
ir 700 600; sleep 0.6; confere "o menu fecha quando o mouse sai" '[[ $(menu) == fechado ]]'
n0=$(areas_ids | wc -l)
confere "Preencher não cria área de trabalho" '[[ $(areas_ids | wc -l) == $n0 ]]'
echo "== Tela Cheia ganha um Space (área) só dela"
inv() { qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "$1"; sleep 1.2; }
inv "Window Fullscreen"; confere "Tela Cheia cria uma área nova e vai para ela" '[[ $(areas_ids | wc -l) == $((n0 + 1)) ]]'
inv "Window Fullscreen"; confere "sair da Tela Cheia volta e apaga a área" '[[ $(areas_ids | wc -l) == $n0 ]]'
echo "== arrastar até o topo preenche (como no Mac)"
read fx fy fw fh < <(geo); ir $((fx + fw / 2)) $((fy + 12)); ydotool click 0x40; sleep 0.2
for k in $(seq 20); do passar 0 -$(( (fy + 12) / 20 + 1 )); sleep 0.02; done; sleep 0.6; ydotool click 0x80; sleep 1
read fx fy fw fh < <(geo); confere "arrastar a janela até o topo preenche a tela ($fw)" '[[ $fw -gt $((TELA_L - 56)) ]]'

setsid -f dolphin --new-window ~/Pictures >/dev/null 2>&1; sleep 2.5
cmd 16; confere "⌘Q encerra o app (todas as janelas)" '[[ $(dolphins) == 0 ]]'
pkill -x dolphin
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
