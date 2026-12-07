#!/usr/bin/env bash
# Tema do Mac (MacTahoe escuro), com os mesmos valores do notebook: tema global, cores, ícones,
# cursor, fontes Inter, botões da janela à direita, tela de início e papel de parede (pelo perfil da máquina). Sem sudo.
# Os painéis não mudam aqui (a barra de cima é do 16-barra). Pede 00-dependencias.
set -euo pipefail
PACOTE=com.github.vinceliuice.MacTahoe-Dark
HERE=$(cd "$(dirname "$0")" && pwd)
FUNDO=~/.local/share/wallpapers/MacTahoe-Dark
# papel de parede do MacTahoe (Vince Liuice, CC-BY-SA-4.0): o pacote do tema não o traz
mkdir -p ~/.local/share/wallpapers; cp -r "$HERE/papel-de-parede/." ~/.local/share/wallpapers/
[[ -d /usr/share/plasma/look-and-feel/$PACOTE || -d ~/.local/share/plasma/look-and-feel/$PACOTE ]] || { echo "falta o tema MacTahoe (00-dependencias)"; exit 1; }
lookandfeeltool -a "$PACOTE"
plasma-apply-colorscheme MacTahoeDark >/dev/null || true
plasma-apply-desktoptheme MacTahoe-Dark >/dev/null || true
plasma-apply-cursortheme MacTahoe-dark-cursors >/dev/null || true
kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "$PACOTE"
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum-dark
kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor 0.85
kwriteconfig6 --file kdeglobals --group Icons --key Theme MacTahoe-dark
kwriteconfig6 --file ksplashrc --group KSplash --key Theme "$PACOTE"
for k in font menuFont toolBarFont; do kwriteconfig6 --file kdeglobals --group General --key $k "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; done
kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme __aurorae__svg__MacTahoe-Dark
# botões da janela à direita (#3; no Mac ficam à esquerda): minimizar, maximizar e fechar no canto.
# Se mudar, o botão verde do 27-janelas (VERDE_DIREITA) e os testes (janelas.sh, auditoria.sh) acompanham.
kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
# o módulo do KDE que copia isso para os apps GTK (Firefox, Brave) só relê ao carregar
qdbus6 org.kde.kded6 /kded org.kde.kded6.unloadModule gtkconfig >/dev/null 2>&1 || true
qdbus6 org.kde.kded6 /kded org.kde.kded6.loadModule gtkconfig >/dev/null 2>&1 || true
# papel de parede é do perfil da máquina (~/.config/macos-enhanced/maquina.conf, que nada sobrescreve):
# "tema" usa o do MacTahoe, "manter" não mexe, ou o caminho de uma imagem. Sem o arquivo, ele nasce
# com "manter" num PC que já tinha o tema (o Dock já instalado) e com "tema" num PC novo (#22).
PERFIL=~/.config/macos-enhanced/maquina.conf
if [[ ! -f $PERFIL ]]; then
  mkdir -p "$(dirname "$PERFIL")"
  [[ -f ~/.config/systemd/user/dock.service ]] && PADRAO=manter || PADRAO=tema
  cat > "$PERFIL" <<PERFIL_EOF
# Perfil desta máquina: o que é só deste PC. Instaladores e atualizações leem e nunca sobrescrevem.
# PAPEL_DE_PAREDE: tema (o do MacTahoe), manter (não mexe) ou o caminho de uma imagem
PAPEL_DE_PAREDE=$PADRAO
PERFIL_EOF
fi
PAPEL_DE_PAREDE=$(sed -n 's/^PAPEL_DE_PAREDE=//p' "$PERFIL" | tail -1)
case ${PAPEL_DE_PAREDE:-manter} in
  manter) ;;
  tema) IMAGEM=$FUNDO;;
  *) IMAGEM=${PAPEL_DE_PAREDE/#\~/$HOME};;
esac
if [[ -n ${IMAGEM:-} ]]; then
  plasma-apply-wallpaperimage "$IMAGEM" >/dev/null || true
  kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$IMAGEM"
fi
# o vidro precisa do desfoque e do contraste do próprio KWin
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
# cantos da tela desligados: com a barra em cima e o Dock embaixo, encostar o mouse disparava ações por acidente (#4)
MUDOU=0
for k in TopLeft Top TopRight Right BottomRight Bottom BottomLeft Left; do
  [[ $(kreadconfig6 --file kwinrc --group ElectricBorders --key $k --default None) == None ]] || MUDOU=1
  kwriteconfig6 --file kwinrc --group ElectricBorders --key $k None
done
[[ $(kreadconfig6 --file kwinrc --group Effect-overview --key BorderActivate --default 9) == 9 ]] || MUDOU=1
kwriteconfig6 --file kwinrc --group Effect-overview --key BorderActivate 9
# o mostrador de janelas também tem atalho de canto próprio (no outro notebook ainda abria no canto de cima à esquerda)
for k in BorderActivate BorderActivateAll BorderActivateClass; do
  [[ $(kreadconfig6 --file kwinrc --group Effect-windowview --key $k --default 9) == 9 ]] || MUDOU=1
  kwriteconfig6 --file kwinrc --group Effect-windowview --key $k 9
done
if [[ $MUDOU == 1 ]]; then echo "limpo: cantos da tela desligados"; fi
# sobras de outro tema (CrimsonGlass, #10): scripts do KWin que mexem na opacidade, desligados pelo Id do metadata.json
for d in ~/.local/share/kwin/scripts/*/; do
  [[ -d $d ]] || continue
  n=$(basename "$d")
  case ${n,,} in *opacity*|*crimson*) ;; *) continue;; esac
  ID=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$d/metadata.json" 2>/dev/null || true)
  ID=${ID:-$n}
  if [[ $(kreadconfig6 --file kwinrc --group Plugins --key ${ID}Enabled --default true) != false ]]; then
    kwriteconfig6 --file kwinrc --group Plugins --key ${ID}Enabled false
    # o reconfigure não descarrega um script que já está rodando
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$ID" >/dev/null 2>&1 || true
    echo "limpo: script do KWin $ID (a opacidade das janelas abertas só volta ao reabrir o KWin ou relogar)"
  fi
done
# o efeito better_blur_dx brigava com o blur do KWin, que é o que o vidro usa
if [[ $(kreadconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled) == true ]]; then
  kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled false
  echo "limpo: efeito better_blur_dx"
fi
# regras por app do Kvantum (fizeram o Dolphin ficar translúcido): tira só a seção [Applications]
KV=~/.config/Kvantum/kvantum.kvconfig
if [[ -f $KV ]] && grep -q '^\[Applications\]' "$KV"; then
  awk '/^\[/{skip = ($0 == "[Applications]")} !skip' "$KV" > "$KV.tmp" && mv "$KV.tmp" "$KV"
  echo "limpo: regras de app do Kvantum"
fi
# perfil do Konsole com o esquema do CrimsonGlass volta ao Breeze (escuro); só mexe nos perfis ligados ao Crimson
for p in ~/.local/share/konsole/*.profile; do
  [[ -f $p ]] || continue
  cur=$(sed -n 's/^ColorScheme=//p' "$p" | head -1)
  nome=$(basename "$p"); nome=${nome,,}
  if [[ ${cur,,} == *crimson* || ( $nome == *crimson* && -n $cur && $cur != Breeze ) ]]; then
    sed -i 's/^ColorScheme=.*/ColorScheme=Breeze/' "$p"
    echo "limpo: esquema do Konsole em $(basename "$p")"
  fi
done
# área de trabalho limpa, como a do Mac (o ponto de restauração guarda os widgets que havia)
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript 'desktops().forEach(function (d) { d.widgets().forEach(function (w) { w.remove(); }); });' >/dev/null || true
# CachyOS Hello não abre no início da sessão (continua no menu)
if [[ -e /etc/xdg/autostart/cachyos-hello.desktop || -e ~/.config/autostart/cachyos-hello.desktop ]]; then
  printf '[Desktop Entry]\nType=Application\nName=CachyOS Hello\nHidden=true\n' > ~/.config/autostart/cachyos-hello.desktop
fi
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
# os efeitos só releem os atalhos de canto quando recarregados um a um
for e in overview windowview; do qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect $e >/dev/null 2>&1 || true; done
echo "tema MacTahoe aplicado"
