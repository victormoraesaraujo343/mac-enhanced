#!/usr/bin/env bash
# Antes de instalar o visual num aparelho: guarda a aparência atual do KDE para poder voltar.
#   bash backup-kde.sh            -> ~/redrix-antes/<data>.tar.gz (só cria um, o do estado original)
#   bash backup-kde.sh desfazer   -> desliga o visual Mac e restaura o backup
set -euo pipefail
PASTA=~/redrix-antes; mkdir -p "$PASTA"
SERVICOS="dock ilha ilha-dados selos baloes notificacoes-registro redrix-sessao hud-ouvinte gestos hud menu-verde apps spotlight lixeira.path lixeira"
if [[ ${1:-} == desfazer ]]; then
  ARQ=$(ls "$PASTA"/*.tar.gz | head -1)
  for s in $SERVICOS; do systemctl --user disable --now "$s" 2>/dev/null || true; done
  systemctl --user unmask plasma-krunner.service 2>/dev/null || true
  rm -f ~/.config/systemd/user/plasma-krunner.service
  tar -xzf "$ARQ" -C ~
  systemctl --user daemon-reload
  systemctl --user restart plasma-plasmashell.service || true
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  echo "restaurado de $ARQ (saia e entre na sessão para valer tudo)"; exit 0
fi
ls "$PASTA"/*.tar.gz >/dev/null 2>&1 && { echo "já existe: $(ls "$PASTA"/*.tar.gz | head -1)"; exit 0; }
ARQ=$PASTA/$(date +%Y%m%d-%H%M).tar.gz
cd ~
LISTA=()
for f in .config/kdeglobals .config/kwinrc .config/kwinrulesrc .config/plasmarc .config/plasmashellrc .config/plasma-org.kde.plasma.desktop-appletsrc \
  .config/kglobalshortcutsrc .config/kcminputrc .config/kscreenlockerrc .config/ksplashrc .config/krunnerrc .config/ksmserverrc .config/dolphinrc .config/konsolerc \
  .config/plasmaparc .config/plasma_workspace.notifyrc .config/plasmanotifyrc .config/gtk-3.0 .config/gtk-4.0 .config/Kvantum .config/autostart .config/xsettingsd \
  .local/share/kwin .local/share/plasma .local/share/color-schemes .local/share/aurorae .local/share/konsole .local/share/kservices5 .local/share/kxmlgui5 .local/share/dolphin; do
  [[ -e $f ]] && LISTA+=("$f")
done
# Firefox: o que o apps-gtk.sh muda (user.js e chrome/ de cada perfil)
while IFS= read -r f; do LISTA+=("$f"); done < <(find .mozilla/firefox .config/mozilla/firefox -maxdepth 2 \( -name user.js -o -name chrome \) 2>/dev/null)
tar -czf "$ARQ" "${LISTA[@]}"
echo "backup em $ARQ ($(du -h "$ARQ" | cut -f1))"
