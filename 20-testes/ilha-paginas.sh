#!/usr/bin/env bash
# Roteiro das páginas novas da ilha (Notas, Sistema, Downloads), com mouse e teclado reais.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
espera() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.2; done; return 1; }
e() { qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.estado; }
ate() { local n=$3 i; for i in $(seq $n); do passar $(( $1 / n )) $(( $2 / n )); sleep 0.02; done; sleep 0.3; }
N=~/.local/share/redrix-notas; mkdir -p $N; cp -a $N /tmp/notas-antes
# abre a ilha (hover), vai ao botão Seções (530,21) e clica
# o botão fica à esquerda da ilha, e a largura da ilha depende da página aberta (música/timer: 344)
secoes() {
  ir 778 600; sleep 1.2; ir 778 10; sleep 1.3
  local pag w esq; pag=$(e | cut -d"|" -f3)
  case $pag in musica|timer) w=344 ;; *) w=504 ;; esac
  esq=$(( 778 - (w + 56 + 28) / 2 )); ate $(( esq - 34 - 778 )) 12 20; clicar; sleep 0.9
}

secoes; confere "Seções abre a grade" '[[ $(e) == *"|secoes|"* ]]'
ate 432 70 20; clicar; sleep 1     # Notas (972,91)
confere "Notas abre" '[[ $(e) == *"|notas|"* ]]'
ate -200 100 10; clicar; sleep 0.5   # dentro do editor
ydotool type "Nota de teste do Redrix" >/dev/null 2>&1; sleep 1.5
recorte ilha-notas 300 0 956 330 >/dev/null
confere "escrever salva sozinho" 'espera "grep -q \"Nota de teste do Redrix\" $N/*.md 2>/dev/null"'

secoes; ate 42 164 20; clicar; sleep 2.5   # Sistema (572,185)
confere "Sistema abre" '[[ $(e) == *"|sistema|"* ]]'
recorte ilha-sistema 300 0 956 330 >/dev/null

secoes; ate 142 164 20; clicar; sleep 1   # Downloads (672,185)
confere "Downloads abre" '[[ $(e) == *"|downloads|"* ]]'
D=$(python3 -c "import re,os;print(next((l.split('=')[1].strip().strip('\"').replace('\$HOME',os.path.expanduser('~')) for l in open(os.path.expanduser('~/.config/user-dirs.dirs')) if l.startswith('XDG_DOWNLOAD_DIR')),os.path.expanduser('~/Downloads')))")
head -c 2000000 /dev/zero > "$D/teste-ilha.bin.part"; sleep 2.5
confere "download em andamento aparece na ilha" '[[ $(e) == *"|download|"* || $(e) == *"|downloads|"* ]]'
recorte ilha-baixando 300 0 956 330 >/dev/null
mv "$D/teste-ilha.bin.part" "$D/teste-ilha.bin"; sleep 2.5
recorte ilha-concluido 300 0 956 330 >/dev/null
confere "download pronto aparece na lista" '[[ $(python3 ../11-ilha/downloads.py) == *teste-ilha.bin* ]]'
rm -f "$D/teste-ilha.bin"
# devolve as notas como estavam
rm -rf $N; cp -a /tmp/notas-antes $N; rm -rf /tmp/notas-antes
ir 778 600
echo; echo "resultado: $ok passaram, $falhou falharam"
