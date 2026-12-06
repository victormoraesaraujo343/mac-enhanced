# 12 · Apps (a janela "Aplicativos" do macOS 27)

No macOS 26/27 o Launchpad virou **Apps**: uma janela de vidro no centro da tela (não é tela
cheia). Recriada do zero a partir de prints do macOS 27.2 (`referencia-mac/01-apps.png`):

- título "Aplicativos", pílulas de categoria (Produtividade e Finanças, Entretenimento,
  Utilitários, Redes Sociais, Criatividade, Informação e Leitura…);
- os mais usados em cima (do histórico do KDE), uma linha, e todos os apps em ordem
  alfabética embaixo, 7 por linha, ícones de 60;
- digitar filtra, Enter abre o primeiro, Esc limpa a busca e depois fecha; clique fora fecha;
- botão direito num app (ou segurar o dedo, ou a tecla Menu com um selecionado): Abrir, as ações do
  app, Manter no Dock, Colocar na Mesa, Abrir ao Iniciar Sessão, Mostrar no Dolphin e Desinstalar;
- vidro com o blur do KWin (diálogo do Plasma posicionado por layer-shell).

| | |
|---|---|
| `apps.qml` | a janela |
| `apps.py` | lista os apps (.desktop) com nome em português, categoria e os mais usados |
| `MenuDoApp.qml`, `Desinstalar.qml` | o menu do botão direito e a confirmação |
| `acoes.py` | o que o menu faz: descobre o tipo do app, desinstala, põe no Dock, na Mesa e no início |
| `apps-mac` | abre; se já estiver aberta, fecha |
| `apps-mac.svg` | ícone (desenho próprio, no estilo do ícone do Apps) |
| `instalar-apps.sh` | instala o comando, o ícone e o atalho no menu |

## Desinstalar (#59)

`acoes.py` descobre de onde o app veio e faz o que cada tipo pede:

| Tipo | O que acontece |
|---|---|
| Flatpak | `flatpak uninstall`, do usuário ou do sistema; os dados (`~/.var/app`) só saem se a caixa for marcada, e vão para o Lixo |
| AppImage | o arquivo, o atalho e o ícone vão para o Lixo, com os outros atalhos que abrem o mesmo AppImage |
| Pacote (pacman/AUR) | `pkexec pacman -Rs`; a confirmação lista os apps e pacotes que saem junto |
| Jogo da Steam instalado | a própria Steam confirma e desinstala |
| Só um atalho | vira "Remover Atalho…" e só o `.desktop` vai para o Lixo (ex.: um jogo aberto por um launcher) |
| Do sistema | "Desinstalar…" apagado: o Plasma e o que o macOS Enhanced usa (lista `PROTEGIDOS`) |

Se outro pacote precisa do app, ele não sai e a tela diz quem precisa. App aberto é fechado pelo KWin, e
pode perguntar se salva; enquanto isso, e enquanto a senha é pedida, o Apps vai para trás das janelas.
No fim, o app sai também do Dock, da Mesa e do início da sessão.

O ícone fica no Dock logo depois do Dolphin (o Finder), como no Mac.
