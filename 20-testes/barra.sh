#!/usr/bin/env bash
# Roteiro de teste da barra de cima: maçã, Bateria, Wi-Fi e Central (mouse real).
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
aberto() { pgrep -f "$1" >/dev/null; }
# posições (px lógicos): maçã no canto esquerdo; Bateria/Wi-Fi/Central antes do relógio
MACA="20 12"; BAT="1338 12"; WIFI="1379 12"; CENTRAL="1417 12"
fora() { ir 700 500; sleep 0.5; }
confere "maçã e menu do app só uma vez por tela" "bash barra-itens.sh 2>/dev/null"
recorte barra-esq 0 0 400 30 >/dev/null; recorte barra-dir 1000 0 556 30 >/dev/null

for par in "MACA:menu-maca.qml" "BAT:modo=bateria" "WIFI:modo=wifi" "CENTRAL:modo=central"; do
  v=${par%%:*}; proc=${par#*:}
  fora; ir ${!v}; clicar; sleep 1.3; confere "$v: clique abre" "aberto '$proc'"
  recorte "barra-$v-aberto" 0 0 1556 420 >/dev/null
  ir ${!v}; clicar; sleep 1; confere "$v: segundo clique fecha" "! aberto '$proc'"
  ir ${!v}; clicar; sleep 1.3; ir 700 700; clicar; sleep 0.8; confere "$v: clique fora fecha" "! aberto '$proc'"
  ir ${!v}; clicar; sleep 1.3; tecla 1:1 1:0; sleep 0.8; confere "$v: Esc fecha" "! aberto '$proc'"
done
# trocar de menu clicando no item vizinho (como no Mac)
fora; ir $BAT; clicar; sleep 1.3; ir $WIFI; clicar; sleep 1.3
confere "Bateria → Wi-Fi troca de menu" "aberto modo=wifi && ! aberto modo=bateria"
tecla 1:1 1:0; sleep 0.6
fora; sleep 0.6; recorte barra-dir-depois 1000 0 556 30 >/dev/null   # nenhuma pílula presa
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
