#!/usr/bin/env bash
# Spotlight (⌘Espaço e Alt+Espaço) residente (sem sudo). Ele usa a mesma busca do KRunner, então o
# KRunner deixa de ficar residente (eram duas cópias dos mesmos plugins, ~200 MB a mais); os plugins
# pesados ou sem uso aqui ficam desligados (vale para os dois). Desfazer: bash instalar-spotlight.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
if [[ ${1:-} == desfazer ]]; then
  systemctl --user disable --now spotlight.service || true
  systemctl --user unmask plasma-krunner.service; systemctl --user start plasma-krunner.service
  echo "KRunner de volta (refaça o ⌘Espaço dele nas Configurações, se quiser)"; exit 0
fi
# AppStream (busca de lojas) sozinho levava a busca de ~140 MB para ~490 MB
for p in krunner_appstream krunner_dictionary krunner_spellcheck krunner_katesessions krunner_konsoleprofiles \
         krunner_plasma-desktop krunner_charrunner krunner_colors helprunner krunner_keys krunner_sessions; do
  kwriteconfig6 --file krunnerrc --group Plugins --key "${p}Enabled" false
done
mkdir -p ~/.local/bin ~/.local/share/applications ~/.config/systemd/user
ln -sf "$HERE/spotlight" ~/.local/bin/spotlight
sed "s|@SPOTLIGHT@|$HOME/.local/bin/spotlight|" "$HERE/spotlight.desktop" > ~/.local/share/applications/redrix-spotlight.desktop
sed "s|@REPO@|$REPO|g" "$HERE/spotlight.service" > ~/.config/systemd/user/spotlight.service
systemctl --user daemon-reload
# com a sessão (32-sessao) o Spotlight roda dentro dela: o serviço separado fica desligado
if [[ -f ~/.config/systemd/user/redrix-sessao.service ]]; then systemctl --user restart redrix-sessao.service
else systemctl --user enable spotlight.service; systemctl --user restart spotlight.service; fi
python3 - <<'PY'
import dbus
ga = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
def atalho(comp, acao, nome, teclas):
    ident = dbus.Array([comp, acao, nome, nome], signature="s")
    ga.doRegister(ident)
    seq = dbus.Array([dbus.Struct((dbus.Array([k], signature="i"),), signature="(ai)") for k in teclas], signature="(ai)")
    ga.setShortcutKeys(ident, seq, dbus.UInt32(0x2 | 0x4))
META, ALT, ESPACO = 0x10000000, 0x08000000, 0x20
atalho("org.kde.krunner.desktop", "_launch", "KRunner", [])                         # sai dos atalhos
atalho("redrix-spotlight.desktop", "_launch", "Spotlight", [META | ESPACO, ALT | ESPACO])
PY
systemctl --user mask --now plasma-krunner.service >/dev/null 2>&1 || true
echo "Spotlight: ⌘Espaço e Alt+Espaço (spotlight.service)"
