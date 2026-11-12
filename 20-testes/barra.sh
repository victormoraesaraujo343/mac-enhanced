#!/usr/bin/env bash
# Roteiro de teste da barra de cima: maçã, Bateria, Wi-Fi e Central (mouse real).
cd "$(dirname "$0")"; source mouse.sh; iniciar
DX=$((TELA_L - 1556))   # Bateria, Wi-Fi, Central e relógio são ancorados à direita: medidas do notebook, deslocadas
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
aberto() { [[ $1 == modo=central ]] && { painel_aberto Central; return; }; pgrep -f "$1" >/dev/null; }   # a Central fica no redrix-sessao
# posições (px lógicos): maçã no canto esquerdo; Bateria/Wi-Fi/Central antes do relógio
MACA="20 12"; BAT="$((1338 + DX)) 12"; WIFI="$((1379 + DX)) 12"; CENTRAL="$((1417 + DX)) 12"
fora() { ir 700 500; sleep 0.5; }
confere "maçã e menu do app só uma vez por tela" "bash barra-itens.sh 2>/dev/null"
recorte barra-esq 0 0 400 30 >/dev/null; recorte barra-dir $((1000 + DX)) 0 556 30 >/dev/null

for par in "MACA:menu-maca.qml" "BAT:modo=bateria" "WIFI:modo=wifi" "CENTRAL:modo=central"; do
  v=${par%%:*}; proc=${par#*:}
  fora; ir ${!v}; clicar; sleep 1.3; confere "$v: clique abre" "aberto '$proc'"
  recorte "barra-$v-aberto" 0 0 $TELA_L 420 >/dev/null
  ir ${!v}; clicar; sleep 1; confere "$v: segundo clique fecha" "! aberto '$proc'"
  ir ${!v}; clicar; sleep 1.3; ir 700 700; clicar; sleep 0.8; confere "$v: clique fora fecha" "! aberto '$proc'"
  ir ${!v}; clicar; sleep 1.3; tecla 1:1 1:0; sleep 0.8; confere "$v: Esc fecha" "! aberto '$proc'"
done
# trocar de menu clicando no item vizinho (como no Mac)
fora; ir $BAT; clicar; sleep 1.3; ir $WIFI; clicar; sleep 1.3
confere "Bateria → Wi-Fi troca de menu" "aberto modo=wifi && ! aberto modo=bateria"
tecla 1:1 1:0; sleep 0.6
fora; sleep 0.6; recorte barra-dir-depois $((1000 + DX)) 0 556 30 >/dev/null   # nenhuma pílula presa
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
