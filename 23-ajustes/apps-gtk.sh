#!/usr/bin/env bash
# Mesma aparência nos apps GTK (Firefox, LibreOffice, Mission Center, pavucontrol…) que nos apps
# do KDE (Dolphin etc., que usam o MacTahoe pelo Kvantum). Sem sudo.
# - Tema GTK MacTahoe-Light-solid (pacote mactahoe-gtk-theme): ele traz a variante escura
#   (gtk-dark.css) e o próprio KDE (módulo gtkconfig) liga o "preferir escuro" do GTK conforme o
#   esquema de cores, então claro/escuro/automático do Mac segue sozinho.
# - GTK4: tira o CSS que sobrou do pearOS em ~/.config/gtk-4.0 (forçava a cara do pearOS nos apps
#   libadwaita) e aponta para o GTK4 do MacTahoe; o @import 'colors.css' é o das cores do KDE.
# - Firefox: abas na barra de título (o layout mais compacto; a barra do sistema era uma faixa a
#   mais só com o nome e os botões) e os semáforos do Mac desenhados pelo firefox-mactahoe/
#   (userChrome.css nosso + os botões do tema MacTahoe para Firefox, GPL-3.0). O tema "Safari"
#   completo do MacTahoe não foi usado: põe as abas numa linha a mais, embaixo do endereço.
#   A barra de favoritos fica escondida, como no Safari (era uma linha só com "Importar favoritos").
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
TEMA=MacTahoe-Light-solid
[[ -d /usr/share/themes/$TEMA ]] || { echo "falta o pacote mactahoe-gtk-theme (00-dependencias)"; exit 1; }
qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme "$TEMA"

G4=~/.config/gtk-4.0
if grep -q pearOS <(readlink "$G4/assets" 2>/dev/null; readlink "$G4/gtk-dark.css" 2>/dev/null) || [[ $(wc -l < "$G4/gtk.css" 2>/dev/null || echo 0) -gt 50 ]]; then
  BAK=~/.config/gtk-4.0.pearos-$(date +%Y%m%d%H%M); mkdir -p "$BAK"
  for f in gtk.css gtk-dark.css gtk.css.gtk-dark.css gtk-Dark.css gtk-Light.css assets windows-assets; do
    [[ -e $G4/$f || -L $G4/$f ]] && mv "$G4/$f" "$BAK/"
  done
  echo "CSS antigo do pearOS guardado em $BAK"
fi
escuro=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme | grep -qi dark && echo -dark || true)
cat > "$G4/gtk.css" <<CSS
@import url("file:///usr/share/themes/$TEMA/gtk-4.0/gtk$escuro.css");
@import 'colors.css';
CSS
ln -sfn "/usr/share/themes/$TEMA/gtk-4.0/assets" "$G4/assets"
ln -sfn "/usr/share/themes/$TEMA/gtk-4.0/windows-assets" "$G4/windows-assets"

for perfil in ~/.config/mozilla/firefox/*.default* ~/.mozilla/firefox/*.default*; do
  [[ -d $perfil ]] || continue
  touch "$perfil/user.js"
  sed -i '/non-native-titlebar-buttons\|browser.tabs.inTitlebar\|redrix-firefox/d' "$perfil/user.js"
  cat >> "$perfil/user.js" <<'PREFS'
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);  // redrix-firefox
user_pref("browser.tabs.inTitlebar", 1);  // redrix-firefox
user_pref("svg.context-properties.content.enabled", true);  // redrix-firefox
user_pref("widget.gtk.rounded-bottom-corners.enabled", true);  // redrix-firefox
user_pref("browser.uidensity", 0);  // redrix-firefox
user_pref("browser.toolbars.bookmarks.visibility", "never");  // redrix-firefox: como o Safari, sem a linha de favoritos
PREFS
  # um chrome/ que não seja nosso (marcado com .redrix) fica guardado ao lado
  if [[ -d $perfil/chrome && ! -f $perfil/chrome/.redrix ]]; then mv "$perfil/chrome" "$perfil/chrome.antes-redrix-$(date +%Y%m%d%H%M)"; fi
  rm -rf "$perfil/chrome"; mkdir -p "$perfil/chrome"; touch "$perfil/chrome/.redrix"
  cp -r "$HERE/firefox-mactahoe/MacTahoe" "$HERE/firefox-mactahoe/userChrome.css" "$perfil/chrome/"
done
echo "apps GTK com $TEMA (reabra o Firefox para valer)"
