#!/usr/bin/env bash
# Atalhos de janela do Mac e folhas (sem sudo).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
python3 "$HERE/atalhos-livres.py"
kpackagetool6 --type KWin/Script -u "$HERE/redrix-janelas" 2>/dev/null || kpackagetool6 --type KWin/Script -i "$HERE/redrix-janelas"
kwriteconfig6 --file kwinrc --group Plugins --key redrix-janelasEnabled true
# scripts do tema pearOS que fazem o oposto do Mac: maximizar criava área nova e tirava a barra
# de título (no Mac, só a Tela Cheia ganha um Space; Preencher mantém a janela e a barra)
kwriteconfig6 --file kwinrc --group Plugins --key macsimize6Enabled false
kwriteconfig6 --file kwinrc --group Plugins --key truely-maximizedEnabled false
"$HERE/cantos.sh"
qdbus6 org.kde.KWin /KWin reconfigure
# o reconfigure não recarrega um script que já está rodando: sem isto o KWin segue com o código antigo
# (o botão verde ficava sem menu depois de os botões irem para a direita)
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript redrix-janelas >/dev/null 2>&1 || true
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1 || true
REPO=$(cd "$HERE/.." && pwd); mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/menu-verde.service" > ~/.config/systemd/user/menu-verde.service
systemctl --user daemon-reload
# com a sessão (32-sessao) o menu verde roda dentro dela: o serviço separado fica desligado
[[ -f ~/.config/systemd/user/redrix-sessao.service ]] || systemctl --user enable --now menu-verde.service
echo "atalhos: ⌘W ⌘Q ⌘M ⌘H ⌥⌘H; Mission Control: Ctrl+↑"
