#!/usr/bin/env bash
# Mixer da Central › Som e da ilha › Som com dedo e mouse de verdade: volume e mudo de app tocando
# e da saída; confere no PipeWire e devolve tudo como estava. Usa um tom mudo
# (pw-play --volume 0). Prints em /tmp/testes/mixer-*.png.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
L=$TELA_L; A=$TELA_A; DX=$((L - 1556)); M=$((L / 2))   # a Central é ancorada à direita; a ilha, centrada
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1 ($3)"; falhou=$((falhou+1)); fi; }
app() {  # -> "volume mudo" do tom de teste
  pactl -f json list sink-inputs | python3 -c 'import json,sys
for s in json.load(sys.stdin):
  if s["properties"].get("application.name","").startswith("pw-play"):
    print(int(list(s["volume"].values())[0]["value_percent"].rstrip("%")), s["mute"]); break'; }
vol() { wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print int($2*100+0.5)}'; }
mudo() { wpctl get-volume @DEFAULT_AUDIO_SINK@ | grep -q MUTED && echo True || echo False; }
secao() { qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.estado | cut -d"|" -f1,3; }

ffmpeg -loglevel error -y -f lavfi -i "sine=frequency=440:duration=300" /tmp/tom.wav
setsid -f pw-play --volume 0 /tmp/tom.wav >/dev/null 2>&1; sleep 1
id=$(pactl -f json list sink-inputs | python3 -c 'import json,sys; print(next(s["index"] for s in json.load(sys.stdin) if s["properties"].get("application.name","").startswith("pw-play")))')
pactl set-sink-input-volume "$id" 100%; pactl set-sink-input-mute "$id" 1
v0=$(vol); m0=$(mudo)

# Central › Som: o app aparece embaixo das saídas (trilho 1298–1488 e mudo em 1509, y 236)
pkill -f central.qml; sleep 0.3; ir $((M - 78)) $((A / 2 - 18)); setsid -f central-controle >/dev/null 2>&1; sleep 1.4
dedo toque $((1506 + DX)) 473; sleep 1.2; recorte mixer-central $((1156 + DX)) 0 400 650 >/dev/null
dedo toque $((1509 + DX)) 236; sleep 0.5
confere "Central, dedo: mudo do app desliga" '[[ $(app) == *False ]]' "$(app)"
dedo arrastar $((1300 + DX)) 240 $((1362 + DX)) 240 400; sleep 0.5
r=($(app)); confere "Central, dedo: arrastar o app a 1/3 do trilho = ~50%" '(( r[0] >= 43 && r[0] <= 57 ))' "${r[0]}"
ir $((1509 + DX)) 236; clicar; sleep 0.5; confere "Central, mouse: mudo do app" '[[ $(app) == *True ]]' "$(app)"
pkill -f central.qml; sleep 0.3

# ilha › Som
qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.mostrar abrir 0 som; sleep 1.5
confere "ilha abre no Som" '[[ $(secao) == "true|som" ]]' "$(secao)"
dedo toque $((M - 246)) 63; sleep 0.5   # aba Saídas: a ilha lembra a última aba (o roteiro termina em Entradas)
recorte mixer-ilha $((M - 398)) 0 800 420 >/dev/null

# ilha aberta (px lógicos): trilhos de 729 a 948; saída em y 105, o app embaixo em y 139; mudos em 1010
dedo toque $((M + 232)) 140; sleep 0.5
confere "dedo: mudo do app desliga" '[[ $(app) == *False ]]' "$(app)"
dedo arrastar $((M - 47)) 139 $((M + 60)) 139 400; sleep 0.5
r=($(app)); confere "dedo: arrastar o app até o meio = ~75%" '(( r[0] >= 68 && r[0] <= 82 ))' "${r[0]}"
ir $((M + 162)) 139; clicar; sleep 0.5
r=($(app)); confere "mouse: clicar perto do fim passa de 100% (reforço)" '(( r[0] > 130 ))' "${r[0]}"
recorte mixer-reforco $((M - 398)) 0 800 420 >/dev/null
ir $((M + 232)) 140; clicar; sleep 0.5; confere "mouse: mudo do app" '[[ $(app) == *True ]]' "$(app)"
dedo arrastar $((M - 47)) 105 $((M + 172)) 105 400; sleep 0.5
confere "dedo: volume dos alto-falantes vai a 100%" '(( $(vol) >= 97 ))' "$(vol)"
ir $((M + 232)) 105; clicar; sleep 0.5; confere "mouse: mudo dos alto-falantes" '[[ $(mudo) == True ]]' "$(mudo)"
clicar; sleep 0.5; confere "mouse: tira o mudo" '[[ $(mudo) == False ]]' "$(mudo)"
dedo toque $((M - 150)) 63; sleep 0.6; recorte mixer-entradas $((M - 398)) 0 800 420 >/dev/null
confere "dedo: aba Entradas (ver mixer-entradas.png)" 'true'

# devolve
wpctl set-volume @DEFAULT_AUDIO_SINK@ "${v0}%"; [[ $m0 == True ]] && wpctl set-mute @DEFAULT_AUDIO_SINK@ 1
qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.mostrar alternar 0 "" >/dev/null
pkill -f "pw-play --volume 0 /tmp/tom.wav"; rm -f /tmp/tom.wav
sleep 0.5; sed -i "/application.name:pw-play=/d" ~/.local/state/wireplumber/stream-properties
confere "volume dos alto-falantes devolvido" '[[ $(vol) == $v0 ]]' "$(vol)"
echo "== $ok passaram, $falhou falharam"
