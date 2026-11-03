#!/usr/bin/env bash
# Tela de login do Mac com o SDDM (chama sudo). O Plasma Login Manager 6.8 não aceita tema (só
# papel de parede, relógio e usuário pré-selecionado), então o login passa para o SDDM, que é o
# gerenciador com temas QML do KDE, rodando sobre o KWin (Wayland), como o da sessão.
# - tema redrix-mac em /usr/share/sddm/themes (ícones Phosphor em branco, do 15-icones);
# - o greeter herda a escala da tela, o toque no touchpad e o cursor da sessão;
# - troca o serviço plasmalogin pelo sddm (vale no próximo boot). O Plasma Login Manager continua
#   instalado. Desfazer: bash instalar-login.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo (o script chama sudo)"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
if [[ ${1:-} == desfazer ]]; then
  sudo rm -f /etc/sddm.conf.d/10-redrix.conf
  sudo systemctl disable sddm.service; sudo systemctl enable plasmalogin.service
  echo "login de volta ao Plasma Login Manager (vale no próximo boot)"; exit 0
fi
command -v sddm >/dev/null || sudo pacman -S --needed --noconfirm sddm

TEMA=/usr/share/sddm/themes/redrix-mac
FONTE_ICONES=~/.local/share/icones/phosphor
[[ -d $FONTE_ICONES ]] || { echo "falta o 15-icones (Phosphor)"; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cp -r "$HERE/redrix-mac/." "$TMP/"; mkdir -p "$TMP/icones"
# o Squircle do 14-vidro (QML puro) vai junto: o greeter não enxerga o módulo org.redrix.vidro
cp "$HERE/../14-vidro/Squircle.qml" "$HERE/../14-vidro/Borda.qml" "$TMP/"
for i in fill/user-fill fill/moon-fill bold/arrow-clockwise-bold bold/power-bold bold/arrow-right-bold fill/arrow-fat-line-up-fill bold/wifi-high-bold; do
  sed 's/currentColor/#ffffff/g' "$FONTE_ICONES/$i.svg" > "$TMP/icones/${i#*/}.svg"
done
# o tema leva o próprio papel de parede (o greeter não lê a pasta do usuário)
cp "$HERE/../23-ajustes/papel-de-parede/MacTahoe-Dark/contents/images/3840x2160.jpeg" "$TMP/fundo.jpeg"
sudo rm -rf "$TEMA"; sudo install -d "$TEMA"; sudo cp -r "$TMP/." "$TEMA/"; sudo chmod -R a+rX "$TEMA"

CURSOR=$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme); CURSOR=${CURSOR:-MacTahoe-dark-cursors}
sudo install -d /etc/sddm.conf.d
sudo tee /etc/sddm.conf.d/10-redrix.conf >/dev/null <<CONF
# redrix-visual-mac/29-login
[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell,QML_XHR_ALLOW_FILE_READ=1

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1

[Theme]
Current=redrix-mac
CursorTheme=$CURSOR
CursorSize=24
Font=Inter
CONF

# o greeter roda como o usuário sddm: mesma escala da tela, toque no touchpad e teclado da sessão
# (o que o "Aplicar configurações do Plasma" do módulo do SDDM faria)
H=$(getent passwd sddm | cut -d: -f6); H=${H:-/var/lib/sddm}
sudo install -d -o sddm -g sddm "$H/.config"
for f in kwinoutputconfig.json kcminputrc kxkbrc; do
  [[ -f ~/.config/$f ]] && sudo install -o sddm -g sddm -m 644 ~/.config/$f "$H/.config/$f"
done

if systemctl is-enabled plasmalogin.service >/dev/null 2>&1; then sudo systemctl disable plasmalogin.service; fi
sudo systemctl enable sddm.service
echo "login do Mac instalado (SDDM; vale no próximo boot)"
