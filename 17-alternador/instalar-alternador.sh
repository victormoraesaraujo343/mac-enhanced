#!/usr/bin/env bash
# Alternador ⌘Tab no estilo do macOS (sem sudo): layout próprio, um ícone por app,
# Meta+Tab (Command+Tab) e Alt+Tab.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
kpackagetool6 -t KWin/WindowSwitcher -u "$HERE/redrix-mac" 2>/dev/null || kpackagetool6 -t KWin/WindowSwitcher -i "$HERE/redrix-mac"
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName redrix-mac
kwriteconfig6 --file kwinrc --group TabBox --key ApplicationsMode 1       # um por app, como o ⌘Tab
kwriteconfig6 --file kwinrc --group TabBox --key ShowDesktopMode 0
kwriteconfig6 --file kwinrc --group TabBox --key HighlightWindows false   # o Mac não destaca janelas
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "Walk Through Windows" "Alt+Tab	Meta+Tab,Alt+Tab,Percorrer as janelas"
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "Walk Through Windows (Reverse)" "Alt+Shift+Tab	Meta+Shift+Tab,Alt+Shift+Tab,Percorrer as janelas (inverso)"
qdbus6 org.kde.KWin /KWin reconfigure
echo "alternador instalado"
