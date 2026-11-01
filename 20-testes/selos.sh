#!/usr/bin/env bash
# Roteiro dos selos do Dock: um app anuncia contador/progresso (LauncherEntry) e o Dock mostra.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
emitir() { gdbus emit --session --object-path /com/canonical/unity/launcherentry/9 --signal com.canonical.Unity.LauncherEntry.Update "application://$1" "$2" >/dev/null; sleep 0.8; }
estado() { qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado; }
emitir org.kde.konsole.desktop "{'count': <int64 7>, 'count-visible': <true>}"
confere "contador chega ao Dock" '[[ $(estado) == *"\"org.kde.konsole.desktop\":{\"n\":7"* ]]'
ir 700 500; recorte selo 250 900 1056 137 >/dev/null
emitir org.kde.konsole.desktop "{'count': <int64 120>, 'count-visible': <true>}"
confere "contador grande" '[[ $(estado) == *"\"n\":120"* ]]'
emitir org.kde.konsole.desktop "{'count-visible': <false>}"
confere "selo some quando o app esconde" '[[ $(estado) == *"\"org.kde.konsole.desktop\":{\"n\":0"* ]]'
emitir firefox.desktop "{'progress': <0.4>, 'progress-visible': <true>}"
confere "progresso chega" '[[ $(estado) == *"\"p\":0.4"* ]]'
emitir firefox.desktop "{'progress-visible': <false>}"
confere "progresso some" '[[ $(estado) == *"\"firefox.desktop\":{\"n\":0,\"p\":-1}"* ]]'
echo; echo "resultado: $ok passaram, $falhou falharam"
