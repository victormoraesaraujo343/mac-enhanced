# 30 · Spotlight

⌘Espaço (ou Alt+Espaço) abre a busca do Mac: apps, arquivos (Baloo), contas, conversões,
comandos e configurações. Ela usa os plugins do KRunner (Milou).
- **Teclas:** ↑↓ escolhe, Enter abre, Esc limpa e depois fecha.
- **Residente:** o `spotlight.service` só mostra e esconde a janela. Desenhado por software, ocupa ~140 MB.
- **Uma busca só:** o KRunner deixa de ficar residente (`plasma-krunner.service` mascarado).
- **Plugins desligados:** AppStream, dicionário e outros pesados ou sem uso (`krunnerrc`).

- Instalar: `bash instalar-spotlight.sh`
- Desfazer: `bash instalar-spotlight.sh desfazer`
