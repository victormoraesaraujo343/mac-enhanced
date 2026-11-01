#!/usr/bin/env bash
# Configurações do Sistema mais perto dos Ajustes do macOS 27 (sem sudo):
# - "Tema" da página inicial = Tom claro / Tom escuro / Automático do Mac: aponta os temas
#   globais claro e escuro do KDE para o MacTahoe (antes oferecia Breeze, e um clique ali
#   desmontava o visual inteiro).
set -euo pipefail
kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel com.github.vinceliuice.MacTahoe-Light
kwriteconfig6 --file kdeglobals --group KDE --key DefaultDarkLookAndFeel com.github.vinceliuice.MacTahoe-Dark
echo ok
