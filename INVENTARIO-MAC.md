# Inventário: o macOS 27 inteiro, peça por peça

Método (combinado com o Victor em 31/10):
1. cada linha abaixo é estudada **no Mac** (clicar, clique direito, segurar, hover, arrastar, teclado),
   com vídeo ou print em `referencia-mac/`; toggles são clicados e **voltados ao estado original**;
2. vira uma ficha: "no Mac acontece X → no Linux vai ser Y, com Z" (sem botão morto: se não houver
   equivalente, a decisão fica escrita);
3. constrói a partir da ficha; 4. testa cada linha no notebook de verdade; 5. entrega a ficha.

Superfícies escuras (preferência), HIG da Apple, ícones Phosphor em tamanhos fixos por papel,
animações fluidas e sutis, podendo melhorar sobre o Mac. A tela do notebook é touch: alvos de toque
e gestos contam (o macOS 27 foi pensado para toque).

## Pontos que o Victor pediu e eu deixei para trás (relendo a conversa)
- [x] **Dock: zoom dos ícones ao passar o mouse** — tamanho fixo de janela (não "pula" mais ao entrar/sair rápido nem ao chacoalhar o mouse); testado com mouse real
- [x] **Animações fluidas** — medidas quadro a quadro (`--perf` + `20-testes/fluidez.py`): ilha 14% → 1% de quadros perdidos, Dock 3%, Central 5%; janelas do KWin ficam com os efeitos de 18-animacoes
- [x] **Barra de cima: container de cada item, hover e espaçamento** — medido no Mac (sem hover; pílula ~42×22 no menu aberto; centros a ~37 pt); maçã, Bateria, Wi-Fi, Central e relógio na mesma pílula (hover 8%, aberto 18%)
- [x] **Central de Controle: botões que não fazem nada** — fileira de baixo abre os apps (setsid), Editar Controles com 10 controles, detalhe encolhe o painel como no Mac, clique fora volta; 25 verificações em 20-testes/central.sh
- [ ] **Clique direito / atalhos** (Lixeira foi o exemplo) — em todo lugar onde o Mac tem
- [ ] **Tamanhos de ícone uniformes**, principalmente no Dock
- [x] **Apps do sistema** — Dolphin: barra lateral corrigida (apontava para pastas que não existem mais) e na ordem do Finder, barra de ferramentas do Finder (22-finder); Configurações: Tom claro/escuro/Automático com MacTahoe (23-ajustes). O que não dá sem reescrever o KDE ficou escrito nos READMEs
- [x] **Interface pensada para toque** — toque longo no Dock e na Central; gestos (24-gestos): pinça de 4 dedos = Apps, abrir = Mesa, touchpad 3 dedos ↑ Mission Control / ↓ janelas do app. Falta só: alvos de toque nos apps (depende de cada app)
- [x] **Indicador de volume/brilho** (25-hud) no lugar do popup do Plasma
- [x] **Central de Notificações** (26-notificacoes): clique na data, grupos empilhados, widgets
- [x] **Dock: arrastar para reordenar e para fora para remover**
- [ ] **Ilha (Vorssaint)** — feito: letras sincronizadas (com permissão), limites do Claude, mixer por app (na Central › Som). Falta: calendário (não há agenda configurada no notebook) e notificações na ilha
- [x] Menu da maçã próprio — virou janela própria (menu-maca.qml), com teclado, Itens Recentes ›, atalhos com símbolos do Mac
- [x] Bateria com porcentagem dentro do ícone — desenhada no org.redrix.status, número vazado como no macOS 27; menu da bateria do Mac

## 01/11 (madrugada), sem o Victor
- [x] Janelas: ⌘W/⌘Q/⌘M/⌘H/⌥⌘H, folhas presas à janela-mãe, menu do botão verde, Tela Cheia em Space próprio (27-janelas, 15 verificações)
- [x] ⌘Tab e ⌘` (com a crase morta do layout internacional) — 4 verificações
- [x] Tela de bloqueio do Mac (28-bloqueio) — testada no greeter de teste e depois de verdade (a sessão bloqueou sozinha)
- [x] Finder: Visualização Rápida na Barra de Espaço, ⌘I/⌘⌫/⌘↑ (5 + 4 verificações)
- [x] Menus de contexto sem Atividades/Configurações da tela
- [x] Reescritas do KDE: balões de notificação (servidor próprio, 9 verificações), selos do Dock (5), menu do app sem cortar no notch (aguardando teste com a tela desbloqueada)
- [x] Vorssaint: saída por app, Dock minimiza/alterna, Notas, Sistema, Forçar Encerrar (encerrar todos/menos o da frente), prévia de janelas (títulos), Downloads na ilha, equalizador ao vivo — backends testados; telas aguardando desbloqueio

## Ainda notado nos testes
- Notificações: o popup do Plasma tem ícone à direita, X vermelho e barra de tempo; o Mac tem ícone à esquerda — só reescrevendo o applet de notificações
- Selos de notificação nos ícones do Dock: o módulo do Plasma que lê os selos é privado
- ~~Menu do app corta no notch~~ → org.redrix.menuapp (some o menu inteiro que não cabe)
- Ao abrir um menu da barra, o nome/menus do app somem (o menu pega o foco do teclado)

## Barra de menus
| Elemento | Interações a estudar |
|---|---|
| Menu da maçã | clique, itens, submenus (Itens Recentes), teclado (setas, Enter, Esc), ⌥ alterna itens |
| Nome do app + menus do app | clique, arrastar entre menus aberto, atalhos mostrados à direita, itens desativados |
| Cada ícone da direita | container/hover, clique abre menu, ⌘-arrastar para reordenar, espaçamento |
| Bateria | porcentagem dentro do ícone, menu (fonte de energia, apps usando energia), estado carregando |
| Wi-Fi | menu: redes, conhecidas, outras, ajustes; ⌥-clique (detalhes) |
| Spotlight (lupa) | clique abre o Spotlight |
| Central de Controle | ver seção própria |
| Data e hora | clique abre a Central de Notificações e widgets |
| Notch / ilha | ver seção própria |

## Central de Controle (cada bloco)
| Bloco | Interações a estudar |
|---|---|
| Wi-Fi | círculo = liga/desliga; texto = submenu com redes |
| Bluetooth | círculo = liga/desliga; texto = submenu com aparelhos |
| AirDrop | círculo; texto = submenu (Contatos/Todos/Desligado) → no Linux: LocalSend |
| Tocando agora | controles; clique abre o player; vazio = "Não Reproduzindo" |
| Stage Manager | toggle → no Linux: decidir (janelas em mosaico do KWin?) |
| Espelhamento de tela | lista de telas → no Linux: telas/KDE Connect |
| Modo escuro | toggle |
| Botão retangular (linha 4) | descobrir o que é |
| Foco | círculo = liga; texto = lista de modos |
| Tela | slider; título abre ajustes (Night Shift, True Tone) |
| Som | slider; botão de saída abre lista de saídas |
| Atalhos de baixo | Reconhecer música, Calculadora, Captura de tela |
| Editar Controles | botão embaixo do painel |
| Abertura/fechamento | animação (vídeo já existe) |

## Dock
| Elemento | Interações a estudar |
|---|---|
| Ícones | hover (zoom dos macOS anteriores), clique, ponto de app aberto, abrir (pulo) |
| Clique direito no app | Opções (Manter, Abrir ao Iniciar, Mostrar no Finder), janelas abertas, Sair |
| Lixeira | vazia/cheia; clique direito: Abrir, Esvaziar Lixeira; arrastar arquivo para dentro |
| Pastas/pilhas (Downloads) | leque/grade ao clicar |
| Divisória | apps recentes, separador antes da Lixeira; arrastar a divisória muda o tamanho |
| Minimizar para o Dock | efeito gênio |
| Notificação de app | selo vermelho com número |

## Janelas
abrir, fechar, minimizar, maximizar (verde), menu do botão verde (organizar), tela cheia,
arrastar para o topo, cantos, sombras, janela ativa vs inativa, folhas (diálogos), ⌘W/⌘Q/⌘M

## Sistema
| Elemento | Interações |
|---|---|
| Spotlight | ⌘Espaço, resultados, modo Apps (⌘1), ações rápidas |
| Apps | ícone do Dock, gesto de pinça, categorias, busca |
| Mission Control | gesto 3 dedos para cima, F3, espaços |
| ⌘Tab | ordem, ⌘` entre janelas, ⌘Q no alternador |
| Notificações | banner, agrupamento, Central de Notificações, widgets |
| Menus de contexto | Mesa, arquivos, Dock, barra |
| Volume/brilho (HUD) | indicador ao apertar as teclas |
| Tela de bloqueio e login | relógio grande, foto, senha |
| Gestos de trackpad | 3/4 dedos, pinça, rolagem natural |

## Apps do sistema
Finder (barra lateral, modos de exibição, barra de ferramentas, Quick Look com espaço, Get Info),
Ajustes do Sistema (barra lateral com ícones coloridos, busca, cabeçalho com ‹ ›).
