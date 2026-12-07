# Mac Enhanced

O visual e o comportamento do **macOS 27** no **KDE Plasma 6** (Wayland), com superfícies mais
escuras que o Liquid Glass. Barra de cima, Dock, ilha dinâmica, Central de Controle, Spotlight,
⌘Tab, notificações, tela de bloqueio e gestos, cada peça estudada num Mac de verdade (prints,
cliques, medidas) e testada com mouse, teclado e dedo reais.

Feito num Chromebook (HP Elite Dragonfly) com CachyOS, mas não depende do hardware: roda em
qualquer Arch ou CachyOS com Plasma 6. Funciona com mouse, touchpad e tela de toque.

> Projeto pessoal, sem ligação com a Apple. Nada aqui é copiado da Apple: ícones, sons e desenhos
> são abertos ou feitos do zero (veja [Créditos](#créditos)).

- [Instalar](#instalar)
- [Pontos de restauração](#pontos-de-restauração) (como voltar ao PC de antes)
- [Dia a dia](#dia-a-dia)
- [O que tem dentro](#o-que-tem-dentro)
- [Créditos e licença](#créditos)

## Instalar

**Precisa de:** Arch ou CachyOS com KDE Plasma 6 na sessão Wayland (a padrão do CachyOS com KDE),
internet e a senha do sudo.

**Antes de mudar qualquer coisa, a instalação cria um ponto de restauração**, então dá para voltar
ao PC exatamente como estava. Se o disco for btrfs com snapper (o padrão do CachyOS quando se
escolhe btrfs) ou tiver o Timeshift, entra também uma foto do sistema inteiro. Sem nenhum dos
dois, o script avisa e pergunta se segue.

1. Baixar:
   ```bash
   sudo pacman -S --needed git
   git clone https://github.com/victormoraesaraujo343/redrix-visual-mac ~/mac-enhanced
   cd ~/mac-enhanced
   ```
2. Instalar os pacotes que o tema usa (cria o ponto de restauração original primeiro):
   ```bash
   bash 00-dependencias/instalar-dependencias.sh
   ```
3. Instalar o tema (baixa a última versão publicada e liga tudo):
   ```bash
   bash gerenciar/macos-enhanced instalar
   ```
4. Sair da sessão e entrar de novo.

Opcional: a tela de login com a mesma cara (pede sudo): `bash 29-login/instalar-login.sh`.

Depois disso o comando `macos-enhanced` fica disponível no terminal. A pasta baixada serve só para
editar: o tema roda de uma cópia instalada em `~/.local/share/macos-enhanced`.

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

O que é só deste PC fica em `~/.config/macos-enhanced/maquina.conf`: `CANAL=estavel` (só versões
publicadas, o padrão) ou `teste` (o que está no main), e `PAPEL_DE_PAREDE`. Nenhuma atualização
sobrescreve esse arquivo.

## O que tem dentro

Cada pasta é uma peça, com o próprio README e um instalador. `FICHAS-MAC.md` diz, peça por peça,
"no Mac acontece X → aqui é Y"; `INVENTARIO-MAC.md` lista o que já existe e o que falta;
`ROADMAP.md` é o rumo; `CHANGELOG.md`, o que mudou em cada versão.

| Pasta | O que é |
|---|---|
| `00-dependencias` | pacotes (pacman + AUR: tema MacTahoe, Panel Colorizer, cantos) e os pontos de restauração |
| `11-ilha` | ilha dinâmica no alto da tela: música com letras, timer, prateleira, limites dos agentes de IA |
| `12-apps` | janela Apps do macOS 27 |
| `13-central-controle` | Central de Controle com submenus, Editar Controles, mixer por app; menus Wi-Fi e Bateria |
| `14-vidro` | módulo QML em C++: desfoque do KWin na forma exata, região de entrada, ícones |
| `15-icones` | ícones Phosphor (o pacote aberto mais perto do SF Symbols) |
| `16-barra` | barra de cima: menu da maçã, Bateria, Wi-Fi e Central em pílulas, relógio |
| `17-alternador` | ⌘Tab |
| `18-animacoes` | efeitos de janela do KWin (abrir, gênio, tela cheia) |
| `19-dock` | Dock com ampliação, menus, pilha de Downloads, Lixo |
| `20-testes` | testes com mouse, teclado e dedo reais (PASSOU/FALHOU) e medição de fluidez |
| `22-finder` | Dolphin como o Finder, com Visualização Rápida |
| `23-ajustes` | Configurações do Sistema como os Ajustes; tema, fontes, papel de parede, apps GTK e Firefox |
| `24-gestos` | gestos do Mac no touchpad e na tela de toque |
| `25-hud` | indicador de volume e brilho |
| `26-notificacoes` | balões e Central de Notificações |
| `27-janelas` | ⌘W/⌘Q, folhas, menu do botão verde, cantos arredondados |
| `28-bloqueio` | tela de bloqueio |
| `29-login` | tela de login (SDDM) |
| `30-spotlight` | Spotlight (⌘Espaço) |
| `31-sons` | sons do sistema, sintetizados (nada copiado da Apple) |
| `32-sessao` | um processo só para HUD, menu verde, Apps e Spotlight (economiza memória) |
| `33-ponte` | mouse e teclado passando entre dois computadores pela borda da tela |
| `34-repouso` | tela escurece antes de desligar o monitor externo, volta na hora |
| `gerenciar` | o comando `macos-enhanced` e a lista das peças (`unidades.conf`) |
| `laboratorio` | páginas para decidir visual e comportamento antes de levar para o sistema |

## Créditos

- **Ilha:** recriação para o KDE da ilha do [Vorssaint](https://github.com/vorssaint/vorssaint-utils) (GPL-3.0).
- **Tema, ícones e papéis de parede:** [MacTahoe](https://github.com/vinceliuice/MacTahoe-kde), de vinceliuice.
- **Firefox:** estilo baseado no [WhiteSur Firefox](https://github.com/vinceliuice/WhiteSur-gtk-theme) (MIT).
- **Ícones dos controles:** [Phosphor](https://phosphoricons.com) (MIT).
- **Ponte:** [Lan Mouse](https://github.com/feschber/lan-mouse) (GPL-3.0).
- **Fonte:** [Inter](https://rsms.me/inter) (OFL).

## Licença

[GPL-3.0](LICENSE). macOS e Mac são marcas da Apple Inc.; este projeto não tem ligação com ela.

## Publicar uma versão

Commit no main, linha no `CHANGELOG.md` e `git tag -a vX.Y.Z` (os PCs no canal estável pegam a
versão no próximo `macos-enhanced atualizar`).
