# Fichas: no Mac acontece X → no Linux vai ser Y

Estudadas no macOS 27.2 em 31/10/2026 (prints e vídeos em `referencia-mac/cc` e `referencia-mac/dock`).

## Central de Controle

Comportamento geral: clicar no **texto/ícone de detalhe** de um bloco faz o bloco **crescer e virar o
submenu** no mesmo lugar (~200 ms); o resto da Central some com desfoque. Esc ou clique fora fecha.
Os submenus são cartões escuros com título, linhas de 13 pt e um rodapé "Ajustes de …".

| Bloco | No Mac | No Linux |
|---|---|---|
| Wi-Fi (círculo) | liga/desliga | `nmcli radio wifi` ✔ |
| Wi-Fi (texto) | submenu: interruptor, Redes Conhecidas (com cadeado), Outras Redes ›, Ajustes de Wi-Fi… | submenu igual: `nmcli dev wifi list`, clicar conecta; Ajustes → `kcm_networkmanagement` |
| Bluetooth (círculo) | liga/desliga | `bluetoothctl power` ✔ |
| Bluetooth (texto) | submenu: interruptor, aparelhos pareados (conectar/desconectar), Ajustes de Bluetooth… | `bluetoothctl devices Paired`/`connect`; Ajustes → `kcm_bluetooth` |
| AirDrop (texto) | submenu: interruptor, Apenas Contatos, Qualquer Pessoa | LocalSend: Abrir LocalSend, Receber (deixa visível); interruptor = LocalSend aberto em segundo plano |
| Tocando agora | toque abre o mini player; vazio = "Não Reproduzindo" | MPRIS; toque abre o player (Raise) |
| Stage Manager (redondo) | toggle | **decisão**: não existe no KDE → Visão Geral do KWin (ver todas as janelas) ✔ |
| Espelhamento (redondo) | submenu: "Espelhar ou Estender para:" + aparelhos, Ajustes de Tela… | lista de telas (kscreen-doctor) + "Usar celular/tablet como tela" (KDE Connect); Ajustes → `kcm_kscreen` |
| Modo escuro (redondo) | toggle | MacTahoe escuro/claro ✔ |
| Retangular (linha 4) | no Mac dela abre um controle de terceiros (não mostrou nada) | **decisão**: Brilho do Teclado (submenu com slider) ✔ |
| Foco (círculo) | liga Não Perturbe | inibição de notificações ✔ |
| Foco (texto) | submenu: Não Perturbe, Trabalho, Sono, Reduzir Interrupções, Ajustes de Foco… | Não Perturbe por 1 h / até amanhã / ligado; Ajustes → `kcm_notifications` |
| Tela | slider; título abre: slider + Modo Escuro, Night Shift, True Tone + Ajustes de Tela… | slider ✔; Modo Escuro ✔, Night Shift → Luz Noturna do KWin (modo constante) ✔; True Tone → **decisão**: não existe, omitido; Ajustes → `kcm_kscreen` |
| Som | slider; título e botão abrem: slider + "Saída" com a lista de saídas + Ajustes de Som… | `wpctl` saídas, clicar troca a saída padrão; Ajustes → `kcm_pulseaudio` |
| Atalhos de baixo | Reconhecer Música, Calculadora, Captura de Tela | Calculadora → `kcalc`; Captura → `spectacle -r`; Reconhecer Música → **decisão**: troca por "Gravar tela" (spectacle --record) ✔ |
| Editar Controles | botão embaixo | **decisão**: abre o README de como mexer (não há editor) |

## Dock

| Elemento | No Mac | No Linux |
|---|---|---|
| Medidas | casa de 60 pt (ícone 56), divisória de 27 pt, ponto de app aberto embaixo | igual |
| Hover | nome numa cápsula escura acima do ícone | igual |
| Ampliação | opção do Mac (desligada no Mac dela; existia por padrão em versões antigas) | **ligada**, sutil: até ~1,4× com queda suave para os vizinhos, mola |
| Clique | abre/ativa; ao abrir, o ícone **pula** até o app abrir | igual, com pulo |
| Clique direito: app aberto | ações do app, Opções › (Manter no Dock, Abrir ao Iniciar Sessão, Mostrar no Finder), Mostrar Todas as Janelas, Ocultar, Encerrar | igual: ações do .desktop, Opções › (Manter/Remover, Abrir ao iniciar, Mostrar no Dolphin), Mostrar Todas as Janelas (Window View do KWin), Ocultar (minimizar), Encerrar |
| Clique direito: app só fixo | Remover do Dock, Mostrar | igual (Abrir) |
| Clique direito: Finder | Nova Janela, Buscar, Ir para Pasta, pastas favoritas, Mostrar Todas as Janelas, Ocultar | igual com Dolphin |
| Clique direito: Lixo | Abrir, Esvaziar Lixo (pede confirmação) | igual |
| Lixo | vazio/cheio | ✔ |
| Pilha Downloads | clique abre em leque; menu: Ordenar por, Mostrar como (Pasta/Pilha), Visualizar como (Leque/Grade/Lista) | pilha com leque e grade |
| Menus | cartão escuro, cantos arredondados, linhas de 13 pt, separadores, seta apontando para o ícone | igual |
| Minimizar | gênio até o ícone | Magic Lamp do KWin, com o Dock publicando a posição de cada ícone |

### Testado no notebook (31/10)
Wi-Fi e Bluetooth (círculo e interruptor), volume, brilho, modo escuro, Não Perturbe, Não Perturbe por 1 hora
(o timer desliga sozinho), Luz Noturna, brilho do teclado, troca de saída de som, listas de redes/aparelhos/
telas; cada submenu abre a partir do bloco tocado e Esc/clique fora volta para a Central.

## Barra de menus (estudada em 01/11)
| Elemento | No Mac | No Linux |
|---|---|---|
| Hover nos itens | não tem | pílula leve (8%) — pedido do Victor |
| Menu aberto | pílula ~42×22 pt, branco ~18% | igual em todos os itens (maçã, Bateria, Wi-Fi, Central, relógio) |
| Espaço entre itens | centros a ~37 pt | pílulas lado a lado (~38 pt) |
| Bateria | número dentro do ícone, vazado | igual (máscara) e menu da Bateria do Mac (fonte, Modo de Energia › Pouca Energia, Ajustes) |
| Wi-Fi | menu: interruptor, Redes Conhecidas, Outras Redes ›, Ajustes | igual (modo `--menu=wifi` da Central) |
| Menu da maçã | Sobre, Ajustes, App Store, Itens Recentes ›, Forçar Encerrar, Repousar/Reiniciar/Desligar, Bloquear, Finalizar Sessão | igual, com atalhos do KDE em símbolos do Mac e teclado (↑↓→←, Enter, Esc) |
| Clicar em outro item com um menu aberto | troca de menu | igual |

## Sistema
| Elemento | No Mac | No Linux |
|---|---|---|
| Mission Control (F3) | tecla da fileira de cima | tecla de visão geral → Visão Geral do KWin (keyd) |
| Spotlight (⌘Espaço) | busca no centro | KRunner (Meta+Espaço), no centro |
| Segurar ícone do Dock | abre o menu | igual (mouse e dedo) |
| Mixer por app | (Vorssaint) | Ilha › Som (saídas, entradas, apps tocando e gravando; reforço até 150%); Central › Som › Mixer… abre |
