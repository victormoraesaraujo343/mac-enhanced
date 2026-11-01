#!/usr/bin/env bash
# Balões de notificação do Mac (sem sudo). O applet de notificações do Plasma sai da bandeja, o
# que libera o serviço org.freedesktop.Notifications; baloes.qml o assume usando o backend do
# próprio KDE (ações, respostas, trabalhos, Não Perturbe continuam funcionando).
# Desfazer: bash instalar-baloes.sh desfazer
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
bandeja() {   # $1 = remove | add
  qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript "
panels().forEach(function (p) { p.widgets('org.kde.plasma.systemtray').forEach(function (t) {
  t.currentConfigGroup = ['General'];
  var l = String(t.readConfig('extraItems', '')).split(',').filter(function (x) { return x && x !== 'org.kde.plasma.notifications'; });
  if ('$1' === 'add') l.push('org.kde.plasma.notifications');
  t.writeConfig('extraItems', l); t.reloadConfig();
}); }); print('ok')" >/dev/null
}
if [[ ${1:-} == desfazer ]]; then
  systemctl --user disable --now baloes.service || true
  bandeja add; systemctl --user restart plasma-plasmashell
  echo "voltaram as notificações do Plasma"; exit 0
fi
mkdir -p ~/.config/systemd/user
sed "s|@REPO@|$REPO|g" "$HERE/baloes.service" > ~/.config/systemd/user/baloes.service
systemctl --user daemon-reload
bandeja remove
systemctl --user restart plasma-plasmashell; sleep 6
systemctl --user enable --now baloes.service
echo "balões do Mac ativos"
