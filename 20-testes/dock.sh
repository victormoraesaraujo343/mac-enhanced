#!/usr/bin/env bash
# Roteiro de teste do Dock (mouse e dedo reais). Prints em /tmp/testes/dock-*.png.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
L=$TELA_L; A=$TELA_A; MX=$((L / 2 - 778)); DY=$((A - 1037))   # Dock: centro horizontal e base da tela
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); return 1; fi; }
foto() { recorte "dock-$1" $((250 + MX)) $((600 + DY)) 1056 437 >/dev/null; }
Y=$((996 + DY))   # meio dos ícones parados
# posições dos ícones informadas pelo próprio Dock (mudam quando abre um app que não está fixado)
FINDER=$(icone_x org.kde.dolphin.desktop); APPS=$(icone_x apps-mac.desktop); KONSOLE=$(icone_x org.kde.konsole.desktop)
VLC=$(icone_x vlc.desktop); DL=$(icone_x Downloads); LIXO=$(icone_x Lixo)
echo "(ícones: Dolphin $FINDER, Apps $APPS, VLC $VLC, Downloads $DL, Lixo $LIXO)"
fora() { ir $((778 + MX)) 400; sleep 0.4; }
liberar_dock   # o Dock à vista (ele desvia das janelas)

echo "== hover e ampliação"
fora; foto parado
ir $KONSOLE $Y; sleep 0.6; foto hover
ir $((778 + MX)) $((880 + DY)); sleep 0.6; foto acima   # acima do Dock: sem ampliação, o clique passa para trás
fora

echo "== chacoalhar o mouse em cima (o cursor cresce) e entrar/sair rápido"
ir $((778 + MX)) $((990 + DY))
( sleep 0.2; for k in 1 2 3 4 5 6; do print "dock-chacoalho$k" >/dev/null; done ) &
for k in $(seq 60); do passar 300 -60; sleep 0.012; passar -300 60; sleep 0.012; passar 0 150; sleep 0.01; passar 0 -150; done
wait; fora

echo "== abrir app pelo Dock (pula) e encerrar pelo menu"
pkill -x vlc; sleep 0.5
ir $VLC $Y; clicar; sleep 0.4; foto pulo; sleep 3
confere "clique abre o VLC" 'pgrep -x vlc >/dev/null'
fora; ir $VLC $Y; clicar dir; sleep 0.8; foto menu-app
# "Encerrar" é a última linha do menu, logo acima do ícone
ir $VLC $(( Y - 54 )); sleep 0.3; foto menu-app-encerrar; clicar; sleep 2
confere "Encerrar fecha o VLC" '! pgrep -x vlc >/dev/null'

echo "== menu do Lixo: Esc fecha; clique fora fecha"
fora; ir $LIXO $Y; clicar dir; sleep 0.8; foto menu-lixo
tecla 1:1 1:0; sleep 0.5; foto menu-lixo-esc
ir $LIXO $Y; clicar dir; sleep 0.8; ir 300 400; clicar; sleep 0.6; foto menu-lixo-fora

echo "== pilha de Downloads com o dedo"
dedo toque $DL $Y; sleep 1; foto pilha
dedo toque 300 300; sleep 0.8; foto pilha-fechada

echo "== segurar o ícone (dedo) abre o menu, sem abrir o app"
pkill -x vlc; sleep 0.5
dedo segurar $VLC $Y 900; sleep 0.8; foto segurar
confere "segurar não abre o app" '! pgrep -x vlc >/dev/null'
tecla 1:1 1:0; sleep 0.4

echo "== arrastar para reordenar (dedo) e para fora (mouse); a configuração volta no fim"
C=~/.config/QtProject/"Qml Runtime.conf"; cp "$C" /tmp/dock-conf.teste
ordem() { grep fixos "$C" | tr "," "\n" | sed "s/.*applications://" | tr '\n' ' '; }
FF=$(icone_x firefox.desktop)
fora; dedo arrastar $VLC $Y $FF $Y 700; sleep 1.5
confere "arrastar muda a ordem e grava" '[[ $(ordem) == *"apps-mac.desktop vlc.desktop firefox"* ]]'
VLC2=$(icone_x org.localsend.localsend_app.desktop); n0=$(ordem | wc -w); fora; ir $VLC2 $((1020 + DY)); ydotool click 0x40; sleep 0.2; for k in $(seq 25); do passar 0 -10; sleep 0.02; done
sleep 0.3; foto remover; ydotool click 0x80; sleep 1.5
confere "arrastar para fora tira do Dock" '[[ $(ordem | wc -w) -eq $((n0 - 1)) ]]'
fora; foto depois-remover
systemctl --user stop dock; cp /tmp/dock-conf.teste "$C"; systemctl --user start dock; sleep 3
confere "configuração restaurada" '[[ $(ordem) == *"localsend_app.desktop vlc.desktop"* ]]'

echo "== Apps com o dedo"
# o Apps fica residente (redrix-sessao): confere pelo estado que ele publica no DBus
apps_estado() { qdbus6 org.redrix.Apps /Hud org.redrix.Hud.estado 2>/dev/null; }
dedo toque $APPS $Y; sleep 1.5
confere "toque no Apps abre a janela" '[[ $(apps_estado) != fechada ]]'
tecla 1:1 1:0; sleep 0.8
confere "Esc fecha o Apps" '[[ $(apps_estado) == fechada ]]'

echo "== toque com o dedo não é mouse (#37): sem ampliação, toque curto abre, segurar abre o menu"
est() { qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado; }
tem() { est | grep -q "\"$1\":$2"; }
fora; sleep 0.5
fechar_dedo() { dedo toque $((L / 2)) $((A / 3)); sleep 0.7; }   # tocar fora fecha (o comando do dedo não espera)
dedo toque $DL $Y; sleep 0.35
confere "toque na pilha de Downloads não liga a ampliação" 'tem ampliando false'
confere "toque curto abre a pilha (não o menu)" 'tem pilha true && tem menu false'
fechar_dedo; confere "tocar fora fecha a pilha" 'tem pilha false'
dedo arrastar $DL $Y $((DL + 4)) $((Y - 3)) 250; sleep 0.7
confere "toque de 250 ms com o dedo tremendo abre a pilha" 'tem pilha true && tem menu false'
fechar_dedo
dedo segurar $DL $Y 800; sleep 1.2
confere "segurar abre o menu, sem ampliar" 'tem menu true && tem ampliando false'
fechar_dedo; fora
confere "depois do dedo o Dock não fica ampliado" 'tem ampliando false'

echo "== arrastar um arquivo da pilha de Downloads para o navegador (#1)"
if command -v chromium >/dev/null; then
  echo "conteudo de teste" > ~/Downloads/teste-arrastar.txt; sleep 0.3
  fechar_chromium() { kwin_js 'workspace.windowList().filter(w => w.resourceClass.indexOf("chromium") >= 0).forEach(w => w.closeWindow()); print("R ok")' >/dev/null; sleep 1.5; }
  janela_soltar() { kwin_js 'const w = workspace.windowList().find(w => w.caption.indexOf("solte aqui") >= 0 || w.caption.indexOf("SOLTOU") >= 0); if (w) { w.frameGeometry = {x: 100, y: 80, width: 700, height: 500}; workspace.activeWindow = w; } print("R " + (w ? w.caption : ""))'; }
  abrir_soltar() {   # página que mostra no título o arquivo solto nela
    fechar_chromium; rm -rf /tmp/chromium-teste
    setsid -f chromium --user-data-dir=/tmp/chromium-teste --no-first-run --new-window "file://$PWD/soltar.html" >/dev/null 2>&1; sleep 4
    janela_soltar >/dev/null; sleep 0.6; fora
  }
  IY=$((A - 70 - 6 - 50))   # meio do item mais novo do leque
  abrir_soltar; DL=$(icone_x Downloads)   # os testes de cima mexem nos ícones
  ir $DL $Y; clicar; sleep 1
  ir $DL $IY; sleep 0.3; ydotool click 0x40; sleep 0.15
  for k in $(seq 25); do passar $(( (450 - DL) / 25 )) $(( (330 - IY) / 25 )); sleep 0.02; done
  sleep 0.5; ydotool click 0x80; sleep 1.2
  t=$(janela_soltar); confere "mouse: arrastar do leque solta o arquivo no navegador" '[[ $t == *"SOLTOU teste-arrastar.txt:18"* ]]' || echo "  título: $t"
  abrir_soltar
  dedo toque $DL $Y; sleep 1
  dedo arrastar $DL $IY 450 330 700; sleep 2
  t=$(janela_soltar); confere "dedo: arrastar do leque solta o arquivo no navegador" '[[ $t == *"SOLTOU teste-arrastar.txt:18"* ]]' || echo "  título: $t"
  confere "a pilha fecha ao arrastar" 'tem pilha false'
  fechar_chromium; rm -rf /tmp/chromium-teste ~/Downloads/teste-arrastar.txt; fora
else echo "  (pulado: sem chromium)"; fi

echo "== deslizar da borda de baixo chama o Dock recolhido (dedo, #27)"
recolhido() { qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado | grep -q '"recolhido":true'; }
antes=$(kwin_js 'print("R " + workspace.windowList().map(w => w.internalId.toString()).join(","))')
setsid -f konsole >/dev/null 2>&1; sleep 2   # uma janela maximizada cobre o Dock e ele recolhe
JID=$(kwin_js "const a = '$antes'.split(','); const w = workspace.windowList().find(w => w.resourceClass == 'org.kde.konsole' && w.normalWindow && a.indexOf(w.internalId.toString()) < 0); if (w) { workspace.activeWindow = w; w.setMaximize(true, true); } print('R ' + (w ? w.internalId.toString() : ''))")
fora; sleep 1.5
if recolhido; then
  M2=$((TELA_L / 2))
  dedo arrastar $((M2 + 200)) $((TELA_A - 3)) $((M2 + 200)) $((TELA_A - 25)) 300; sleep 1.2
  confere "soltar antes da metade: o Dock volta a recolher" 'recolhido'
  dedo arrastar $((M2 + 200)) $((TELA_A - 3)) $((M2 + 200)) $((TELA_A - 160)) 300; sleep 1.2
  confere "subir o dedo da borda chama o Dock" '! recolhido'
  sleep 1.5; confere "chamado pelo toque, fica aberto sem hover" '! recolhido'
  dedo toque $M2 300; sleep 1.2
  confere "tocar fora recolhe de novo" 'recolhido'
else echo "  (pulado: o Dock não recolheu com a janela maximizada)"; fi
[[ -n $JID ]] && kwin_js "const w = workspace.windowList().find(w => w.internalId.toString() == '$JID'); if (w) w.closeWindow(); print('R ok')" >/dev/null

fora
restaurar_areas; devolver_janelas
echo; echo "resultado: $ok passaram, $falhou falharam"
