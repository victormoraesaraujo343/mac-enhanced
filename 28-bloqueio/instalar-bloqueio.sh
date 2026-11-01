#!/usr/bin/env bash
# Tela de bloqueio no estilo do macOS (sem sudo).
# O kscreenlocker do Plasma 6.8 só lê a tela de bloqueio do pacote de shell indicado em
# plasmashellrc [Shell] ShellPackage. Então:
#  1) instala o shell org.redrix.desktop, que tem SÓ a pasta lockscreen (o resto vem do shell
#     padrão por X-Plasma-FallbackPackage);
#  2) fixa o plasmashell no shell padrão (-p org.kde.plasma.desktop), para o painel e o layout
#     continuarem os mesmos (o layout é guardado por nome de shell);
#  3) aponta o ShellPackage para org.redrix.desktop (só o greeter usa).
# Segurança: se a tela de bloqueio der qualquer erro, o greeter usa a embutida dele.
# Desfazer: bash instalar-bloqueio.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
D=~/.config/systemd/user/plasma-plasmashell.service.d
if [[ ${1:-} == desfazer ]]; then
  kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage --delete
  rm -f "$D/redrix.conf"; systemctl --user daemon-reload
  echo "voltou ao padrão (vale no próximo bloqueio; o plasmashell, no próximo login)"; exit 0
fi
kpackagetool6 -t Plasma/Shell -u "$HERE/org.redrix.desktop" 2>/dev/null || kpackagetool6 -t Plasma/Shell -i "$HERE/org.redrix.desktop"
mkdir -p "$D"
cat > "$D/redrix.conf" <<'C'
# redrix-visual-mac/28-bloqueio: o plasmashell fica no shell padrão; o ShellPackage do
# plasmashellrc aponta para org.redrix.desktop só por causa da tela de bloqueio
[Service]
ExecStart=
ExecStart=/usr/bin/plasmashell --no-respawn -p org.kde.plasma.desktop
C
systemctl --user daemon-reload
kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage org.redrix.desktop
echo "tela de bloqueio do Mac instalada (teste sem bloquear: /usr/lib/kscreenlocker_greet --testing)"
