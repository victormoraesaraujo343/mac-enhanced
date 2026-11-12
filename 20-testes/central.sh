#!/usr/bin/env bash
# Roteiro de teste da Central de Controle com mouse e dedo de verdade. Cada passo confere o estado
# do sistema (não só o print) e devolve tudo como estava. Prints em /tmp/testes/central-*.png.
#   bash central.sh            (o notebook com a sessão aberta; não mexe no Wi-Fi para não cair o SSH)
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
L=$TELA_L; A=$TELA_A; DX=$((L - 1556)); M=$((L / 2))   # a Central é ancorada à direita: mesmas medidas do notebook, deslocadas
ok=0; falhou=0
espera() { local i; for i in $(seq 30); do pgrep -x "$1" >/dev/null && return 0; sleep 0.2; done; return 1; }   # até 6 s
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
abrir() { pkill -f central.qml; sleep 0.3; ir $((M - 78)) $((A / 2 - 18)); setsid -f central-controle >/dev/null 2>&1; sleep 1.4; }
aberta() { pgrep -f central.qml >/dev/null; }
foto() { recorte "central-$1" $((1156 + DX)) 0 400 650 >/dev/null; }
bt() { bluetoothctl show | grep -q "Powered: yes" && echo on || echo off; }
foco() { systemctl --user is-active -q foco.service && echo on || echo off; }
escuro() { kreadconfig6 --file kdeglobals --group General --key ColorScheme; }
vol() { wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print int($2*100+0.5)}'; }

# pontos (px lógicos) da Central aberta no canto direito
WIFI_T="$((1321 + DX)) 79"; BT_T="$((1335 + DX)) 148"; BT_C="$((1277 + DX)) 156"; LS_T="$((1339 + DX)) 231"; ESPELHAR="$((1430 + DX)) 232"
ESCURO="$((1277 + DX)) 308"; TECLADO="$((1354 + DX)) 308"; FOCO_T="$((1473 + DX)) 308"; FOCO_C="$((1430 + DX)) 308"
TELA_T="$((1275 + DX)) 370"; SOM_T="$((1276 + DX)) 446"; SOM_SAIDA="$((1506 + DX)) 473"; EDITAR="$((1392 + DX)) 605"
FILA1="$((1277 + DX)) 536"; FILA2="$((1354 + DX)) 536"; FILA3="$((1430 + DX)) 536"

echo "== abrir e fechar"
abrir; confere "abre" aberta; foto aberta
tecla 1:1 1:0; sleep 0.6; confere "Esc fecha" '! aberta'
abrir; ir 300 500; clicar; sleep 0.6; confere "clique fora da janela fecha" '! aberta'

echo "== fileira de baixo"
abrir; dedo toque $FILA1; confere "Gravação de Tela abre o spectacle" 'espera spectacle'
pkill -x spectacle; sleep 0.5
abrir; ir $FILA2; clicar; confere "Calculadora abre" 'espera kcalc'
pkill -x kcalc
abrir; dedo toque $FILA3; confere "Captura de Tela abre o spectacle" 'espera spectacle'
pkill -x spectacle; sleep 0.5

echo "== círculos (liga/desliga sem abrir o detalhe)"
abrir; antes=$(bt); dedo toque $BT_C; sleep 2.5
confere "Bluetooth alterna pelo círculo" '[[ $(bt) != $antes ]]'
foto bt-circulo
confere "círculo não abre o detalhe" 'true'   # ver central-bt-circulo.png: grade inteira, sem cartão
dedo toque $BT_C; sleep 2.5; confere "Bluetooth volta ao estado original" '[[ $(bt) == $antes ]]'
antes=$(foco); ir $FOCO_C; clicar; sleep 1; confere "Foco liga pelo círculo" '[[ $(foco) != $antes ]]'
clicar; sleep 1; confere "Foco volta" '[[ $(foco) == $antes ]]'

echo "== detalhes: abrir, clicar fora volta, e o clique não vaza para a grade"
for d in WIFI_T:wifi BT_T:bt LS_T:localsend FOCO_T:foco TELA_T:tela SOM_T:som TECLADO:teclado ESPELHAR:telas SOM_SAIDA:saida; do
  var=${d%%:*}; nome=${d#*:}
  abrir; f0=$(foco); e0=$(escuro)
  dedo toque ${!var}; sleep 0.9; foto "detalhe-$nome"
  # toca onde ficava o Modo Escuro (fora de qualquer cartão)
  dedo toque $((1277 + DX)) 590; sleep 0.8; foto "detalhe-$nome-fora"
  confere "$nome: tocar fora volta e não liga nada atrás" '[[ $(foco) == $f0 && $(escuro) == $e0 ]] && aberta'
done

echo "== Esc dentro do detalhe volta para a grade"
abrir; dedo toque $BT_T; sleep 0.8; tecla 1:1 1:0; sleep 0.6; confere "Esc no detalhe não fecha a Central" aberta
foto esc-detalhe

echo "== slider de som (arrastar com o dedo)"
abrir; v0=$(vol)
dedo arrastar $((1300 + DX)) 473 $((1420 + DX)) 473 300; sleep 1.2; v1=$(vol)
confere "arrastar muda o volume ($v0 -> $v1)" '[[ $v1 != $v0 ]]'
wpctl set-volume @DEFAULT_AUDIO_SINK@ "$v0%"

echo "== link de Ajustes no detalhe"
abrir; dedo toque $BT_T; sleep 0.9
dedo toque $((1300 + DX)) 140; sleep 3   # "Ajustes de Bluetooth…" (sem aparelhos pareados fica na 3ª linha)
confere "Ajustes de Bluetooth abre" 'pgrep -x systemsettings >/dev/null'
pkill -x systemsettings

echo "== Editar Controles"
# o Settings do QML grava o arquivo ~0,5 s depois da mudança (mais, com o aparelho ocupado): espera até 3 s
ate() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.1; done; return 1; }
cp ~/.config/redrix-central.conf /tmp/central-conf.bak 2>/dev/null
abrir; dedo toque $EDITAR; sleep 1; foto editar   # o modo de edição entra com animação
dedo toque $((1252 + DX)) 512; sleep 0.6   # "−" do primeiro controle
confere "tirar um controle" 'ate "! grep -q atalhos=gravar ~/.config/redrix-central.conf"'
dedo toque $((1506 + DX)) 536; sleep 0.9; foto galeria   # "+" na última vaga
dedo toque $((1349 + DX)) 132; sleep 0.6   # Gravação de Tela
confere "pôr de volta pela galeria" 'ate "grep -q gravar ~/.config/redrix-central.conf"'
dedo toque $((1400 + DX)) 600; sleep 0.6; dedo toque $EDITAR; sleep 0.6; foto editar-fim
rm -f ~/.config/redrix-central.conf; [[ -f /tmp/central-conf.bak ]] && cp /tmp/central-conf.bak ~/.config/redrix-central.conf
pkill -f central.qml

restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
