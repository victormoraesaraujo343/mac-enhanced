#!/usr/bin/env bash
# Roteiro do indicador de volume/brilho: teclas de verdade (volume, brilho) e o caminho DBus.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
# brilho médio da faixa onde a cápsula aparece (abaixo da barra, à direita): ela é escura e opaca
faixa() { recorte hud-faixa 1270 34 280 52 >/dev/null; python3 -c "
from PIL import Image, ImageStat; print(int(sum(ImageStat.Stat(Image.open('/tmp/testes/hud-faixa.png').convert('RGB')).mean)))"; }
sleep 2; vazio=$(faixa)
v0=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print $2}')
ydotool key 115:1 115:0; sleep 0.5; com=$(faixa)
confere "tecla de volume mostra o indicador ($vazio -> $com)" '[[ $(( vazio - com )) -gt 25 || $(( com - vazio )) -gt 25 ]]'
recorte hud-volume 1056 0 500 110 >/dev/null
sleep 2.2; depois=$(faixa)
confere "some sozinho ($depois)" '[[ $(( depois - vazio )) -lt 15 && $(( vazio - depois )) -lt 15 ]]'
wpctl set-volume @DEFAULT_AUDIO_SINK@ "$v0"
confere "Plasma com o popup dele desligado" '[[ $(kreadconfig6 --file plasmarc --group OSD --key Enabled) == false ]]'
confere "serviços ativos" 'systemctl --user is-active -q hud hud-ouvinte'
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
