#!/usr/bin/env bash
# Instala o visual Mac inteiro, na ordem certa (sem sudo; dependências: 00-dependencias primeiro).
# Pode rodar de novo: cada passo é idempotente. Antes de tudo fica o ponto de restauração original
# (00-dependencias/ponto-de-restauracao.sh), criado só na primeira vez: macos-enhanced restaurar volta a ele.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
R=$(cd "$(dirname "$0")" && pwd)
passo() { echo; echo "==> $1"; shift; "$@"; }
passo "Ponto de restauração (o PC de antes do tema)" bash "$R/00-dependencias/ponto-de-restauracao.sh" primeiro
passo "Ícones Phosphor"          bash "$R/15-icones/instalar-icones.sh"
passo "Módulo de vidro (C++)"    bash "$R/14-vidro/compilar.sh"
passo "Tema, fontes e papel de parede" bash "$R/23-ajustes/instalar-tema.sh"
passo "Ajustes do Sistema"       bash "$R/23-ajustes/instalar-ajustes.sh"
passo "Apps GTK e Firefox com a mesma cara" bash "$R/23-ajustes/apps-gtk.sh"
passo "Central de Controle"      bash "$R/13-central-controle/instalar-central.sh"
passo "Central de Notificações" bash "$R/26-notificacoes/instalar-notificacoes.sh"
passo "Balões de notificação"    bash "$R/26-notificacoes/instalar-baloes.sh"
passo "Barra de cima"            bash "$R/16-barra/instalar-barra.sh"
passo "Apps"                     bash "$R/12-apps/instalar-apps.sh"
passo "Ilha"                     bash "$R/11-ilha/instalar-ilha.sh"
passo "Dock"                     bash "$R/19-dock/instalar-dock.sh"
passo "Alternador ⌘Tab"          bash "$R/17-alternador/instalar-alternador.sh"
passo "Animações"                bash "$R/18-animacoes/aplicar-animacoes.sh"
passo "Dolphin como Finder"      bash "$R/22-finder/instalar-finder.sh"
passo "Indicador de volume/brilho" bash "$R/25-hud/instalar-hud.sh"
passo "Janelas (⌘W/⌘Q, folhas, botão verde)" bash "$R/27-janelas/instalar-janelas.sh"
passo "Spotlight (⌘Espaço)"       bash "$R/30-spotlight/instalar-spotlight.sh"
passo "Sons do sistema"          bash "$R/31-sons/instalar-sons.sh"
passo "Sessão (um processo para HUD, menu verde, Apps e Spotlight)" bash "$R/32-sessao/instalar-sessao.sh"
passo "Repouso leve (monitor externo)" bash "$R/34-repouso/instalar-repouso.sh"
passo "Tela de bloqueio"         bash "$R/28-bloqueio/instalar-bloqueio.sh"
passo "Comando macos-enhanced e conferência final" bash "$R/gerenciar/instalar-gerenciar.sh"
# gestos são do touchpad (a regra de udev pede sudo); sem touchpad, não há o que instalar
if grep -qi touchpad /proc/bus/input/devices; then
  passo "Gestos (pede sudo 1x)"  bash "$R/24-gestos/instalar-gestos.sh"
fi
echo; echo "tela de login (pede sudo): bash $R/29-login/instalar-login.sh"
echo "pronto. Estado do tema: macos-enhanced status"
