#!/usr/bin/env bash
# Gestos do Mac (sem sudo, exceto a regra de udev, que pede a senha uma vez).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
sudo install -m644 "$HERE/71-redrix-gestos.rules" /etc/udev/rules.d/71-redrix-gestos.rules
sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=input --action=change
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/gestos.service" > ~/.config/systemd/user/gestos.service
systemctl --user daemon-reload
systemctl --user enable --now gestos.service
echo "gestos ativos (journalctl --user -u gestos)"
