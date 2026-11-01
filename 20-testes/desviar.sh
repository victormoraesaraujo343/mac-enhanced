#!/usr/bin/env bash
# Dock "desviar das janelas" (como o Dock do PC) e Tela Cheia de verdade, com mouse real.
# Abre um KWrite de teste e o fecha no fim; devolve minimizadas/restauradas as janelas que mexer.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
estado() { qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado; }
kjs() {   # roda um trecho de script do KWin e devolve as linhas "K …" que ele imprimir
  echo "$1" > /tmp/desviar.js
  local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/desviar.js "desviar$RANDOM")
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run; sleep 0.3
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.stop
  journalctl --user -n 60 -o cat --since "-3s" | grep -o 'K .*' | tail -1
}
geo() { kjs 'workspace.windowList().forEach(w=>{ if(w.resourceClass=="org.kde.kwrite") print("K "+Math.round(w.frameGeometry.y)+" "+Math.round(w.frameGeometry.y+w.frameGeometry.height)+" "+Math.round(w.frameGeometry.width)+" "+w.fullScreen); });'; }
atalho() { qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "$1"; sleep 1.5; }
read -r _ ALT < <(kjs 'print("K "+Math.round(workspace.activeScreen.geometry.height))')
read -r _ LARG < <(kjs 'print("K "+Math.round(workspace.activeScreen.geometry.width))')

echo "== sem janela perto, o Dock fica à vista"
MIN=$(kjs 'let n=[]; workspace.windowList().forEach(w=>{ if(w.normalWindow && !w.minimized && w.resourceClass!="org.qt-project.qml6"){ n.push(w.internalId.toString()); w.minimized=true; } }); print("K "+n.join(","))'); MIN=${MIN#K }
sleep 1.2
confere "Dock visível sem janelas" 'estado | grep -q "\"recolhido\":false"'

echo "== janela maximizada vai até embaixo e o Dock desce"
pkill -x kwrite; setsid -f kwrite >/dev/null 2>&1; sleep 3
kjs 'workspace.windowList().forEach(w=>{ if(w.resourceClass=="org.kde.kwrite") w.setMaximize(true, true); }); print("K ok")' >/dev/null; sleep 1.5; read -r _ Y0 Y1 W FS < <(geo)
confere "maximizada até a borda de baixo ($Y1 de $ALT)" '(( Y1 >= ALT - 1 && W >= LARG - 1 ))'
sleep 0.8
confere "Dock recolhido com janela por cima" 'estado | grep -q "\"recolhido\":true"'

echo "== borda de baixo chama o Dock; sair o esconde de novo"
ir $((LARG / 2)) $((ALT - 1)); sleep 0.6
confere "encostar na borda mostra o Dock" 'estado | grep -q "\"recolhido\":false"'
recorte desviar-chamado $((LARG / 2 - 400)) $((ALT - 170)) 800 170 >/dev/null
ir $((LARG / 2)) $((ALT - 40)); sleep 0.6
confere "continua à vista com o mouse em cima" 'estado | grep -q "\"recolhido\":false"'
ir $((LARG / 2)) 400; sleep 1
confere "sair com o mouse esconde" 'estado | grep -q "\"recolhido\":true"'
for k in 1 2 3 4 5 6; do ir $((LARG / 2)) $((ALT - 1)); sleep 0.08; ir $((LARG / 2)) $((ALT - 200)); sleep 0.08; done
ir $((LARG / 2)) 400; sleep 1
confere "entrar/sair rápido termina escondido" 'estado | grep -q "\"recolhido\":true"'

echo "== Tela Cheia cobre a tela inteira"
atalho "Window Fullscreen"; read -r _ Y0 Y1 W FS < <(geo)
confere "tela cheia de 0 a $ALT" '[[ $FS == true ]] && (( Y0 == 0 && Y1 >= ALT - 1 ))'
print desviar-telacheia >/dev/null
atalho "Window Fullscreen"; restaurar_areas >/dev/null 2>&1

pkill -x kwrite; sleep 1
kjs "const ids='$MIN'.split(','); workspace.windowList().forEach(w=>{ if(ids.indexOf(w.internalId.toString())>=0) w.minimized=false; }); print('K ok')" >/dev/null
encerrar
echo "desviar: $ok passaram, $falhou falharam"
