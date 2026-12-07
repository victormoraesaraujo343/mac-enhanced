# Versões

Cada versão em poucas linhas: o que muda para quem usa.

## v0.6.0 (07/12/2026)
- Ponto de restauração antes de aplicar: a instalação guarda o PC como estava (aparência e atalhos do
  KDE, Firefox, lista de pacotes e, com snapper ou Timeshift, o sistema inteiro) antes de mudar qualquer
  coisa. Cada atualização também cria um ponto antes de aplicar.
- `macos-enhanced pontos`, `ponto` e `restaurar` para ver, criar e voltar; voltar nunca apaga nada e
  guarda o estado de agora, então dá para desfazer a volta. `desinstalar` volta ao ponto original.
- Instruções de instalação passo a passo no README.

## v0.5.9 (06/12/2026)
- Apps: botão direito num aplicativo (ou segurar o dedo) abre um menu com as ações do app, Manter no
  Dock, Colocar na Mesa, Abrir ao Iniciar Sessão, Mostrar no Dolphin e Desinstalar (#59).
- Desinstalar funciona com Flatpak, AppImage, pacote do sistema e jogo da Steam, e mostra antes o que
  sai junto. Atalho de jogo é só removido, sem mexer no programa que o abre.

## v0.5.8 (04/12/2026)
- Dock chamado pelo dedo não fica mais preso na tela quando você segue no mouse: recolhe quando o mouse
  sai dele ou sozinho, depois de 6 segundos sem uso. Antes só outro toque na tela o soltava.

## v0.5.7 (02/12/2026)
- Equalizador da ilha: o KDE não avisa mais "microfone em uso" a cada música. Ele sempre leu só o som
  que está tocando, mas o KDE contava essa leitura como microfone.

## v0.5.6 (02/12/2026)
- Menu do Dock (clique direito): a seta que aponta para o ícone agora é parte do cartão, com a mesma
  cor, contorno e desfoque, e não encosta mais no Dock. Antes era um quadrado girado atrás do menu.

## v0.5.5 (18/11/2026)
- Dock com dois monitores (#35): na tela que não começa no canto de cima à esquerda (notebook
  embaixo do monitor) ele não percebia a janela por cima e ficava sempre à vista.

## v0.5.4 (17/11/2026)
- Cantos da tela desligados de vez (#4): o mostrador de janelas ainda abria ao encostar o mouse
  no canto de cima à esquerda (visto com monitor externo em cima do notebook).

## v0.5.3 (17/11/2026)
- `macos-enhanced` funciona em PC cujo git recusa repositório sem pasta de trabalho
  (`safe.bareRepository=explicit`, como no outro notebook): instalar e atualizar paravam em
  "não consegui buscar no GitHub".

## v0.5.2 (16/11/2026)
- Repouso leve (#45): em computador com monitor externo, aos 10 min parado a tela fica preta com o
  brilho em 0, sem desligar o monitor, e volta na hora ao mexer. O monitor só desliga aos 30 min.
- Sem o "escurecer" antes de apagar em computador com monitor externo: no PowerDevil 6.8 ele às
  vezes ficava preso em 30% depois de a tela voltar (#46).
- Mais leve (#47): o ponto pulsando de agente trabalhando, o balanço do download e o equalizador
  faziam a ilha redesenhar a cada quadro do monitor (165 por segundo no PC). Agora vão a 25–30
  quadros: com um agente trabalhando, ilha + KWin caem de ~12% para ~5,5% de um núcleo.
  O balanço da seta de download passa a aparecer (antes a âncora segurava o ícone parado).
- `20-testes/consumo.py`: memória, CPU e GPU de cada peça, para comparar versões.
- Tecla Super sozinha abre o Apps pelo atalho global do Plasma 6, também em PC sem keyd (#5).

## v0.5.1 (12/11/2026)
- Corrige quedas: a capa da música (Ilha, Central) usava um efeito de máscara que derrubava o
  processo quando a escala da tela mudava; com a Central carregada no redrix-sessao, abrir a Central
  derrubava a sessão inteira. A capa agora é desenhada num Canvas (com placa de vídeo ou por software).
- Squircle aceita uma imagem como preenchimento (`preenchimento`).

## v0.5.0 (12/11/2026)
Mais iPad no Mac: painéis que seguem o dedo.
- Deslizar o dedo para baixo do canto de cima à direita abre a Central de Controle (#38); do resto
  do topo, a Central de Notificações (#39); no meio da Mesa, o Spotlight (#40, nunca em cima de uma
  janela). O painel segue o dedo, um peteleco abre, soltar cedo e devagar volta.
- Dock pelo dedo segue o dedo a 60 quadros (antes ~25 puxado devagar), termina com o embalo do
  dedo; com o dedo não liga mais a ampliação, toque curto sempre abre (#37).
- Pilha de Downloads: arrastar o arquivo para o navegador, o Dolphin ou a Mesa, com mouse ou dedo (#1).
- Modo tablet (#41): aparelho dobrado deixa o Dock com ícones maiores e sem ampliação, e as pílulas
  da barra mais largas.
- Central de Controle e de Notificações ficam carregadas no redrix-sessao (abrem na hora).
- Vidro: o desfoque respeita o recorte de listas roladas.

## v0.4.0 (12/11/2026)
- Apps com as setas do teclado (#31): seleção com destaque, Enter abre, a rolagem acompanha.
- Deslizar o dedo da borda de baixo chama o Dock recolhido (#27); tocar fora recolhe de novo.
- Menu de clique direito do Dock cresce até o texto mais longo (#25).
- Cantos de tela do KDE desligados (#4); o instalador limpa restos de outro tema (#10).
- Ilha › Rede lê na hora (antes, 8 s de página vazia) e cresce com a lista do Tailscale.
- Bloqueio e login com a data em português mesmo com a sessão em inglês; login com o próprio
  papel de parede (#12, instalado no notebook).
- Testes: central.sh espera o arquivo de configuração ser gravado.

## v0.3.0 (12/11/2026)
- Dois monitores (#35): o Dock fica na tela em foco e troca junto; Central, menus da barra,
  Central de Notificações, Apps, Spotlight e HUD abrem na tela do mouse.
- Testes valem em qualquer tela (#24): os 7 roteiros passam inteiros na tela do notebook e em
  2256×1504 (91 verificações em cada); `telas.sh` testa duas telas.
- `macos-enhanced conferir`: testes reais e prints de cada estado comparados com a versão anterior.
- Botão verde volta a ter menu depois de atualizar (o script do KWin é recarregado).
- `consertar` não religa a ponte desligada; `instalar` retoma se falhar no meio.

## v0.2.0 (12/11/2026)
O tema deixa de rodar da pasta do repositório.
- Versões instaladas em `~/.local/share/macos-enhanced/versoes`; `atual` aponta para a que roda.
- `macos-enhanced instalar | atualizar | voltar | desenvolver | versoes | diagnosticar | desinstalar`.
- `atualizar` aplica só as peças que mudaram, confere se tudo subiu e volta sozinho se não subiu.
- Canais no perfil da máquina: `CANAL=estavel` (versões marcadas) ou `teste` (o main).
- `Tema` (14-vidro): fontes, cores do sistema, texto e realces num arquivo só, usado por 32 peças.
- `status` acha serviço rodando a versão anterior, atalho apontando para outra pasta e ponte desligada.
- Verificação no GitHub a cada push (QML, shell, Python, lista de peças).

## v0.1.0 (12/11/2026)
Primeira versão marcada; tudo até aqui é a base.
- Comando `macos-enhanced`: `status`, `reiniciar` (o tema inteiro na ordem certa, ou uma peça) e
  `consertar` (reinstala do repositório o que está diferente e desliga serviços em dobro).
- Grupo `macos-enhanced.target`: os serviços do tema passam a ser um conjunto.
- Perfil da máquina (`~/.config/macos-enhanced/maquina.conf`): o instalador do tema não troca mais
  o papel de parede de um PC já configurado (#22).
- Instaladores avulsos não religam HUD, menu verde, Apps e Spotlight fora da sessão.
- Ilha reinicia junto com a barra e não fica mais escondida atrás dela.
- Botões das janelas à direita (#3); Dock e Ilha voltam sozinhos quando a tela apaga.
