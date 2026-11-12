#!/usr/bin/env bash
# Roteiro das páginas novas da ilha (Notas, Sistema, Downloads), com mouse e teclado reais.
cd "$(dirname "$0")"; source mouse.sh; iniciar
MX=$((TELA_L / 2 - 778))   # a ilha é centralizada no topo: x medido a partir do meio da tela (no notebook, 778)
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
espera() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.2; done; return 1; }
e() { qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.estado; }
ate() { local n=$3 i; for i in $(seq $n); do passar $(( $1 / n )) $(( $2 / n )); sleep 0.02; done; sleep 0.3; }
N=~/.local/share/redrix-notas; mkdir -p $N; cp -a $N /tmp/notas-antes
# abre a ilha (clique na pílula: parada, ela não abre só de passar o mouse), vai ao botão Seções
# (à esquerda da ilha, abaixo da barra: centro em y 62) e clica; a largura da ilha depende da página
fechar_ilha() { [[ $(e | cut -d"|" -f1) == true ]] && { ir 200 600; clicar; sleep 1; }; return 0; }
secoes() {
  local k pag w esq
  for k in 1 2; do   # a música e os avisos mudam a página/largura no meio: confere e tenta de novo
    ir 200 600; clicar; sleep 0.8; ir $((778 + MX)) 15; clicar; sleep 1.3
    pag=$(e | cut -d"|" -f3)
    case $pag in musica|timer) w=344 ;; *) w=504 ;; esac   # + 2 × 22 de margem
    esq=$(( 778 + MX - (w + 44) / 2 )); andar $(( esq - 34 )) 62; sleep 0.5; clicar; sleep 0.9
    [[ $(e) == *"|secoes|"* ]] && return 0
  done
}

secoes; confere "Seções abre a grade" '[[ $(e) == *"|secoes|"* ]]'
andar $((972 + MX)) 96; clicar; sleep 1      # Notas
confere "Notas abre" '[[ $(e) == *"|notas|"* ]]'
andar $((780 + MX)) 205; clicar; sleep 0.5   # dentro do editor
# só digita com a ilha em foco (o texto nunca vai para outra janela)
[[ $(janela_ativa) == *qml* ]] && { ydotool type "Nota de teste do Redrix" >/dev/null 2>&1; sleep 1.5; }
recorte ilha-notas $((300 + MX)) 0 956 330 >/dev/null
confere "escrever salva sozinho" 'espera "grep -q \"Nota de teste do Redrix\" $N/*.md 2>/dev/null"'

secoes; andar $((572 + MX)) 190; clicar; sleep 2.5   # Sistema
confere "Sistema abre" '[[ $(e) == *"|sistema|"* ]]'
recorte ilha-sistema $((300 + MX)) 0 956 330 >/dev/null

secoes; andar $((672 + MX)) 190; clicar; sleep 1   # Downloads
confere "Downloads abre" '[[ $(e) == *"|downloads|"* ]]'
D=$(python3 -c "import re,os;print(next((l.split('=')[1].strip().strip('\"').replace('\$HOME',os.path.expanduser('~')) for l in open(os.path.expanduser('~/.config/user-dirs.dirs')) if l.startswith('XDG_DOWNLOAD_DIR')),os.path.expanduser('~/Downloads')))")
head -c 2000000 /dev/zero > "$D/teste-ilha.bin.part"; sleep 2.5
confere "download em andamento aparece na ilha" '[[ $(e) == *"|download|"* || $(e) == *"|downloads|"* ]]'
recorte ilha-baixando $((300 + MX)) 0 956 330 >/dev/null
mv "$D/teste-ilha.bin.part" "$D/teste-ilha.bin"; sleep 2.5
recorte ilha-concluido $((300 + MX)) 0 956 330 >/dev/null
confere "download pronto aparece na lista" '[[ $(python3 ../11-ilha/downloads.py) == *teste-ilha.bin* ]]'
rm -f "$D/teste-ilha.bin"
# devolve as notas como estavam
rm -rf $N; cp -a /tmp/notas-antes $N; rm -rf /tmp/notas-antes
ir 778 600
echo; echo "resultado: $ok passaram, $falhou falharam"
