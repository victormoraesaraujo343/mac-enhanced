#!/usr/bin/env bash
# Roteiro dos gestos (touchscreen e touchpad virtuais): o que o Mac faz com os dedos.
cd "$(dirname "$0")"; source mouse.sh; iniciar; iniciar_dedo
systemctl --user restart gestos; sleep 2      # o serviço passa a ler os aparelhos virtuais
ok=0; falhou=0
confere() { if eval "$2"; then echo "PASSOU  $1"; ok=$((ok+1)); else echo "FALHOU  $1"; falhou=$((falhou+1)); fi; }
ef() { qdbus6 org.kde.KWin /Effects org.freedesktop.DBus.Properties.Get org.kde.kwin.Effects activeEffects | grep -v blur | tr '\n' ' '; }
fechar_efeito() { [[ -n $(ef) ]] && { dedo toque 60 900; sleep 1; }; [[ -n $(ef) ]] && { dedo toque 60 900; sleep 1; }; true; }
mesa() { qdbus6 org.kde.KWin /KWin org.freedesktop.DBus.Properties.Get org.kde.KWin showingDesktop; }
apps() { pgrep -f apps.qml >/dev/null; }

echo "== touchscreen"
dedo varrer 3 778 700 0 -350 400; sleep 1.2; confere "3 dedos para cima: Mission Control" '[[ $(ef) == *overview* ]]'; fechar_efeito
pkill -f apps.qml; dedo pinca4 778 500 320 90 400; sleep 2; confere "pinça de 4 dedos: Apps" apps; pkill -f apps.qml; sleep 0.5
m0=$(mesa); dedo pinca4 778 500 90 320 400; sleep 1.2; confere "abrir 4 dedos: mostra a Mesa" '[[ $(mesa) == true ]]'
[[ $(mesa) != "$m0" ]] && { qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "Show Desktop"; sleep 0.8; }
dedo varrer 4 778 700 0 -300 400; sleep 1.2; confere "deslizar 4 dedos não é pinça" '! apps'; fechar_efeito
dedo pinca 778 500 300 80 400; sleep 1.2; confere "pinça de 2 dedos não faz nada" '! apps && [[ -z $(ef) ]]'; fechar_efeito

echo "== touchpad"
dedo tp_varrer 3 0 -30 300; sleep 1.3; confere "3 dedos para cima: Mission Control" '[[ $(ef) == *overview* ]]'; fechar_efeito
dedo tp_varrer 3 0 30 300; sleep 1.5; confere "3 dedos para baixo: janelas do app" '[[ $(ef) == *windowview* ]]'; fechar_efeito
dedo tp_varrer 3 -40 0 300; sleep 1.2; confere "3 dedos para o lado não abre nada" '[[ -z $(ef) ]]'
dedo tp_varrer 4 0 -30 300; sleep 1.3; confere "4 dedos para cima (do KWin): Visão Geral" '[[ $(ef) == *overview* ]]'; fechar_efeito
pkill -f apps.qml; dedo tp_pinca4 50 14 400; sleep 2; confere "pinça de 4 dedos: Apps" apps; pkill -f apps.qml
for i in 1 2 3; do dedo tp_varrer 3 0 30 300; sleep 1.3; r=$(ef); fechar_efeito; [[ $r == *windowview* ]] || break; done
confere "repetir o gesto 3 vezes seguidas" '[[ $r == *windowview* ]]'

restaurar_areas
echo; echo "resultado: $ok passaram, $falhou falharam"
