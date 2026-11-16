#!/usr/bin/env bash
# Repouso leve (#45): antes de desligar a tela de verdade, ela fica preta com o brilho em 0, sem
# desligar o monitor. Monitor externo que dorme fundo leva segundos para voltar (o monitor leva ~6 s);
# assim, ao mexer, volta na hora. O desligamento de verdade fica para depois (PowerDevil).
#   repouso.sh          -> o PowerDevil chama depois do tempo parado: entra no repouso, se nada pede a tela acesa
#   repouso.sh baixar   -> guarda o brilho de cada tela e põe em 0 (a peça chama ao terminar de escurecer)
#   repouso.sh acordar  -> devolve o brilho guardado (a peça chama ao mexer, e ao iniciar, se ficou em 0)
set -u
B=org.kde.ScreenBrightness
EST=${XDG_STATE_HOME:-$HOME/.local/state}/macos-enhanced/repouso-brilho
qb() { qdbus6 "$B" "$@" 2>/dev/null; }
# um de cada vez: um "acordar" nunca passa na frente de um "baixar" que ainda não terminou
mkdir -p "${EST%/*}"; exec 9>"$EST.lock"; flock 9

case "${1:-}" in
  baixar)
    [[ -s $EST ]] && exit 0   # já baixado: não troca o brilho guardado por 0
    : > "$EST.tmp"
    for d in $(qb /org/kde/ScreenBrightness org.kde.ScreenBrightness.DisplaysDBusNames); do
      v=$(qb "/org/kde/ScreenBrightness/$d" org.kde.ScreenBrightness.Display.Brightness)
      [[ $v =~ ^[0-9]+$ ]] && echo "$d $v" >> "$EST.tmp"
    done
    mv "$EST.tmp" "$EST"
    # 1 = sem o indicador de brilho na tela
    while read -r d _; do qb "/org/kde/ScreenBrightness/$d" org.kde.ScreenBrightness.Display.SetBrightness 0 1; done < "$EST"
    ;;
  acordar)
    [[ -s $EST ]] || exit 0
    while read -r d v; do qb "/org/kde/ScreenBrightness/$d" org.kde.ScreenBrightness.Display.SetBrightness "$v" 1; done < "$EST"
    rm -f "$EST"
    ;;
  "")
    busctl --user status org.redrix.Repouso >/dev/null 2>&1 || exit 0
    # tela bloqueada: o bloqueio fica por cima e a peça não veria o mouse
    [[ $(qdbus6 org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver.GetActive 2>/dev/null) == true ]] && exit 0
    # algum app pede a tela acesa (vídeo, apresentação): política 4 do PowerDevil = mudar a tela
    busctl --user --json=short get-property org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/PolicyAgent \
      org.kde.Solid.PowerManagement.PolicyAgent ActiveInhibitions 2>/dev/null |
      python3 -c 'import json,sys; d=json.load(sys.stdin)["data"]; sys.exit(0 if any(i[4] & 4 or i[0] == "idle" for i in d) else 1)' && exit 0
    qdbus6 org.redrix.Repouso /Hud org.redrix.Hud.mostrar entrar 0 "" >/dev/null
    ;;
esac
