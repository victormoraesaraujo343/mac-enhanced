#!/usr/bin/env bash
# Instala a Ilha como serviço do usuário (sobe junto com a sessão do KDE).
# Uso (sem sudo): bash ~/Documents/Projetos/redrix-visual-mac/11-ilha/instalar-ilha.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
# o serviço aponta para onde este repositório estiver (notebook ou PC)
REPO=$(cd "$HERE/.." && pwd)
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/ilha.service" > ~/.config/systemd/user/ilha.service
sed "s|@REPO@|$REPO|g" "$HERE/eq.service" > ~/.config/systemd/user/redrix-eq.service   # a ilha liga só com música
sed "s|@REPO@|$REPO|g" "$HERE/dados.service" > ~/.config/systemd/user/ilha-dados.service   # downloads e agentes (inotify)
systemctl --user daemon-reload
systemctl --user enable ilha.service ilha-dados.service; systemctl --user restart ilha.service ilha-dados.service
# ⌘⇧Espaço abre/fecha a ilha
mkdir -p ~/.local/share/applications; cp "$HERE/redrix-ilha.desktop" ~/.local/share/applications/
python3 - <<'PY'
import dbus
ga = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
ident = dbus.Array(["redrix-ilha.desktop", "_launch", "Ilha", "Ilha"], signature="s")
ga.doRegister(ident)
seq = dbus.Array([dbus.Struct((dbus.Array([0x10000000 | 0x02000000 | 0x20], signature="i"),), signature="(ai)")], signature="(ai)")
ga.setShortcutKeys(ident, seq, dbus.UInt32(0x2 | 0x4))
PY
systemctl --user --no-pager status ilha.service | head -5
