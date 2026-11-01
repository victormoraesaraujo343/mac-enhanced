# 20 · Testes com mouse e dedo de verdade

Cada peça do visual Mac tem um roteiro que mexe no notebook como uma pessoa mexeria e confere o
**estado do sistema** depois de cada ação (não só o print). O que ele muda, ele mesmo devolve
ao estado original.

- `mouse.sh` — biblioteca: `ir X Y`, `passar dx dy`, `clicar [dir]`, `tecla`, `print`, `recorte`
  (mouse e teclado via **ydotool**, sem aceleração, conferindo a posição do cursor com um script do KWin);
  `iniciar_dedo` + `dedo toque|segurar|arrastar|pinca` (touchscreen virtual, `dedo.py`).
- `dedo.py` — cria uma tela touch virtual (uinput, multitoque) que o KWin trata como a tela do notebook.
  Usa um id próprio (7272:0001), porque o padrão 0001:0001 é o do teclado interno e o keyd o capturava.
- `central.sh` — Central de Controle (25 verificações).
- `dock.sh` — Dock (abrir/encerrar app, menus, pilha, segurar com o dedo, chacoalhar o mouse).
- `barra.sh` — maçã, Bateria, Wi-Fi e Central na barra (17 verificações).
- `janelas.sh` (15), `alternador.sh` (4), `olhar.sh` (5), `finder.sh` (4), `gestos.sh` (11),
  `hud.sh` (4), `notificacoes.sh` (8), `baloes.sh` (9), `selos.sh` (5), `menuapp.sh` (7),
  `ilha-paginas.sh` (7), `dock-vorssaint.sh` (5). Todos passaram em 01/11, juntos: 147 verificações.
- `andar X Y` (mouse.sh) vai até um ponto em passos curtos, sem pular — para hover que não pode se perder.
- `fluidez.py` — mede a fluidez: Central, Dock, ilha e Apps aceitam `--perf` e registram o
  intervalo entre quadros; `dedo deslizar DX DY MS` move um mouse virtual a 125 Hz.

## Fluidez medida (01/11, 60 Hz = 16,7 ms por quadro)
| Peça | Antes | Depois | O que era |
|---|---|---|---|
| Ilha (abrir/fechar) | 14% perdidos, p95 49 ms | 1%, p95 18 ms | janela redimensionada a cada quadro |
| Dock (ampliação) | — | 3%, p95 18 ms | ícones redesenhados a cada tamanho → `scale` |
| Central (abrir, detalhe, fechar) | 6%, máx 98 ms | 5%, p95 18 ms | conteúdo do detalhe criado no quadro da animação |

Precisa do sudo (o uinput é do root). O ydotoold e o dedo rodam só durante os testes:
`source mouse.sh; encerrar` desliga os dois. Coordenadas em px lógicos (tela 1556×1037, escala 1,45).
