#!/usr/bin/env bash
# Instala a janela Apps (sem sudo): comando apps-mac e o atalho no menu.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.local/bin ~/.local/share/applications
ln -sf "$HERE/apps-mac" ~/.local/bin/apps-mac
sed "s|^Exec=.*|Exec=$HOME/.local/bin/apps-mac|" "$HERE/apps-mac.desktop" > ~/.local/share/applications/apps-mac.desktop
install -Dm644 "$HERE/apps-mac.svg" ~/.local/share/icons/hicolor/scalable/apps/apps-mac.svg
update-desktop-database ~/.local/share/applications 2>/dev/null || true
# residente: abre na hora (o processo fica carregado e só mostra/esconde a janela)
REPO=$(cd "$HERE/.." && pwd); mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/apps.service" > ~/.config/systemd/user/apps.service
systemctl --user daemon-reload
# com a sessão (32-sessao) o Apps roda dentro dela: o serviço separado fica desligado
if [[ -f ~/.config/systemd/user/redrix-sessao.service ]]; then systemctl --user restart redrix-sessao.service
else systemctl --user enable apps.service; systemctl --user restart apps.service; fi
# Super sozinha abre/fecha o Apps: no Chromebook o keyd transforma o toque na Pesquisa em F19
# (maquina-chromebook-redrix/02-teclado-keyd), ligado aqui ao Apps; em teclado comum, F19 também
# serve (F13 não: o xkb a traduz para "Tools"). Com o keyd, o "Meta sozinha" do KWin fica desligado para
# não haver dois caminhos; sem ele (teclado de PC), é esse "Meta sozinha" que chama o Apps.
if systemctl is-active -q keyd 2>/dev/null; then
  kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta ""
else
  kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta "org.redrix.Apps,/Hud,org.redrix.Hud,alternar"
fi
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
python3 - <<'PY'
import dbus
ga = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
ident = dbus.Array(["apps-mac.desktop", "_launch", "Apps", "Apps"], signature="s")
ga.doRegister(ident)
seq = dbus.Array([dbus.Struct((dbus.Array([0x01000042], signature="i"),), signature="(ai)")], signature="(ai)")  # F19
ga.setShortcutKeys(ident, seq, dbus.UInt32(0x2 | 0x4))
PY
echo "Apps instalado: ~/.local/bin/apps-mac (residente: apps.service)"
