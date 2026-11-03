#!/usr/bin/env bash
# Estado e ações da Central de Controle.
#   estado.sh            -> JSON numa linha com o estado atual
#   estado.sh <ação> [v] -> executa a ação (wifi|bluetooth|escuro|foco|brilho N|volume N|mudo|microfone|energia)
set -u
BRILHO=/org/kde/ScreenBrightness/display0

qd() { qdbus6 org.kde.ScreenBrightness "$BRILHO" "$@" 2>/dev/null; }

case "${1:-}" in
  wifi)      [[ $(nmcli -t -f WIFI g) == enabled ]] && nmcli radio wifi off || nmcli radio wifi on; exit ;;
  bluetooth) bluetoothctl show | grep -q "Powered: yes" && bluetoothctl power off >/dev/null || bluetoothctl power on >/dev/null; exit ;;
  escuro)
    if [[ $(kreadconfig6 --file kdeglobals --group General --key ColorScheme) == *Dark* ]]; then
      plasma-apply-colorscheme MacTahoeLight >/dev/null; kwriteconfig6 --file kdeglobals --group Icons --key Theme MacTahoe
      plasma-apply-desktoptheme MacTahoe-Light >/dev/null 2>&1
    else
      plasma-apply-colorscheme MacTahoeDark >/dev/null; kwriteconfig6 --file kdeglobals --group Icons --key Theme MacTahoe-dark
      plasma-apply-desktoptheme MacTahoe-Dark >/dev/null 2>&1
    fi
    exit ;;
  foco)
    # liga/desliga o serviço que segura a inibição de notificações (foco.service)
    if systemctl --user is-active -q foco.service; then systemctl --user stop foco.service
    else systemctl --user start foco.service; fi
    exit ;;
  brilho) qd SetBrightness "$(( ${2:-50} * $(qd MaxBrightness) / 100 ))" 0; exit ;;
  volume) wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "${2:-50}%"; exit ;;
  mudo)   wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; exit ;;
  microfone) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; exit ;;
  energia)   # Modo de Pouca Energia do Mac = perfil power-saver
    [[ $(powerprofilesctl get) == power-saver ]] && powerprofilesctl set balanced || powerprofilesctl set power-saver; exit ;;
esac

wifi=false; [[ $(nmcli -t -f WIFI g 2>/dev/null) == enabled ]] && wifi=true
rede=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^sim://p;s/^yes://p' | head -1)
bt=false; bluetoothctl show 2>/dev/null | grep -q "Powered: yes" && bt=true
btdisp=$(bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d" " -f3-)
vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
v=$(awk '{printf "%d", $2*100}' <<<"$vol"); mudo=false; [[ $vol == *MUTED* ]] && mudo=true
max=$(qd MaxBrightness); atual=$(qd Brightness)
b=$(( max > 0 ? atual * 100 / max : 50 ))
escuro=false; [[ $(kreadconfig6 --file kdeglobals --group General --key ColorScheme) == *[Dd]ark* ]] && escuro=true
foco=false; systemctl --user is-active -q foco.service && foco=true
mic=false; [[ $(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null) == *MUTED* ]] && mic=true
energia=false; [[ $(powerprofilesctl get 2>/dev/null) == power-saver ]] && energia=true
temwifi=false; nmcli -t -f TYPE dev 2>/dev/null | grep -qx wifi && temwifi=true
cabo=false; nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q "^ethernet:connected" && cabo=true
luzteclado=false; compgen -G "/sys/class/leds/*kbd_backlight*" >/dev/null && luzteclado=true
printf '{"luzTeclado":%s,"temWifi":%s,"cabo":%s,"wifi":%s,"rede":"%s","bluetooth":%s,"btDispositivo":"%s","volume":%d,"mudo":%s,"brilho":%d,"escuro":%s,"foco":%s,"micMudo":%s,"energia":%s}\n' \
  "$luzteclado" "$temwifi" "$cabo" "$wifi" "${rede//\"/}" "$bt" "${btdisp//\"/}" "${v:-0}" "$mudo" "$b" "$escuro" "$foco" "$mic" "$energia"
