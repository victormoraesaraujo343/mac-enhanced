#!/usr/bin/env bash
# Pontos de restauração do Mac Enhanced: guardam o PC como estava para poder voltar.
#   ponto-de-restauracao.sh criar [rótulo] [--sistema]   cria um ponto agora
#   ponto-de-restauracao.sh primeiro [--sistema]         cria o ponto "original" se ainda não existe
#   ponto-de-restauracao.sh listar                       mostra os pontos
#   ponto-de-restauracao.sh restaurar [ponto]            volta para um ponto (sem nome: o original)
#
# Cada ponto (em ~/.local/share/macos-enhanced/pontos/<data>-<rótulo>/) guarda:
#   kde.tar.gz     a aparência e os atalhos do KDE, do Dolphin, do Konsole, do GTK e do Firefox
#   presentes.txt  o que foi guardado (ao voltar, é trocado inteiro)
#   ausentes.txt   o que ainda não existia (ao voltar, sai do caminho; nada é apagado)
#   pacotes.txt    os pacotes instalados (ao voltar, mostra os que entraram depois)
#   sistema.txt    a foto do sistema inteiro, se houver snapper (btrfs) ou Timeshift (--sistema)
#   info.txt       quando, de que versão do tema e de que Plasma
# O ponto "original" (o primeiro, antes de qualquer coisa do tema) nunca é apagado; dos outros
# ficam os 8 mais novos. Voltar cria antes um ponto "antes-de-restaurar": dá para desfazer a volta.
# Um ponto só aparece quando está completo (é montado com outro nome e renomeado no fim).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo (o script chama o sudo só para a foto do sistema)"; exit 1; }
PONTOS=~/.local/share/macos-enhanced/pontos
ANTIGO=~/redrix-antes          # onde o backup-kde.sh guardava (versões até 0.5.9)
GUARDAR=8                      # além do original
AQUI=$(cd "$(dirname "$0")/.." && pwd)
SERVICOS_ANTIGOS="dock ilha ilha-dados selos baloes notificacoes-registro redrix-sessao hud-ouvinte gestos hud menu-verde apps spotlight foco redrix-eq lixeira.path lixeira"

ARQUIVOS=(
  .config/kdeglobals .config/kwinrc .config/kwinrulesrc .config/plasmarc .config/plasmashellrc
  .config/plasma-org.kde.plasma.desktop-appletsrc .config/kglobalshortcutsrc .config/khotkeysrc
  .config/kcminputrc .config/kscreenlockerrc .config/ksplashrc .config/krunnerrc .config/ksmserverrc
  .config/kxkbrc .config/breezerc .config/dolphinrc .config/konsolerc .config/plasmaparc
  .config/plasma_workspace.notifyrc .config/plasmanotifyrc .config/powerdevilrc .config/touchpadxlibinputrc
  .config/gtk-3.0 .config/gtk-4.0 .config/Kvantum .config/autostart .config/xsettingsd .config/fontconfig
  .local/share/kwin .local/share/plasma .local/share/color-schemes .local/share/aurorae .local/share/konsole
  .local/share/kservices5 .local/share/kxmlgui5 .local/share/dolphin .local/share/icons .local/share/fonts
  .local/share/sounds .local/share/wallpapers .local/share/kio/servicemenus
)
# a lista do backup-kde.sh antigo: no backup migrado, o que dela faltava não existia antes do tema
ARQUIVOS_ANTIGOS=(
  .config/kdeglobals .config/kwinrc .config/kwinrulesrc .config/plasmarc .config/plasmashellrc
  .config/plasma-org.kde.plasma.desktop-appletsrc .config/kglobalshortcutsrc .config/kcminputrc
  .config/kscreenlockerrc .config/ksplashrc .config/krunnerrc .config/ksmserverrc .config/dolphinrc
  .config/konsolerc .config/plasmaparc .config/plasma_workspace.notifyrc .config/plasmanotifyrc
  .config/gtk-3.0 .config/gtk-4.0 .config/Kvantum .config/autostart .config/xsettingsd
  .local/share/kwin .local/share/plasma .local/share/color-schemes .local/share/aurorae .local/share/konsole
  .local/share/kservices5 .local/share/kxmlgui5 .local/share/dolphin
)

erro() { echo "$*" >&2; exit 1; }
original() { ls -d "$PONTOS"/*-original 2>/dev/null | head -1 || true; }
# o que um kde.tar.gz guarda, no nível da lista (para trocar a pasta inteira, não só os arquivos)
presentes_do_tar() {
  tar -tzf "$1" | sed 's|/$||' | sort -u | awk -v l="${ARQUIVOS[*]}" 'BEGIN{n=split(l,a," "); for(i=1;i<=n;i++) q[a[i]]=1}
    ($0 in q) || /(^|\/)(user\.js|chrome)$/ && /firefox/'
}
# perfis do Firefox (pastas com prefs.js), relativos à pasta pessoal
perfis_firefox() { (cd ~ && find .mozilla/firefox .config/mozilla/firefox -maxdepth 2 -name prefs.js -printf '%h\n' 2>/dev/null) || true; }

# serviços do tema, para desligar antes de voltar (a lista de peças, mais os antigos)
servicos_do_tema() {
  local conf=$AQUI/gerenciar/unidades.conf
  if [[ -f $conf ]]; then grep -vE '^[[:space:]]*(#|$)' "$conf" | awk '{print $1}'; fi
  printf '%s\n' $SERVICOS_ANTIGOS
}

# foto do sistema inteiro; imprime "snapper <nº>", "timeshift <data>" ou "nenhuma…"
foto_do_sistema() {
  local desc=$1 num
  if command -v snapper >/dev/null && sudo snapper list-configs 2>/dev/null | grep -qw root; then
    if num=$(sudo snapper -c root create --description "$desc" --userdata important=yes --print-number) && [[ $num =~ ^[0-9]+$ ]]; then
      echo "snapper $num"; return 0
    fi
    echo "nenhuma (o snapper falhou)"; return 0
  elif command -v timeshift >/dev/null; then
    if sudo timeshift --create --scripted --comments "$desc" >/dev/null 2>&1; then
      echo "timeshift $(date '+%Y-%m-%d %H:%M')"; return 0
    fi
    echo "nenhuma (o Timeshift falhou; ele já foi configurado?)"; return 0
  fi
  echo "nenhuma"
}

# só os mais novos além do original; nunca o que for passado em $1 (o ponto para onde se volta)
podar() {
  local poupar=${1:-}
  ls -d "$PONTOS"/*/ 2>/dev/null | sed 's|/$||' | { grep -v -- '-original$' || true; } \
    | { grep -vxF -- "${poupar:-/nada}" || true; } | sort | head -n -"$GUARDAR" | xargs -r rm -rf
}

# monta o ponto numa pasta temporária e só renomeia quando tudo deu certo; imprime a pasta final
TMP_PONTO=
limpar() { [[ -n $TMP_PONTO && -d $TMP_PONTO ]] && rm -rf "$TMP_PONTO"; return 0; }
trap limpar EXIT
cmd_criar() {   # rótulo [--sistema] [nao-podar]
  local rotulo=${1:-manual} sistema=${2:-} podar_depois=${3:-sim} final f p
  rotulo=${rotulo//[^a-zA-Z0-9._-]/-}
  final=$PONTOS/$(date +%Y%m%d-%H%M%S)-$rotulo
  [[ -e $final ]] && final=$final-$$
  mkdir -p "$PONTOS"; TMP_PONTO=$(mktemp -d "$PONTOS/.montando.XXXX")
  cd ~
  local lista=() ausentes=()
  for f in "${ARQUIVOS[@]}"; do if [[ -e $f || -L $f ]]; then lista+=("$f"); else ausentes+=("$f"); fi; done
  # Firefox: o que o apps-gtk.sh muda (user.js e chrome/ de cada perfil)
  while IFS= read -r p; do
    [[ -n $p ]] || continue
    for f in "$p/user.js" "$p/chrome"; do if [[ -e $f ]]; then lista+=("$f"); else ausentes+=("$f"); fi; done
  done < <(perfis_firefox)
  if ((${#lista[@]})); then tar -czf "$TMP_PONTO/kde.tar.gz" "${lista[@]}"; else tar -czf "$TMP_PONTO/kde.tar.gz" -T /dev/null; fi
  tar -tzf "$TMP_PONTO/kde.tar.gz" >/dev/null   # confere que o arquivo abre
  printf '%s\n' "${lista[@]}" > "$TMP_PONTO/presentes.txt"
  printf '%s\n' "${ausentes[@]}" > "$TMP_PONTO/ausentes.txt"
  pacman -Qqe > "$TMP_PONTO/pacotes.txt" 2>/dev/null || true
  {
    echo "quando: $(date '+%d/%m/%Y %H:%M')"
    echo "rótulo: $rotulo"
    echo "tema: $(cut -f3 "$AQUI/.versao" 2>/dev/null || true)"
    echo "plasma: $(plasmashell --version 2>/dev/null || echo '?')"
  } > "$TMP_PONTO/info.txt"
  if [[ $sistema == --sistema ]]; then
    echo "foto do sistema inteiro (pede a senha do sudo)…" >&2
    foto_do_sistema "Mac Enhanced: $rotulo" > "$TMP_PONTO/sistema.txt"
  else
    echo "nenhuma" > "$TMP_PONTO/sistema.txt"
  fi
  mv "$TMP_PONTO" "$final"; TMP_PONTO=
  [[ $podar_depois == sim ]] && podar
  echo "ponto criado: $(basename "$final") ($(du -sh "$final" | cut -f1); sistema: $(cat "$final/sistema.txt"))" >&2
  echo "$final"
}

cmd_primeiro() {
  [[ -n $(original) ]] && { echo "ponto original já existe: $(basename "$(original)")"; return 0; }
  # quem instalou antes desta versão tem o backup antigo: ele é o estado original de verdade
  local velho; velho=$(ls "$ANTIGO"/*.tar.gz 2>/dev/null | head -1 || true)
  if [[ -n $velho ]]; then
    tar -tzf "$velho" >/dev/null || erro "o backup antigo $velho não abre"
    local final=$PONTOS/$(basename "$velho" .tar.gz)00-original f
    mkdir -p "$PONTOS"; TMP_PONTO=$(mktemp -d "$PONTOS/.montando.XXXX")
    cp "$velho" "$TMP_PONTO/kde.tar.gz"
    presentes_do_tar "$velho" > "$TMP_PONTO/presentes.txt"
    for f in "${ARQUIVOS_ANTIGOS[@]}"; do grep -qxF -- "$f" "$TMP_PONTO/presentes.txt" || echo "$f"; done > "$TMP_PONTO/ausentes.txt"
    echo "nenhuma" > "$TMP_PONTO/sistema.txt"
    echo "quando: $(date -r "$velho" '+%d/%m/%Y %H:%M') (backup antigo de $ANTIGO)" > "$TMP_PONTO/info.txt"
    mv "$TMP_PONTO" "$final"; TMP_PONTO=
    echo "ponto original trazido do backup antigo: $(basename "$final")"; return 0
  fi
  cmd_criar original "${1:-}" nao >/dev/null
}

cmd_listar() {
  local d
  ls -d "$PONTOS"/*/ >/dev/null 2>&1 || { echo "nenhum ponto de restauração"; return 0; }
  for d in "$PONTOS"/*/; do
    d=${d%/}
    printf '%-34s %s  sistema: %s\n' "$(basename "$d")" "$(sed -n 's/^quando: //p' "$d/info.txt" 2>/dev/null)" "$(cat "$d/sistema.txt" 2>/dev/null)"
  done
}

cmd_restaurar() {
  local dir=
  if [[ -n ${1:-} ]]; then
    if [[ -d $PONTOS/$1 ]]; then dir=$PONTOS/$1
    else dir=$(ls -d "$PONTOS"/*"$1"*/ 2>/dev/null | sed 's|/$||' | sort | tail -1 || true); fi   # o mais novo
  else dir=$(original); fi
  [[ -n $dir && -f $dir/kde.tar.gz ]] || erro "ponto não encontrado (veja os pontos com: macos-enhanced pontos)"
  echo "voltando para $(basename "$dir")"

  # 1) abre o ponto numa pasta à parte: se o arquivo estiver estragado, nada foi mexido ainda
  local novo; novo=$(mktemp -d "$PONTOS/.voltando.XXXX"); TMP_PONTO=$novo
  tar -xzf "$dir/kde.tar.gz" -C "$novo" || erro "o arquivo do ponto não abre; nada foi mudado"
  # 2) guarda o estado de agora (sem podar, para não apagar o ponto de destino)
  # (outro processo: aqui dentro de um "||" o set -e não valeria e uma falha passaria despercebida)
  bash "$0" criar antes-de-restaurar --sem-podar || erro "não consegui guardar o estado de agora; nada foi mudado"
  TMP_PONTO=   # daqui em diante a pasta não é apagada sozinha: o que não foi trocado continua nela
  echo "  (o estado de agora ficou no ponto antes-de-restaurar)"
  # 3) desliga o tema e para o que reescreve a configuração ao sair (barra e atalhos globais)
  systemctl --user disable -q --now macos-enhanced.target 2>/dev/null || true
  local s; for s in $(servicos_do_tema); do
    [[ $s == *.* ]] || s=$s.service
    systemctl --user disable -q --now "$s" 2>/dev/null || true
    rm -f ~/.config/systemd/user/"$s"
  done
  rm -f ~/.config/systemd/user/macos-enhanced.target
  systemctl --user unmask plasma-krunner.service 2>/dev/null || true
  rm -f ~/.config/systemd/user/plasma-krunner.service
  systemctl --user stop plasma-plasmashell.service plasma-kglobalaccel.service 2>/dev/null || true
  # 4) troca: o que estava no lugar vai para uma pasta dentro do ponto (nada é apagado)
  local fora f; fora=$dir/tirados-$(date +%Y%m%d-%H%M%S)
  while IFS= read -r f; do
    [[ -n $f && $f != /* && $f != *..* ]] || continue
    if [[ -e ~/$f || -L ~/$f ]]; then mkdir -p "$fora/$(dirname "$f")"; mv ~/"$f" "$fora/$f"; fi
    if [[ -e $novo/$f || -L $novo/$f ]]; then mkdir -p ~/"$(dirname "$f")"; mv "$novo/$f" ~/"$f"; fi
  done < <(sort -u "$dir/ausentes.txt" "$dir/presentes.txt" 2>/dev/null || presentes_do_tar "$dir/kde.tar.gz")
  # 5) liga de novo a barra e os atalhos do KDE com a configuração restaurada
  systemctl --user daemon-reload
  systemctl --user start plasma-kglobalaccel.service plasma-plasmashell.service 2>/dev/null || true
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  rm -rf "$novo"
  podar "$dir"
  echo "pronto: saia e entre na sessão para valer tudo"
  echo "  (o que estava no lugar ficou em $fora)"
  # pacotes que entraram depois do ponto
  if [[ -s $dir/pacotes.txt ]]; then
    local novos; novos=$(comm -13 <(sort "$dir/pacotes.txt") <(pacman -Qqe 2>/dev/null | sort) | tr '\n' ' ' || true)
    if [[ -n ${novos// } ]]; then echo; echo "pacotes instalados depois do ponto (tire se quiser):"; echo "  sudo pacman -Rns $novos"; fi
  fi
  local tipo num; read -r tipo num < "$dir/sistema.txt" || true
  case $tipo in
    snapper) [[ $num =~ ^[0-9]+$ ]] && { echo; echo "há uma foto do sistema inteiro (snapper nº $num). Para voltar tudo, escolha-a no"
             echo "  menu de boot ou no Btrfs Assistant, ou: sudo snapper rollback $num e reinicie"; };;
    timeshift) echo; echo "há uma foto do sistema inteiro no Timeshift ($num). Para voltar tudo: sudo timeshift --restore";;
  esac
}

case ${1:-} in
  criar)     shift; r=manual; s=; p=sim
             for a in "$@"; do case $a in --sistema) s=$a;; --sem-podar) p=nao;; *) r=$a;; esac; done
             [[ $r == *original ]] && r=$r-manual   # "original" é só o primeiro
             cmd_criar "$r" "$s" "$p" >/dev/null;;
  primeiro)  shift; cmd_primeiro "${1:-}";;
  listar)    cmd_listar;;
  restaurar) shift; cmd_restaurar "${1:-}";;
  *) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 2;;
esac
