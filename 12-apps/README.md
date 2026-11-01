# 12 · Apps (a janela "Aplicativos" do macOS 27)

No macOS 26/27 o Launchpad virou **Apps**: uma janela de vidro no centro da tela (não é tela
cheia). Recriada do zero a partir de prints do macOS 27.2 (`referencia-mac/01-apps.png`):

- título "Aplicativos", pílulas de categoria (Produtividade e Finanças, Entretenimento,
  Utilitários, Redes Sociais, Criatividade, Informação e Leitura…);
- os mais usados em cima (do histórico do KDE), uma linha, e todos os apps em ordem
  alfabética embaixo, 7 por linha, ícones de 60;
- digitar filtra, Enter abre o primeiro, Esc limpa a busca e depois fecha; clique fora fecha;
- vidro com o blur do KWin (diálogo do Plasma posicionado por layer-shell).

| | |
|---|---|
| `apps.qml` | a janela |
| `apps.py` | lista os apps (.desktop) com nome em português, categoria e os mais usados |
| `apps-mac` | abre; se já estiver aberta, fecha |
| `apps-mac.svg` | ícone (desenho próprio, no estilo do ícone do Apps) |
| `instalar-apps.sh` | instala o comando, o ícone e o atalho no menu |

O ícone fica no Dock logo depois do Dolphin (o Finder), como no Mac.
