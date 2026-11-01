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
  setsid -f dolphin --new-window ~/Pictures >/dev/null 2>&1; sleep 2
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
recorte folha 0 0 1556 800 >/dev/null
confere "folha encostada no topo e centralizada ($f)" '[[ $f != sem && ${f% *} -ge -2 && ${f% *} -le 2 && ${f#* } -ge -2 && ${f#* } -le 2 ]]'
[[ $(janela_ativa) == org.kde.dolphin ]] && { tecla 1:1 1:0; sleep 0.6; }

cmd 16; confere "⌘Q encerra o app (todas as janelas)" '[[ $(dolphins) == 0 ]]'
pkill -x dolphin
echo; echo "resultado: $ok passaram, $falhou falharam"
