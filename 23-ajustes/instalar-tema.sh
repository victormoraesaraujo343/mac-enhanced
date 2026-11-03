#!/usr/bin/env bash
# Tema do Mac (MacTahoe escuro), com os mesmos valores do notebook: tema global, cores, ícones,
# cursor, fontes Inter, botões da janela à esquerda, tela de início e papel de parede. Sem sudo.
# Os painéis não mudam aqui (a barra de cima é do 16-barra). Pede 00-dependencias.
set -euo pipefail
PACOTE=com.github.vinceliuice.MacTahoe-Dark
FUNDO=/usr/share/wallpapers/MacTahoe-Dark
[[ -d /usr/share/plasma/look-and-feel/$PACOTE || -d ~/.local/share/plasma/look-and-feel/$PACOTE ]] || { echo "falta o tema MacTahoe (00-dependencias)"; exit 1; }
lookandfeeltool -a "$PACOTE"
plasma-apply-colorscheme MacTahoeDark >/dev/null || true
plasma-apply-desktoptheme MacTahoe-Dark >/dev/null || true
plasma-apply-cursortheme MacTahoe-dark-cursors >/dev/null || true
kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "$PACOTE"
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum-dark
kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 0.85
kwriteconfig6 --file kdeglobals --group Icons --key Theme MacTahoe-dark
kwriteconfig6 --file ksplashrc --group KSplash --key Theme "$PACOTE"
for k in font menuFont toolBarFont; do kwriteconfig6 --file kdeglobals --group General --key $k "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme __aurorae__svg__MacTahoe-Dark
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
plasma-apply-wallpaperimage "$FUNDO" >/dev/null || true
kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$FUNDO"
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
echo "tema MacTahoe aplicado"
