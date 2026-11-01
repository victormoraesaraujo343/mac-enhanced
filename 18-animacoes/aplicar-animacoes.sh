#!/usr/bin/env bash
# Animações de janela no estilo do macOS (sem sudo), com efeitos que já vêm no KWin:
# - abrir/fechar: a janela cresce/encolhe de 92% com fade (efeito "scale"), rápido;
# - minimizar: "gênio" (Magic Lamp);
# - tela cheia: a janela se expande até a tela (efeito "fullscreen");
# - popups e menus: fade curto (sem deslizar);
# - duração geral 0,85 do padrão do KDE.
set -euo pipefail
k() { kwriteconfig6 --file kwinrc "$@"; }
for p in scale magiclamp fullscreen fadingpopups dialogparent kwin4_effect_shapecorners blur contrast; do k --group Plugins --key ${p}Enabled true; done
for p in kinetic_scale kinetic_fadingpopups kinetic_maximize kinetic_squash fade squash slidingpopups wobblywindows maximize; do k --group Plugins --key ${p}Enabled false; done
k --group Effect-scale --key InScale 0.92
k --group Effect-scale --key InOpacity 0
k --group Effect-scale --key OutScale 0.92
k --group Effect-scale --key OutOpacity 0
kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 0.85
qdbus6 org.kde.KWin /KWin reconfigure
# o reconfigure nem sempre troca efeitos já carregados: carrega/descarrega um a um
E="qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects"
for p in kinetic_scale kinetic_fadingpopups kinetic_maximize kinetic_squash fade squash slidingpopups wobblywindows maximize; do $E.unloadEffect $p >/dev/null 2>&1 || true; done
for p in scale magiclamp fullscreen fadingpopups dialogparent kwin4_effect_shapecorners blur contrast; do $E.loadEffect $p >/dev/null 2>&1 || true; done
echo "animações aplicadas"
