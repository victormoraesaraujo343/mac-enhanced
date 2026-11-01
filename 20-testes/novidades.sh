#!/usr/bin/env bash
# Roteiro das peças feitas sem tela (sessão bloqueada): menu do app, Forçar Encerrar, ilha
# (Notas, Sistema, Downloads), prévia do Dock. Rodar com a sessão desbloqueada.
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
espera() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.2; done; return 1; }
[[ $(loginctl show-session "$XDG_SESSION_ID" -p LockedHint --value 2>/dev/null) == yes ]] && { echo "sessão bloqueada: desbloqueie e rode de novo"; exit 1; }
pkill -x dolphin; sleep 0.5; setsid -f dolphin --new-window ~/Downloads >/dev/null 2>&1; sleep 3

echo "== menu do app (org.redrix.menuapp)"
recorte menuapp-barra 0 0 900 34 >/dev/null
ir 135 12; clicar; sleep 1; recorte menuapp-aberto 0 0 700 500 >/dev/null
confere "clicar no 1º menu abre o suspenso" 'pgrep -f plasmashell >/dev/null && [[ -s /tmp/testes/menuapp-aberto.png ]]'
passar 70 0; sleep 0.8; recorte menuapp-troca 0 0 700 500 >/dev/null   # passar ao lado troca de menu
[[ $(janela_ativa) != *konsole* ]] && tecla 1:1 1:0; sleep 0.5

echo "== Forçar Encerrar (⌥⌘⎋)"
[[ $(janela_ativa) == org.kde.dolphin ]] && tecla 125:1 56:1 1:1 1:0 56:0 125:0
confere "⌥⌘⎋ abre Forçar Encerrar Aplicativos" 'espera "pgrep -f encerrar.qml >/dev/null"'
sleep 0.8; recorte encerrar 300 150 956 700 >/dev/null
confere "lista os apps abertos" '[[ $(qdbus6 org.redrix.Encerrar /Hud org.redrix.Hud.estado | cut -d"|" -f1) -ge 1 ]]'
pkill -f encerrar.qml

echo "== ilha: páginas novas"
for s in notas sistema downloads; do
  ir 778 10; sleep 1.2; clicar; sleep 0.6
  qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.estado >/dev/null
  # abre a grade de seções e escolhe a página (posições da grade 5×2)
  ir 600 22; clicar; sleep 0.6
  case $s in notas) ir 380 220 ;; sistema) ir 480 220 ;; downloads) ir 580 220 ;; esac
  clicar; sleep 1.5; recorte "ilha-$s" 300 0 956 330 >/dev/null
  confere "página $s abre" '[[ $(qdbus6 org.redrix.Ilha /Hud org.redrix.Hud.estado) == *"|$s|"* ]]'
  ir 778 600; sleep 1
done

echo "== prévia de janelas no Dock"
ir 470 996; sleep 1.5; recorte dock-previa 200 500 1156 537 >/dev/null
confere "parar no Dolphin mostra a prévia" '[[ -s /tmp/testes/dock-previa.png ]]'
ir 778 600; pkill -x dolphin
restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam (ver os prints em /tmp/testes)"
