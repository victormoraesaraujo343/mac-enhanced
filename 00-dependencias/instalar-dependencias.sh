#!/usr/bin/env bash
# Dependências do visual Mac num Arch/CachyOS com KDE Plasma 6 (o resto do repo não usa sudo).
# Pacotes oficiais com pacman; os do AUR com paru/yay (instale um deles antes).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo (o script chama sudo/paru quando precisa)"; exit 1; }
OFICIAIS=(
  qt6-declarative qt6-shadertools qt6-5compat layer-shell-qt kirigami kirigami-addons libplasma
  plasma5support plasma-workspace kdeplasma-addons kwindowsystem   # QML, layer-shell, Plasma
  cmake extra-cmake-modules ninja                                   # compilar o 14-vidro
  inter-font kvantum                                                # fonte e estilo dos apps
  milou qt6-multimedia qt6-multimedia-gstreamer python-dbus          # Spotlight, câmera da ilha, serviços
  spectacle kcalc plasma-systemmonitor                              # atalhos da Central
  python-pillow python-evdev ydotool                                # 20-testes (mouse/dedo reais)
)
AUR=(
  mactahoe-plasma-theme-git                 # tema MacTahoe: cores, Plasma, ícones, cursor, Kvantum, decoração
  plasma6-applets-panel-colorizer           # barra de cima transparente
  kwin-effect-rounded-corners-git           # cantos arredondados também embaixo (27-janelas/cantos.sh)
  mactahoe-gtk-theme                        # Firefox e apps GTK com a mesma cara (23-ajustes/apps-gtk.sh)
)
sudo pacman -S --needed --noconfirm "${OFICIAIS[@]}"
# CachyOS traz o paru nos repositórios
command -v paru >/dev/null || command -v yay >/dev/null || sudo pacman -S --needed --noconfirm paru || true
AJUDA=$(command -v paru || command -v yay || true)
if [[ -n $AJUDA ]]; then
  "$AJUDA" -S --needed --noconfirm "${AUR[@]}"
else
  echo "instale do AUR (paru ou yay): ${AUR[*]}"
fi
# o PKGBUILD do MacTahoe às vezes falha na parte GTK; se falhar, comente o passo do GTK no
# PKGBUILD (só a parte do KDE é usada aqui) e rode makepkg -si de novo
# mactahoe-gtk-theme: rode num terminal de verdade; sem TERM (ssh sem tty) o instalador dele morre
# no setterm; e o build grava um gnome-theme-switcher em ~/.local/bin e ~/.local/share/applications
# (não serve no KDE: apague os dois depois)
