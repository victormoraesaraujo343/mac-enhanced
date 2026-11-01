#!/usr/bin/env bash
# Sons do sistema (sem sudo): tema de som "redrix" com sons sintetizados por gerar-sons.py
# (início em Fá♯ maior, ping de vidro, pop do volume), herdando do Ocean o que não tiver.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
D=~/.local/share/sounds/redrix
mkdir -p "$D/stereo"
python3 "$HERE/gerar-sons.py" "$D/stereo"
cat > "$D/index.theme" <<TEMA
[Sound Theme]
Name=Redrix
Comment=Sons do Redrix (sintetizados, no espírito do Mac)
Inherits=ocean,freedesktop
Directories=stereo

[stereo]
OutputProfile=stereo
TEMA
# --notify: o KDE avisa o módulo do GTK, que passa o tema também para os apps GTK (Firefox etc.)
kwriteconfig6 --notify --file kdeglobals --group Sounds --key Theme redrix
# apps GTK: o módulo do KDE não repassa o tema de som; vai direto
for f in ~/.config/gtk-3.0/settings.ini ~/.config/gtk-4.0/settings.ini; do
  [[ -f $f ]] && sed -i 's/^gtk-sound-theme-name=.*/gtk-sound-theme-name=redrix/' "$f"
done
gsettings set org.gnome.desktop.sound theme-name redrix 2>/dev/null || true
# som ao entrar na sessão (o "chime"), pelo evento de login do Plasma
kwriteconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Action Sound
kwriteconfig6 --file plasma_workspace.notifyrc --group Event/startkde --key Sound "$D/stereo/desktop-login.oga"
# retorno sonoro ao mudar o volume (o "pop" do Mac)
kwriteconfig6 --file plasmaparc --group General --key AudioFeedback true
echo "sons: tema redrix ($D)"
