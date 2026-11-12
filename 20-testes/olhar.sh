#!/usr/bin/env bash
# Roteiro da Visualização Rápida: no Dolphin, selecionar e apertar Espaço (tecla de verdade).
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
estado() { qdbus6 org.redrix.Olhar /Hud org.redrix.Hud.estado 2>/dev/null; }
aberto() { pgrep -f "22-finder/olhar.qml" >/dev/null; }
espera_estado() { local i; for i in $(seq 25); do [[ $(estado) == $1* ]] && return 0; sleep 0.2; done; return 1; }
# arquivos de teste (nada pessoal)
mkdir -p /tmp/ql; echo "Olá, Quick Look" > /tmp/ql/a-nota.txt
python3 -c "
from PIL import Image, ImageDraw
im=Image.new('RGB',(800,500),(30,90,200)); ImageDraw.Draw(im).ellipse((250,100,550,400),fill=(255,200,0)); im.save('/tmp/ql/b-foto.png')
pg=[Image.new('RGB',(600,800),'white') for _ in range(3)]
[ImageDraw.Draw(p).text((40,40),'Pagina %d'%(i+1),fill='black') for i,p in enumerate(pg)]
pg[0].save('/tmp/ql/c-teste.pdf',save_all=True,append_images=pg[1:])"
pkill -x dolphin; pkill -f olhar.qml; sleep 0.5
setsid -f dolphin --new-window /tmp/ql >/dev/null 2>&1; sleep 3
js_win='const w = workspace.windowList().find(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow); w.setMaximize(false,false); w.frameGeometry = {x:300,y:150,width:900,height:600}; workspace.activeWindow = w;'
echo "$js_win" > /tmp/x.js; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/x.js x$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 1
# ícones em grade: a-nota, b-foto, c-teste na primeira linha da área de arquivos
ir 690 280; clicar; sleep 0.4      # seleciona a 2ª (b-foto)
recorte dolphin-ql 300 150 900 600 >/dev/null
tecla 57:1 57:0; confere "Espaço abre a prévia da imagem" 'espera_estado imagem'
sleep 0.6; recorte olhar-imagem 0 0 $TELA_L $TELA_A >/dev/null
[[ $(janela_ativa) == org.qt-project.qml6 ]] && tecla 57:1 57:0; sleep 0.8
confere "Espaço de novo fecha" '! aberto'
setsid -f ~/.local/bin/olhar /tmp/ql/c-teste.pdf /tmp/ql/a-nota.txt >/dev/null 2>&1
confere "PDF abre (todas as páginas)" 'espera_estado pdf'; sleep 0.8; recorte olhar-pdf 0 0 $TELA_L $TELA_A >/dev/null
[[ $(janela_ativa) == org.qt-project.qml6 ]] && tecla 106:1 106:0
confere "→ passa para o próximo item (texto)" 'espera_estado texto'; recorte olhar-texto 0 0 $TELA_L $TELA_A >/dev/null
[[ $(janela_ativa) == org.qt-project.qml6 ]] && tecla 1:1 1:0; sleep 0.8
confere "Esc fecha" '! aberto'
pkill -x dolphin; pkill -f olhar.qml
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
