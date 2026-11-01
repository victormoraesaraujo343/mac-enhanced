#!/usr/bin/env bash
# Roteiro dos balões de notificação (servidor próprio sobre o backend do KDE).
cd "$(dirname "$0")"; source mouse.sh; iniciar
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
estado() { qdbus6 org.redrix.Baloes /Hud org.redrix.Hud.estado; }
espera() { local i; for i in $(seq 30); do eval "$1" && return 0; sleep 0.2; done; return 1; }
ir 700 600
confere "o servidor de notificações é o dos balões" '[[ $(busctl --user status org.freedesktop.Notifications 2>/dev/null | grep ^Comm=) == Comm=qml6 && $(estado) == true* ]]'
notify-send -a Teste "Simples" "corpo"; sleep 0.8
confere "notificação aparece" '[[ $(estado) == *Simples* ]]'
confere "e some sozinha em ~5 s" 'espera "[[ \$(estado) != *Simples* ]]"'
rm -f /tmp/acao.txt; ( notify-send -a Teste -A "sim=Aceitar" "Pergunta" "corpo" > /tmp/acao.txt & ); sleep 0.8
ir 1300 90; for k in 1 2 3; do passar 4 2; sleep 0.1; done; sleep 0.4; passar -50 14; sleep 0.3; clicar; sleep 1
confere "botão de ação chega ao app" '[[ $(cat /tmp/acao.txt) == sim ]]'
( notify-send -a Teste "Fechar" "corpo" & ); sleep 0.8; ir 1300 90; for k in 1 2 3; do passar 4 2; sleep 0.1; done; sleep 0.4
ir 1106 45; clicar; sleep 0.6
confere "× fecha" '[[ $(estado) != *Fechar* ]]'
ir 700 600
systemctl --user start foco.service; sleep 0.8
notify-send -a Teste "Silenciosa" "durante o Foco"; sleep 0.8
confere "Foco (Não Perturbe) segura os balões" '[[ $(estado) != *Silenciosa* ]]'
notify-send -u critical -a Teste "Critica" "passa mesmo no Foco"; sleep 0.8
confere "críticas passam no Foco (como no Mac)" '[[ $(estado) == *Critica* ]]'
systemctl --user stop foco.service; sleep 0.5
qdbus6 org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications.CloseNotification 0 >/dev/null 2>&1
# fecha a crítica (não some sozinha)
ir 1300 90; for k in 1 2 3; do passar 4 2; sleep 0.1; done; sleep 0.4; ir 1106 45; clicar; sleep 0.5; ir 700 600
# trabalho de cópia com progresso (arquivos temporários do teste)
mkdir -p ~/.cache/redrix-teste-copia; head -c 600M /dev/zero > ~/.cache/redrix-teste-copia/grande.bin
( kioclient copy --noninteractive ~/.cache/redrix-teste-copia/grande.bin ~/.cache/redrix-teste-copia/copia.bin & )
confere "cópia de arquivo aparece com progresso" 'espera "[[ \$(estado) == *grande* || \$(estado) == *Copiando* || \$(estado) == *copia* ]]"'
sleep 4; rm -rf ~/.cache/redrix-teste-copia
echo; echo "resultado: $ok passaram, $falhou falharam"
