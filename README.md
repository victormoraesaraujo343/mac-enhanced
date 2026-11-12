# macOS Enhanced

**macOS Enhanced** é o nome da interface; o repositório continua como `redrix-visual-mac`.

O visual e o comportamento do **macOS 27** no KDE Plasma 6 (Wayland), com superfícies mais
escuras que o Liquid Glass. Feito para o HP Elite Dragonfly Chromebook (redrix) com CachyOS, mas
não depende do hardware: roda em qualquer Arch/CachyOS com Plasma 6 (o hardware do Chromebook
fica em [maquina-chromebook-redrix](https://github.com/victormoraesaraujo343/maquina-chromebook-redrix)).

Cada peça foi estudada num Mac de verdade (prints, cliques, medidas), virou uma ficha
(`FICHAS-MAC.md`: "no Mac acontece X → aqui é Y") e é testada com mouse e dedo reais
(`20-testes/`). O inventário completo, com o que falta, está em `INVENTARIO-MAC.md`.

| Pasta | O que é |
|---|---|
| `00-dependencias` | pacotes (pacman + AUR: tema MacTahoe, Panel Colorizer, cantos); `backup-kde.sh` guarda e restaura o KDE de antes |
| `11-ilha` | ilha dinâmica no notch (porte do Vorssaint): música com letras, timer, prateleira, agentes de IA com limites |
| `12-apps` | janela Apps do macOS 27 |
| `13-central-controle` | Central de Controle com submenus, Editar Controles, mixer por app; menus Wi-Fi/Bateria da barra |
| `14-vidro` | módulo QML em C++: desfoque do KWin na forma exata (`AreaDeVidro`), região de entrada (`AreaDeEntrada`), ícones (`Icone`) |
| `15-icones` | ícones Phosphor (o pack aberto mais perto do SF Symbols) |
| `16-barra` | barra de cima: maçã e menu da maçã, Bateria/Wi-Fi/Central em pílulas, relógio |
| `17-alternador` | ⌘Tab |
| `18-animacoes` | efeitos de janela do KWin (abrir, gênio, tela cheia) |
| `19-dock` | Dock com ampliação, menus, pilha de Downloads, Lixo |
| `20-testes` | mouse/teclado/dedo reais, roteiros com PASSOU/FALHOU e medição de fluidez |
| `22-finder` | Dolphin como o Finder |
| `23-ajustes` | Configurações do Sistema como os Ajustes |
| `gerenciar` | comando `macos-enhanced` e a lista das peças (`unidades.conf`) |

## Instalar
```bash
git clone https://github.com/victormoraesaraujo343/redrix-visual-mac ~/Documents/Projetos/redrix-visual-mac
bash ~/Documents/Projetos/redrix-visual-mac/00-dependencias/instalar-dependencias.sh
bash ~/Documents/Projetos/redrix-visual-mac/instalar-tudo.sh
```
Pode ficar em qualquer pasta: os serviços apontam para onde o repo estiver. A configuração
anterior do KDE fica em `~/.config/antes-dock` (só na primeira instalação).

## Dia a dia
```bash
macos-enhanced              # versão, serviços e o que está instalado diferente do repositório
macos-enhanced reiniciar    # barra de cima e tema inteiro, na ordem certa (ou: reiniciar dock)
macos-enhanced consertar    # depois de um git pull: reinstala o que mudou e liga só o que deve
```
O que é só deste PC fica em `~/.config/macos-enhanced/maquina.conf` (por enquanto, o papel de
parede); nenhum instalador sobrescreve. As versões estão em `CHANGELOG.md` e o rumo do projeto
em `ROADMAP.md`.
