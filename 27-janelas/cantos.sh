#!/usr/bin/env bash
# Cantos das janelas iguais aos do Mac nos quatro lados (sem sudo).
# - A decoração MacTahoe (Aurorae) só arredonda o topo; o efeito "Rounded Corners" do KWin
#   (pacote kwin-effect-rounded-corners-git) recorta a janela inteira: 20 pt em squircle (o canto
#   contínuo da Apple; 0,55 é a curva padrão do efeito), sem os contornos próprios do efeito. Sem
#   bordas, o Aurorae desenha o topo reto, então os quatro cantos saem do efeito e ficam iguais.
# - Decoração "Sem bordas": com a borda fina de baixo, o conteúdo terminava reto 3 px acima e só a
#   borda arredondava (um retângulo dentro da moldura redonda); sem ela, o conteúdo é recortado.
# - Kvantum: os apps Qt pediam desfoque atrás da janela inteira, e o desfoque do KWin é retangular
#   (o Aurorae não informa o raio), então vazava nos cantos de baixo. A cópia de usuário do tema
#   (MacTahoeDark#, o jeito do Kvantum de ajustar um tema) deixa as janelas opacas e não desfoca
#   as que já são translúcidas por conta própria (o Konsole); menus e popups continuam com desfoque.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
[[ -f /usr/lib/qt6/plugins/kwin/effects/plugins/kwin4_effect_shapecorners.so ]] || { echo "falta kwin-effect-rounded-corners-git (00-dependencias)"; exit 1; }
k() { kwriteconfig6 --file kwinrc --group Round-Corners --key "$1" "$2"; }
k Size 20; k InactiveCornerRadius 20; k UseSquircleShape true; k Squircleness 0.55
for p in "" Inactive; do k ${p}OutlineThickness 0; k ${p}SecondOutlineThickness 0; k ${p}OuterOutlineThickness 0; done
# sombra do próprio efeito, que segue o raio (a do Aurorae é reta embaixo e passava sob o canto)
k UseNativeDecorationShadows false; k ActiveShadowUseCustom true; k InactiveShadowUseCustom true
kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize None
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto false

ORIG=/usr/share/Kvantum/MacTahoe; COPIA=~/.config/Kvantum/MacTahoeDark#
if [[ -f $ORIG/MacTahoeDark.kvconfig ]]; then
  mkdir -p "$COPIA"
  cp "$ORIG/MacTahoeDark.svg" "$COPIA/MacTahoeDark#.svg"
  sed -e 's/^translucent_windows=true/translucent_windows=false/' -e 's/^blur_translucent=true/blur_translucent=false/' "$ORIG/MacTahoeDark.kvconfig" > "$COPIA/MacTahoeDark#.kvconfig"
  kwriteconfig6 --file ~/.config/Kvantum/kvantum.kvconfig --group General --key theme 'MacTahoeDark#'
fi

qdbus6 org.kde.KWin /KWin reconfigure
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect kwin4_effect_shapecorners >/dev/null 2>&1 || true
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect kwin4_effect_shapecorners >/dev/null 2>&1 || true
echo "cantos de 20 pt nos quatro lados (reabra os apps Qt para o Kvantum valer)"
