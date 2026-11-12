#!/usr/bin/env bash
# Camada de teste: mouse e teclado DE VERDADE no notebook (ydotool via uinput) + leitura da posição
# do cursor (script do KWin) + prints (spectacle). Usado pelos roteiros em 20-testes/*.sh.
#   source mouse.sh; iniciar; ir 778 1000; clicar; print nome
# Toque: iniciar_dedo; dedo toque X Y (dedo.py cria um touchscreen virtual).
# O ydotoold roda como root só durante os testes (parar: encerrar) e não fica instalado como serviço.
export YDOTOOL_SOCKET=/tmp/.ydotool_socket
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)} QT_QPA_PLATFORM=wayland
# o KWin da sessão (wayland-0 costuma ser do SDDM/Xwayland; pega o socket mais novo)
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-$(cd "$XDG_RUNTIME_DIR" && command ls -t wayland-? 2>/dev/null | head -1)}
export DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}
# o ambiente da sessão gráfica (tema de plataforma do KDE, XDG_CURRENT_DESKTOP…): sem ele, apps
# abertos pelo teste saem sem as cores/fontes do sistema e parecem quebrados
while IFS= read -r linha; do
  case ${linha%%=*} in QT_*|XDG_CURRENT_DESKTOP|XDG_SESSION_*|KDE_*|GTK_*|XCURSOR_*|PATH|DISPLAY|XAUTHORITY) export "$linha" ;; esac
done < <(systemctl --user show-environment 2>/dev/null)
export QT_QPA_PLATFORM=wayland PATH="$HOME/.local/bin:$PATH"
SAIDA=${SAIDA:-/tmp/testes}
# tamanho lógico da tela
read -r TELA_L TELA_A < <(python3 - <<'P'
import re, subprocess
t = re.sub(r"\x1b\[[0-9;]*m", "", subprocess.run(["kscreen-doctor", "-o"], capture_output=True, text=True).stdout)
m = re.search(r"Geometry: \d+,\d+ (\d+)x(\d+)", t)
print(m[1], m[2]) if m else print(1556, 1037)
P
)
export TELA_L TELA_A
# com /dev/uinput liberado para o usuário não precisa de root
privilegio() { if [[ -w /dev/uinput ]]; then "$@"; else sudo -n "$@"; fi; }
mkdir -p "$SAIDA"

iniciar() {
  if [[ ! -S $YDOTOOL_SOCKET ]]; then
    privilegio setsid -f ydotoold --socket-path="$YDOTOOL_SOCKET" --socket-own="$(id -u):$(id -g)" >/dev/null 2>&1
    sleep 1.5
  fi
  # o aparelho virtual sem aceleração: 1 unidade = 1 px lógico
  local d n
  for d in $(qdbus6 org.kde.KWin | grep InputDevice/event); do
    n=$(qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Get org.kde.KWin.InputDevice name 2>/dev/null)
    if [[ $n == "ydotoold virtual device" ]]; then
      qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice pointerAccelerationProfileFlat true
      qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice pointerAcceleration 0
    fi
  done
  echo 'print("CURSOR " + workspace.cursorPos.x + " " + workspace.cursorPos.y);' > /tmp/cursor.js
  [[ -f /tmp/testes-areas ]] || areas_ids > /tmp/testes-areas
}
# Áreas de trabalho: os testes de gesto já criaram uma área nova arrastando uma janela na Visão
# Geral. iniciar guarda quais existem; restaurar_areas leva as janelas de áreas novas para a
# primeira e apaga as novas.
VDM=(org.kde.KWin /VirtualDesktopManager)
areas_ids() { qdbus6 --literal "${VDM[@]}" org.freedesktop.DBus.Properties.Get org.kde.KWin.VirtualDesktopManager desktops | grep -oE '"[0-9a-f-]{36}"' | tr -d '"'; }
restaurar_areas() {
  [[ -f /tmp/testes-areas ]] || return 0
  local primeira; primeira=$(head -1 /tmp/testes-areas)
  local id
  for id in $(areas_ids); do
    grep -qx "$id" /tmp/testes-areas && continue
    echo "const n = workspace.desktops.find(d => d.id == '$id'), p = workspace.desktops.find(d => d.id == '$primeira');
      for (const w of workspace.windowList()) if (w.desktops.some(d => d.id == '$id')) w.desktops = [p];
      workspace.currentDesktop = p;" > /tmp/areas.js
    local s; s=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/areas.js "areas$RANDOM")
    qdbus6 org.kde.KWin "/Scripting/Script$s" org.kde.kwin.Script.run; sleep 0.3
    qdbus6 "${VDM[@]}" org.kde.KWin.VirtualDesktopManager.removeDesktop "$id"
    echo "(área de trabalho criada no teste removida)"
  done
}
encerrar() {
  restaurar_areas
  privilegio pkill -f "ydotoold --socket-pat[h]"; rm -f "$YDOTOOL_SOCKET"
  [[ -p /tmp/dedo.fifo ]] && echo sair > /tmp/dedo.fifo
  return 0
}

# O Dock desvia das janelas: com uma janela por cima ele fica recolhido. Os roteiros do Dock
# começam com ele à vista (minimizam as janelas, menos as classes pedidas) e devolvem no fim.
kwin_js() {   # roda um trecho de script do KWin; imprime as linhas "R …" que ele der
  echo "$1" > /tmp/kwin-js.js
  local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/kwin-js.js "kjs$RANDOM")
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run; sleep 0.3
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.stop
  journalctl --user -n 40 -o cat --since "-3s" | grep -o 'R .*' | tail -1 | cut -c3-
}
liberar_dock() {   # liberar_dock [classe…]
  local poupar; poupar=$(printf '"%s",' "$@")
  JANELAS_GUARDADAS=$(kwin_js "const p=[${poupar%,}]; let n=[]; workspace.windowList().forEach(w=>{ if(w.normalWindow && !w.minimized && !w.skipTaskbar && p.indexOf(w.resourceClass)<0){ n.push(w.internalId.toString()); w.minimized=true; } }); print('R '+n.join(','))")
  sleep 1
}
devolver_janelas() {
  [[ -n ${JANELAS_GUARDADAS:-} ]] && kwin_js "const ids='$JANELAS_GUARDADAS'.split(','); workspace.windowList().forEach(w=>{ if(ids.indexOf(w.internalId.toString())>=0) w.minimized=false; }); print('R ok')" >/dev/null
  JANELAS_GUARDADAS=
}

# ---- dedo (touchscreen virtual, dedo.py) ----
iniciar_dedo() {
  # o dedo traduz px lógicos para o tamanho de tela em que nasceu: com a tela de outro tamanho, recomeça
  if [[ -p /tmp/dedo.fifo ]]; then
    [[ $(cat /tmp/dedo.tela 2>/dev/null) == "$TELA_L $TELA_A" ]] && return
    # sem ninguém lendo (dedo morto), escrever na fila travaria: com limite, e a fila velha sai
    timeout 2 bash -c 'echo sair > /tmp/dedo.fifo' 2>/dev/null
    local j; for j in $(seq 30); do [[ -p /tmp/dedo.fifo ]] || break; sleep 0.1; done
    [[ -p /tmp/dedo.fifo ]] && privilegio rm -f /tmp/dedo.fifo
  fi
  privilegio setsid -f env TELA_L=$TELA_L TELA_A=$TELA_A python3 "$(dirname "${BASH_SOURCE[0]}")/dedo.py" /tmp/dedo.fifo "$(id -u)" >/tmp/dedo.log 2>&1
  local i; for i in $(seq 30); do [[ -p /tmp/dedo.fifo ]] && break; sleep 0.1; done; sleep 1
  echo "$TELA_L $TELA_A" > /tmp/dedo.tela
  # o mouse virtual sem aceleração, como o do ydotool
  local d n tp_teste= natural=
  for d in $(qdbus6 org.kde.KWin | grep InputDevice/event); do
    n=$(qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Get org.kde.KWin.InputDevice name 2>/dev/null)
    if [[ $n == "redrix mouse de teste" ]]; then
      qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice pointerAccelerationProfileFlat true
      qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice pointerAcceleration 0
    elif [[ $n == "redrix touchpad de teste" ]]; then tp_teste=$d
    elif [[ $(qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Get org.kde.KWin.InputDevice touchpad 2>/dev/null) == true ]]; then
      natural=$(qdbus6 org.kde.KWin "$d" org.freedesktop.DBus.Properties.Get org.kde.KWin.InputDevice naturalScroll)
    fi
  done
  # o touchpad de teste rola no mesmo sentido do touchpad de verdade (rolagem natural ou não)
  [[ -n ${tp_teste:-} && -n ${natural:-} ]] && qdbus6 org.kde.KWin "$tp_teste" org.freedesktop.DBus.Properties.Set org.kde.KWin.InputDevice naturalScroll "$natural"
  return 0
}
# Central de Controle e de Notificações ficam carregadas no redrix-sessao (estado pelo DBus); os menus
# da barra e as versões avulsas são processos próprios
painel_aberto() {   # painel_aberto Central|Notificacoes
  [[ $(qdbus6 "org.redrix.$1" /Hud org.redrix.Hud.estado 2>/dev/null) == aberta ]] && return 0
  case $1 in Central) pgrep -f "central[.]qml" >/dev/null;; Notificacoes) pgrep -f "notificacoes[.]qml" >/dev/null;; esac
}
fechar_paineis() {
  for p in Central Notificacoes; do qdbus6 "org.redrix.$p" /Hud org.redrix.Hud.mostrar fechar 0 "" >/dev/null 2>&1; done
  pkill -f "central[.]qml"; pkill -f "notificacoes[.]qml"; sleep 0.5
}
dedo() { echo "$*" > /tmp/dedo.fifo; }   # dedo toque X Y | segurar X Y MS | arrastar X1 Y1 X2 Y2 MS | pinca X Y D1 D2 MS | tp_varrer N DX DY MS | roda N [h]

pos() {   # imprime "x y" do cursor
  local id
  id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/cursor.js "cursor$RANDOM")
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run
  sleep 0.15
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.stop
  journalctl --user -n 30 -o cat | grep '^CURSOR\|js: CURSOR' | tail -1 | grep -oE '[0-9.]+ [0-9.]+$'
}
ir() {    # ir X Y  (px lógicos da tela), confere onde chegou
  local x y
  ydotool mousemove --absolute -x 0 -y 0
  read -r x y < <(pos)
  ydotool mousemove -x $(( $1 - ${x%.*} )) -y $(( $2 - ${y%.*} ))
  sleep 0.05
  # Dock recolhido (uma janela encosta nele): como a pessoa faz, encosta na borda de baixo para
  # chamá-lo e sobe até o ponto; a tela segura o cursor na borda
  if (( $2 > TELA_A - 137 )) && qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado 2>/dev/null | grep -q '"recolhido":true'; then
    read -r x y < <(pos)
    ydotool mousemove -x 0 -y 400; sleep 0.5
    read -r x y < <(pos)
    ydotool mousemove -x 0 -y $(( $2 - ${y%.*} )); sleep 0.05
  fi
}
passar() { ydotool mousemove -x "$1" -y "$2"; }   # movimento relativo (para hover contínuo)
icone_x() {   # icone_x org.kde.dolphin.desktop -> centro x do ícone no Dock (o Dock informa por DBus)
  qdbus6 org.redrix.Dock /Hud org.redrix.Hud.estado | python3 -c "import json,sys; print(json.load(sys.stdin)['icones'].get(sys.argv[1], -1))" "$1"
}
andar() {   # andar X Y: vai até o ponto em passos curtos, sem pular (o hover não se perde no caminho)
  local x y n=16 i; read -r x y < <(pos); x=${x%.*}; y=${y%.*}
  local dx=$(( $1 - x )) dy=$(( $2 - y ))
  for i in $(seq $n); do ydotool mousemove -x $(( dx * i / n - dx * (i - 1) / n )) -y $(( dy * i / n - dy * (i - 1) / n )); sleep 0.02; done
  read -r x y < <(pos); ydotool mousemove -x $(( $1 - ${x%.*} )) -y $(( $2 - ${y%.*} )); sleep 0.25
}
clicar() {  # clicar [esq|dir]
  case ${1:-esq} in dir) ydotool click 0xC1 ;; *) ydotool click 0xC0 ;; esac
}
janela_ativa() {   # classe da janela ativa (KWin)
  echo 'print("ATIVA " + (workspace.activeWindow ? workspace.activeWindow.resourceClass : "-"));' > /tmp/ativa-classe.js
  local id; id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/ativa-classe.js "ativa$RANDOM")
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run; sleep 0.15
  qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.stop
  journalctl --user -n 30 -o cat | grep 'ATIVA ' | tail -1 | awk '{print $NF}'
}
# Teclas de verdade. Proteção: com um terminal em foco, NENHUMA tecla é enviada (nem Esc: no zsh,
# Esc duas vezes mexe na linha de comando). Em 01/11 um teste digitou "@s calc" e outro "s" no
# Konsole do Victor; foram apagados sem executar nada.
tecla() {
  case $(janela_ativa) in *konsole*|*terminal*|*kitty*|*alacritty*|*yakuake*) echo "tecla bloqueada: terminal em foco"; return 1 ;; esac
  ydotool key "$@"
}   # ex.: tecla 1:1 1:0  (Esc)
esc() { tecla 1:1 1:0; }
print() {  # o spectacle grava em segundo plano: espera o arquivo aparecer
  rm -f "$SAIDA/$1.png"; spectacle -b -n -f -o "$SAIDA/$1.png" >/dev/null 2>&1
  local i; for i in $(seq 40); do [[ -s $SAIDA/$1.png ]] && break; sleep 0.1; done; sleep 0.1
  echo "$SAIDA/$1.png"
}
recorte() { # recorte nome x y w h  -> print só da região (px lógicos; a tela é 1,45×)
  local f; f=$(print "$1-cheio"); python3 - "$f" "$SAIDA/$1.png" "$2" "$3" "$4" "$5" <<'P'
import os, sys
from PIL import Image
im = Image.open(sys.argv[1]); s = im.width / int(os.environ["TELA_L"])
x, y, w, h = (float(v) * s for v in sys.argv[3:7])
im.crop((int(x), int(y), int(x + w), int(y + h))).save(sys.argv[2])
P
  rm -f "$f"; echo "$SAIDA/$1.png"
}
