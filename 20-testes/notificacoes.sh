#!/usr/bin/env bash
# Roteiro da Central de Notificações: abre pela data, pilha abre o grupo, tocar abre o app,
# Limpar Tudo, clique fora e Esc. Usa um histórico de teste e devolve o verdadeiro no fim.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
espera() { local i; for i in $(seq 30); do pgrep -x "$1" >/dev/null && return 0; sleep 0.2; done; return 1; }
H=~/.local/share/redrix-notificacoes.json
cp "$H" /tmp/notif-real.json 2>/dev/null || echo "[]" > /tmp/notif-real.json
agora=$(date +%s)
cat > "$H" <<J
[{"app":"Outro","icone":"dialog-information","titulo":"Aviso antigo","corpo":"de outro app","desktop":"","hora":$((agora-600))},
 {"app":"Calculadora","icone":"","titulo":"Primeira","corpo":"conta 1","desktop":"org.kde.kcalc","hora":$((agora-120))},
 {"app":"Calculadora","icone":"","titulo":"Segunda","corpo":"conta 2","desktop":"org.kde.kcalc","hora":$((agora-30))}]
J
DATA="1490 12"; aberta() { pgrep -f notificacoes.qml >/dev/null; }
abrir() { pkill -f notificacoes.qml; sleep 0.3; ir 700 500; ir $DATA; clicar; sleep 1.5; }

abrir; confere "clique na data abre" aberta; recorte notif-aberta 1150 0 406 520 >/dev/null
ir $DATA; clicar; sleep 0.8; confere "clique de novo na data fecha" '! aberta'
abrir; ir 500 600; clicar; sleep 0.8; confere "clique fora fecha" '! aberta'
abrir; dedo toque 1300 109; sleep 0.8; recorte notif-grupo 1150 0 406 520 >/dev/null
confere "tocar na pilha abre o grupo (não abre o app)" '! pgrep -x kcalc >/dev/null && aberta'
pkill -x kcalc; dedo toque 1300 109; confere "tocar numa notificação abre o app" 'espera kcalc'
sleep 0.5; confere "e a Central fecha" '! aberta'
pkill -x kcalc
abrir; dedo toque 1499 50; sleep 1; confere "Mostrar Menos / Limpar Tudo" 'aberta'
dedo toque 1499 50; sleep 1; confere "Limpar Tudo esvazia o histórico" '[[ $(python3 -c "import json; print(len(json.load(open(\"$H\"))))") == 0 ]]'
recorte notif-vazia 1150 0 406 520 >/dev/null
cp /tmp/notif-real.json "$H"
pkill -f notificacoes.qml
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
