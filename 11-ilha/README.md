# 11 · Ilha (Dynamic Island no topo da tela)

A ilha do [Vorssaint](https://vorssaint.com) (app de Mac) recriada do zero para o KDE Plasma
(Wayland). Não existe port do Vorssaint para Linux; aqui é QML puro + um script Python.

## Como funciona

Recriação fiel do comportamento do Vorssaint, com medidas e tempos tirados do código dele
(`NotchSupport.swift`, `NotchService.swift`). O notebook não tem notch: é o **notch simulado**
do Vorssaint (largura 180·barra/32), pendurado no centro da barra, com as orelhas côncavas.

- Fica **sempre visível**. Os menus e a bandeja **não entram embaixo dele**: a barra de cima foi
  dividida em duas metades que param na borda do notch.
- **Passar o mouse** abre em 250 ms e fecha 180 ms depois de sair. **Clicar** abre e fixa (fecha
  com clique fora ou Esc). **Rolar** para baixo abre, para cima fecha; deslizar para o lado troca
  de música.
- Largura e altura animam em molas separadas; o conteúdo entra com fade, desfoque e zoom.

Ela também aparece **compacta por alguns segundos** quando:

- a música muda (capa pequena + barrinhas na cor da capa);
- o timer acaba (abre e pulsa);
- o **Claude ou o Codex terminam** uma tarefa de mais de 1 minuto ("Claude terminou · projeto").

## Seções

Os círculos de 44 ao lado da ilha trocam de seção (esquerda: Seções e Timer; direita: Agentes e
Prateleira; embaixo: Música), como no Vorssaint:

| Seção | O quê |
|---|---|
| ♪ Tocando agora | qualquer player MPRIS (Firefox, VLC, Spotify, KDE Connect): capa, progresso, controles, volume |
| ▤ Prateleira | arraste arquivos até o topo para guardar; arraste de volta para usar. Fica salva entre sessões |
| ◷ Timer | 1, 5, 10 ou 25 min |
| ✳ Agentes | Claude Code e Codex: trabalhando/parado, projeto, tokens de hoje (Claude), limites de 5 h e semana com horário do reset (Codex) |

Os agentes vêm só dos logs locais (`~/.claude/projects`, `~/.codex/sessions`), lidos por
`agentes.py` a cada 5 s. Nada sai do notebook. Os limites do plano do Claude precisariam da CLI
logada (o Vorssaint pergunta para a própria CLI); fica para depois.

## Arquivos

| | |
|---|---|
| `ilha.qml` | a ilha (layer-shell do KDE, MPRIS do Plasma) |
| `agentes.py` | resumo do Claude/Codex em JSON |
| `ilha.service` | serviço do usuário (sobe com a sessão) |
| `instalar-ilha.sh` | instala e liga o serviço |

```bash
bash ~/Documents/Projetos/redrix-visual-mac/11-ilha/instalar-ilha.sh   # instalar
systemctl --user restart ilha                                         # depois de editar
qml6 ilha.qml -- --secao=agentes                                      # testar uma seção aberta
```

## Letras (como o Vorssaint)
Botão de aspas na faixa de cima da página Música. As letras sincronizadas vêm do LRCLIB
(`letras.py`, com cache em `~/.cache/redrix-letras`); a linha atual fica em destaque e a lista
rola junto com a música; tocar numa linha leva a música até ela. Antes da primeira busca a ilha
**pede permissão**, porque o nome da música e do artista vai para a internet (o Vorssaint faz o
mesmo). Teste sem internet: `qml6 ilha.qml -- --teste-letras`.

## Funções do Vorssaint acrescentadas (01/11)
- **Notas** (Scratchpad): abas salvas sozinhas em `~/.local/share/redrix-notas/`, ver Markdown;
  duplo toque na aba apaga.
- **Sistema**: CPU (com temperatura), memória, rede (↓↑ e IP) e bateria (saúde e ciclos), lidos
  a cada 1,5 s só com a página aberta (`sistema.py`).
- **Downloads**: o que está baixando aparece na ilha fechada (seta azul + velocidade); ao terminar,
  "Download concluído"; na página, os prontos abrem com um toque e podem ser **arrastados** para
  qualquer app (`downloads.py`, olha os temporários .part/.crdownload dos navegadores).
- **Equalizador ao vivo**: as barrinhas seguem o som de verdade (`eq.py`, 7 faixas, lê o monitor da
  saída — nada é gravado); o serviço `redrix-eq` só roda com música tocando.
