# 13 · Central de Controle (macOS 27)

Recriada a partir de `referencia-mac/30-central-controle.{png,mov}`. Abre pelo botão de
interruptores na barra de cima (entre a bandeja e o relógio) e fecha com clique fora ou Esc.

Feita medindo o print do macOS 27.2 com régua (Retina 2x) e seguindo as Human Interface
Guidelines da Apple (Materials, Typography, Color, Layout):

- grade: unidade 64 pt, espaço 12, largura 292 (4 colunas); pílula 140×64 com círculo de 36 a
  14 da borda (concêntrico); sliders 292×64; "Tocando agora" 140×140;
- texto 13 pt (título semibold, valor em rótulo secundário); cor só no estado ligado (azul do
  sistema 0/145/255 em círculo branco; Foco em índigo);
- superfície escura (preferência sobre o Liquid Glass claro) com desfoque do KWin na forma exata
  do painel (raio 44 = 32 + margem 12, concêntrico), pelo módulo `14-vidro`;
- animação medida no vídeo do Mac: o fundo aparece de uma vez e os blocos entram deslizando
  ~56 pt da esquerda com fade em ~250 ms, desacelerando. Sem escala.

| Bloco | Faz |
|---|---|
| Wi-Fi / Bluetooth | liga e desliga (nmcli / bluetoothctl); mostra a rede e o aparelho |
| LocalSend | no lugar do AirDrop |
| Tocando agora | qualquer player MPRIS |
| Tela, visão geral | configurações de tela; visão geral do KWin |
| Modo escuro | alterna MacTahoe escuro/claro |
| Foco | Não perturbe do Plasma |
| Tela / Som | brilho (org.kde.ScreenBrightness) e volume (wpctl) |
| Atalhos | microfone, calculadora, captura de área |

| | |
|---|---|
| `central.qml` | o painel |
| `estado.sh` | lê o estado em JSON e executa as ações |
| `central-controle` | abre; se já estiver aberta, fecha |
| `instalar-central.sh` | instala comando, ícone e atalho |

A barra de cima ficou sem fundo, como no macOS 27, com o Panel Colorizer no preset
"Transparent" só nos dois painéis de cima (o Dock mantém o vidro).
