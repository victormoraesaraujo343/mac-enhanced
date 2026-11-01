#!/usr/bin/env bash
# Roteiro do Dolphin como Finder: atalhos do Finder com teclas de verdade, em arquivos de teste.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
titulos() { echo 'for (const w of workspace.windowList()) if (w.resourceClass=="org.kde.dolphin") print("D " + w.caption);' > /tmp/d.js; local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/d.js d$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 0.3; journalctl --user -n 20 -o cat | grep "^D \|js: D " | tr '\n' '|'; }
# na casa (o /tmp fica na memória e não tem Lixeira: o Dolphin ofereceria apagar de vez)
Q=~/.cache/redrix-teste-finder; mkdir -p $Q; python3 -c "
from PIL import Image; Image.new('RGB',(80,60),(30,90,200)).save('$Q/b-foto.png')"; echo nota > $Q/a-nota.txt
pkill -x dolphin; pkill -x systemsettings; sleep 0.5
setsid -f dolphin --new-window $Q >/dev/null 2>&1; sleep 3
echo 'const w = workspace.windowList().find(w => w.resourceClass == "org.kde.dolphin" && w.normalWindow); w.setMaximize(false,false); w.frameGeometry = {x:300,y:150,width:900,height:600}; workspace.activeWindow = w;' > /tmp/x.js
id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/x.js x$RANDOM); qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run; sleep 1
sel() { ir 690 280; clicar; sleep 0.4; }   # b-foto (2º ícone)

sel; tecla 125:1 23:1 23:0 125:0; sleep 1.5
confere "⌘I abre Obter Informações (Propriedades)" '[[ $(titulos) == *b-foto* ]] && ! pgrep -x systemsettings >/dev/null'
[[ $(janela_ativa) == org.kde.dolphin ]] && tecla 1:1 1:0; sleep 0.6; pkill -x systemsettings
sel; tecla 125:1 14:1 14:0 125:0; sleep 1.5
confere "⌘⌫ manda para a Lixeira" '[[ ! -e $Q/b-foto.png && -e ~/.local/share/Trash/files/b-foto.png ]]'
[[ $(janela_ativa) == org.kde.dolphin ]] && [[ $(titulos) == *Excluir* ]] && tecla 1:1 1:0   # nunca confirma exclusão
[[ -e ~/.local/share/Trash/files/b-foto.png ]] && kioclient move trash:/b-foto.png $Q/b-foto.png >/dev/null 2>&1; sleep 1
confere "(arquivo de teste devolvido da Lixeira)" '[[ -e $Q/b-foto.png ]]'
tecla 125:1 103:1 103:0 125:0; sleep 1.2
confere "⌘↑ vai para a pasta de cima" '[[ $(titulos) == *"D .cache"* ]]'
pkill -x dolphin; rm -rf "$Q"
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
