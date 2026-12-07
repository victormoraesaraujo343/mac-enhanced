#!/usr/bin/env bash
# Dependências do visual Mac num Arch/CachyOS com KDE Plasma 6 (o resto do repo não usa sudo).
# Pacotes oficiais com pacman; os do AUR com paru/yay (instale um deles antes).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo (o script chama sudo/paru quando precisa)"; exit 1; }
AQUI=$(cd "$(dirname "$0")" && pwd)
# antes de instalar qualquer pacote: o ponto de restauração original, com a foto do sistema inteiro
# se houver snapper (btrfs) ou Timeshift. Sem foto do sistema, pergunta se segue mesmo assim.
JA_HAVIA=$(ls -d ~/.local/share/macos-enhanced/pontos/*-original 2>/dev/null || true)
bash "$AQUI/ponto-de-restauracao.sh" primeiro --sistema
if [[ -z $JA_HAVIA ]] && grep -q '^nenhuma' ~/.local/share/macos-enhanced/pontos/*-original/sistema.txt 2>/dev/null && [[ -t 0 ]]; then
  echo "Aviso: sem snapper nem Timeshift, o ponto guarda o KDE e a lista de pacotes, mas não o sistema inteiro."
  read -r -p "Seguir mesmo assim? [s/N] " r; [[ $r == [sS]* ]] || { echo "parei. Instale o snapper ou o Timeshift e rode de novo."; exit 1; }
fi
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
  plasma6-applets-panel-colorizer           # barra de cima transparente
  kwin-effect-rounded-corners-git           # cantos arredondados também embaixo (27-janelas/cantos.sh)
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
# MacTahoe: dois pacotes do AUR com ajustes em aur/*.patch. O do Plasma (cores, Plasma, ícones, cursor,
# Kvantum, decoração) sai sem a parte GTK, que falha dentro do makepkg e conflita com o pacote GTK; o
# GTK (Firefox e apps GTK, 23-ajustes/apps-gtk.sh) instala os atalhos dentro do pacote, e não no sistema.
for p in mactahoe-plasma-theme-git mactahoe-gtk-theme; do
  pacman -Q "$p" >/dev/null 2>&1 && continue
  D=~/.cache/redrix-aur/$p
  [[ -d $D ]] || git clone -q "https://aur.archlinux.org/$p.git" "$D"
  git -C "$D" checkout -q -- PKGBUILD
  git -C "$D" apply "$AQUI/aur/$p.patch"
  (cd "$D" && TERM=${TERM:-xterm} makepkg -si --needed --noconfirm)
done
echo "dependências prontas"
