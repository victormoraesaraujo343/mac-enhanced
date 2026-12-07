# Mac Enhanced

**Mac Enhanced** é o nome da interface; o repositório continua como `redrix-visual-mac`.

O visual e o comportamento do **macOS 27** no KDE Plasma 6 (Wayland), com superfícies mais
escuras que o Liquid Glass. Feito para o HP Elite Dragonfly Chromebook (redrix) com CachyOS, mas
não depende do hardware: roda em qualquer Arch/CachyOS com Plasma 6 (o hardware do Chromebook
fica em [maquina-chromebook-redrix](https://github.com/victormoraesaraujo343/maquina-chromebook-redrix)).

Cada peça foi estudada num Mac de verdade (prints, cliques, medidas), virou uma ficha
(`FICHAS-MAC.md`: "no Mac acontece X → aqui é Y") e é testada com mouse e dedo reais
(`20-testes/`). O inventário completo, com o que falta, está em `INVENTARIO-MAC.md`.

| Pasta | O que é |
|---|---|
| `00-dependencias` | pacotes (pacman + AUR: tema MacTahoe, Panel Colorizer, cantos); `ponto-de-restauracao.sh` guarda o PC de antes e volta para ele |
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

**Precisa de:** Arch ou CachyOS com KDE Plasma 6 na sessão Wayland (a padrão do CachyOS com KDE),
internet e a senha do sudo. O repositório é privado: a conta do GitHub precisa ter acesso a ele.

**Antes de tudo, a instalação cria um ponto de restauração** (veja abaixo), então dá para voltar ao
PC exatamente como estava. Se o disco for btrfs com snapper (o padrão do CachyOS quando se escolhe
btrfs) ou tiver o Timeshift, entra também uma foto do sistema inteiro. Sem nenhum dos dois, o script
avisa e pergunta se segue.

1. Entrar no GitHub pelo terminal (uma vez por PC):
   ```bash
   sudo pacman -S --needed git github-cli && gh auth login && gh auth setup-git
   ```
2. Baixar o tema:
   ```bash
   git clone https://github.com/victormoraesaraujo343/redrix-visual-mac ~/Documents/Projetos/redrix-visual-mac
   cd ~/Documents/Projetos/redrix-visual-mac
   ```
3. Instalar os pacotes que o tema usa (cria o ponto de restauração original primeiro):
   ```bash
   bash 00-dependencias/instalar-dependencias.sh
   ```
4. Instalar o tema (baixa a última versão estável e liga tudo):
   ```bash
   bash gerenciar/macos-enhanced instalar
   ```
5. Sair da sessão e entrar de novo. A tela de login com a mesma cara é opcional e pede sudo:
   `bash 29-login/instalar-login.sh`.

Depois disso o comando `macos-enhanced` fica disponível no terminal. A pasta clonada vira só para
editar: o tema roda de uma cópia instalada.

## Pontos de restauração
Um ponto guarda a aparência e os atalhos do KDE (e do Dolphin, Konsole, GTK e Firefox), a lista de
pacotes e, quando há snapper ou Timeshift, uma foto do sistema inteiro. Ficam em
`~/.local/share/macos-enhanced/pontos`.

- **original**: criado na instalação, antes de qualquer mudança. Nunca é apagado.
- **antes-vX.Y.Z**: criado sozinho antes de cada `macos-enhanced atualizar`.
- **antes-de-restaurar**: criado ao voltar para um ponto, para poder desfazer a volta.
- Dos que não são o original, ficam os 8 mais novos.

```bash
macos-enhanced pontos                # lista os pontos
macos-enhanced ponto meu-rotulo      # cria um agora (--sistema: com a foto do sistema inteiro)
macos-enhanced restaurar             # volta para o original (o PC de antes do tema)
macos-enhanced restaurar antes-v0.5  # volta para outro ponto
macos-enhanced desinstalar           # desliga o tema e volta para o original
```
Ao voltar, nada é apagado: o que estava no lugar vai para uma pasta dentro do ponto. A barra e os
atalhos do KDE são parados durante a troca, para não regravarem a configuração antiga por cima. O comando
mostra os pacotes instalados depois do ponto (para tirar, se quiser) e, se houver foto do
sistema, como voltar o sistema inteiro (pelo menu de boot ou `sudo snapper rollback <nº>`).

## Dia a dia
O tema roda de uma versão instalada (`~/.local/share/macos-enhanced/atual`), não desta pasta.
```bash
macos-enhanced              # versão, canal, serviços e o que está diferente do esperado
macos-enhanced atualizar    # versão nova do canal: aplica só o que mudou; se não subir, volta sozinho
macos-enhanced voltar       # volta para a versão anterior
macos-enhanced reiniciar    # barra de cima e tema inteiro, na ordem certa (ou: reiniciar dock)
macos-enhanced consertar    # reinstala o que está diferente e desliga serviços em dobro
macos-enhanced conferir     # testes com mouse/dedo reais e prints comparados com a versão anterior
macos-enhanced desenvolver  # roda direto desta pasta para editar e ver na hora (sair: atualizar)
```

O que é só deste PC fica em `~/.config/macos-enhanced/maquina.conf`: `CANAL=estavel` (versões
marcadas) ou `teste` (o main) e `PAPEL_DE_PAREDE`. Nenhuma atualização sobrescreve. Publicar uma
versão: commit no main, linha no `CHANGELOG.md` e `git tag -a vX.Y.Z`. O rumo do projeto está
em `ROADMAP.md`.
