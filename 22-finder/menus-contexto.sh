#!/usr/bin/env bash
# Menus de contexto mais perto dos do Mac (sem sudo):
# - arquivos: tira "Atividades" (não existe no Mac); o resto já corresponde ao Finder
#   (Abrir com, Mover para Lixeira, Renomear, Comprimir, Visualização Rápida, Etiquetas,
#   Compartilhar, Obter Informações);
# - Mesa: tira "Configurações da tela" (no Mac não está no menu da Mesa); ficam Criar novo,
#   Colar, Ícones (Ordenar/Organizar), Editar (widgets) e Área de trabalho e papel de parede.
set -euo pipefail
kwriteconfig6 --file kservicemenurc --group Show --key kactivitymanagerd_fileitem_linking_plugin false
for c in 0 1; do
  kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group ActionPlugins --group "$c" --group "RightButton;NoModifier" --key _display_settings false
done
echo "menus de contexto ajustados (a Mesa relê no próximo início do plasmashell)"
