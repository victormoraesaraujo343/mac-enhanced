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
# Super sozinha abre/fecha o Apps. No Chromebook o keyd transforma o toque na Pesquisa em F19
# (maquina-chromebook-redrix/02-teclado-keyd), ligado aqui ao Apps; em teclado comum, F19 também
# serve (F13 não: o xkb a traduz para "Tools"). Sem o keyd (teclado de PC), a própria Super sozinha
# entra no mesmo atalho global. #5: no Plasma 6 a Super sozinha é um atalho global (kglobalaccel) e o
# "Meta sozinha" do kwinrc não é mais lido; ela vinha ligada ao lançador do Plasma, que o tema tira,
# então ia para ninguém. O lançador do Plasma fica só com Alt+F1.
kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta ""
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
COM_KEYD=0; systemctl is-active -q keyd 2>/dev/null && COM_KEYD=1
COM_KEYD=$COM_KEYD python3 - <<'PY'
import os, dbus
ga = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
k = lambda c: dbus.Struct((dbus.Array([c], signature="i"),), signature="(ai)")
apps = dbus.Array(["apps-mac.desktop", "_launch", "Apps", "Apps"], signature="s")
ga.doRegister(apps)
teclas = [k(0x01000042)]                                  # F19
if os.environ.get("COM_KEYD") != "1":
    teclas.append(k(0x01000022))                          # Super sozinha
ga.setShortcutKeys(apps, dbus.Array(teclas, signature="(ai)"), dbus.UInt32(0x2 | 0x4))
lancador = dbus.Array(["plasmashell", "activate application launcher", "plasmashell", "Activate Application Launcher"], signature="s")
ga.setShortcutKeys(lancador, dbus.Array([k(0x08000000 | 0x01000030)], signature="(ai)"), dbus.UInt32(0x2 | 0x4))   # Alt+F1
PY
echo "Apps instalado: ~/.local/bin/apps-mac (residente: apps.service)"
