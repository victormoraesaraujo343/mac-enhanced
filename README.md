# Mac Enhanced

Visual e comportamento do macOS no KDE Plasma 6 (Wayland): barra de cima, Dock, ilha dinâmica,
Central de Controle, Spotlight, ⌘Tab, notificações, tela de bloqueio e gestos. Funciona com mouse,
touchpad e tela de toque.

Sem ligação com a Apple. Ícones, sons e desenhos são abertos ou feitos do zero.

## Requisitos
Arch ou CachyOS com KDE Plasma 6 na sessão Wayland.

## Instalar
```bash
git clone https://github.com/victormoraesaraujo343/mac-enhanced ~/mac-enhanced
cd ~/mac-enhanced
bash 00-dependencias/instalar-dependencias.sh
bash gerenciar/macos-enhanced instalar
```
Depois, saia da sessão e entre de novo.

Antes de mudar qualquer coisa, a instalação cria um **ponto de restauração** com a configuração do
KDE e a lista de pacotes. Se o sistema tiver snapper ou Timeshift, o ponto também guarda uma foto
do sistema inteiro.

## Voltar ao que era antes
```bash
macos-enhanced desinstalar           # desliga o tema e volta ao PC de antes
macos-enhanced pontos                # lista os pontos de restauração
macos-enhanced restaurar <ponto>     # volta para um ponto específico
```
Nada é apagado: o que estava no lugar fica guardado dentro do ponto.

## Uso
```bash
macos-enhanced              # estado do tema
macos-enhanced atualizar    # instala a versão nova (cria um ponto antes)
macos-enhanced voltar       # volta para a versão anterior do tema
macos-enhanced reiniciar    # reinicia o tema
```

## Créditos
[Vorssaint](https://github.com/vorssaint/vorssaint-utils) (ilha),
[MacTahoe](https://github.com/vinceliuice/MacTahoe-kde) (tema e papéis de parede),
[WhiteSur](https://github.com/vinceliuice/WhiteSur-gtk-theme) (Firefox),
[Phosphor](https://phosphoricons.com) (ícones),
[Lan Mouse](https://github.com/feschber/lan-mouse) e [Inter](https://rsms.me/inter).

## Licença
[GPL-3.0](LICENSE). macOS e Mac são marcas da Apple Inc.
