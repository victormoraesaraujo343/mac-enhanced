#!/usr/bin/env bash
# Repouso leve (#45) e tempos de tela do PowerDevil (#46), para computador com monitor externo:
#  - no tempo em que a tela apagava (10 min por padrão), ela fica preta com o brilho em 0 e volta na
#    hora ao mexer (repouso.qml, dentro da sessão); o monitor só desliga de verdade 20 min depois
#  - sem o "escurecer" antes de apagar: o Mac de mesa não escurece monitor externo, e no PowerDevil
#    6.8 o escurecimento às vezes não volta depois que a tela apaga (brilho preso em 30%, #46)
# Notebook (tela interna com luz de fundo): não muda nada; a tela interna acorda na hora.
# Perfil da máquina: REPOUSO=auto|sim|nao em ~/.config/macos-enhanced/maquina.conf (auto = sim só
# sem tela interna). Desfazer: bash instalar-repouso.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
PERFIL=~/.config/macos-enhanced/maquina.conf
MODO=$(sed -n 's/^REPOUSO=//p' "$PERFIL" 2>/dev/null | tail -1)
MODO=${MODO:-auto}
[[ ${1:-} == desfazer ]] && MODO=nao
if [[ $MODO == auto ]]; then
  if compgen -G "/sys/class/backlight/*" >/dev/null; then MODO=nao; else MODO=sim; fi
fi
RESPIRO=1200   # segundos de repouso leve antes de desligar o monitor

kr() { kreadconfig6 --file powerdevilrc --group "$1" --group "$2" --key "$3"; }
kw() { kwriteconfig6 --file powerdevilrc --group "$1" --group "$2" --key "$3" "$4"; }
kd() { kwriteconfig6 --file powerdevilrc --group "$1" --group "$2" --key "$3" --delete; }

for P in AC Battery LowBattery; do
  CMD=$(kr "$P" RunScript IdleTimeoutCommand)
  NOSSO=false; [[ $CMD == *34-repouso/repouso.sh* ]] && NOSSO=true
  if [[ $MODO == nao ]]; then
    $NOSSO || continue
    # volta a apagar a tela no tempo em que entrava o repouso
    kw "$P" Display TurnOffDisplayIdleTimeoutSec "$(kr "$P" RunScript RunScriptIdleTimeoutSec)"
    kd "$P" RunScript IdleTimeoutCommand; kd "$P" RunScript RunScriptIdleTimeoutSec
    kd "$P" Display DimDisplayWhenIdle
    continue
  fi
  if [[ -n $CMD ]] && ! $NOSSO; then echo "  $P: já há um comando ao ficar parado ($CMD); repouso não instalado nele"; continue; fi
  # quem desligou o apagar da tela não tem demora para acordar
  [[ $(kr "$P" Display TurnOffDisplayWhenIdle) == false ]] && continue
  if ! $NOSSO; then
    T=$(kr "$P" Display TurnOffDisplayIdleTimeoutSec); [[ $T =~ ^[0-9]+$ ]] || T=600
    kw "$P" RunScript RunScriptIdleTimeoutSec "$T"
    kw "$P" Display TurnOffDisplayIdleTimeoutSec $((T + RESPIRO))
  fi
  kw "$P" RunScript IdleTimeoutCommand "bash $HERE/repouso.sh"
  kw "$P" Display TurnOffDisplayWhenIdle true
  kw "$P" Display DimDisplayWhenIdle false
done
qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement org.kde.Solid.PowerManagement.refreshStatus >/dev/null 2>&1 || true
# brilho que tenha ficado em 0 por um repouso interrompido
bash "$HERE/repouso.sh" acordar
if [[ $MODO == sim ]]; then
  echo "repouso leve: tela preta aos $(( $(kr AC RunScript RunScriptIdleTimeoutSec) / 60 )) min, monitor desliga aos $(( $(kr AC Display TurnOffDisplayIdleTimeoutSec) / 60 )) min"
else
  echo "repouso leve: desligado (a tela apaga direto)"
fi
