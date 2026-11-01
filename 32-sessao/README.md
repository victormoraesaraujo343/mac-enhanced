# 32 · Sessão

Um processo (`redrix-sessao.service`) carrega o HUD, o menu do botão verde, o Apps e o Spotlight, todos desenhados por software. Cada peça continua no próprio arquivo e com a própria janela e o próprio nome no DBus.
- **Antes:** 4 processos, ~400 MB depois de usados.
- **Agora:** 1 processo, ~146 MB.

Ficam à parte:
- **Dock e ilha:** usam efeitos de GPU.
- **Notificações:** são o servidor de notificações; isoladas, uma falha aqui não as derruba.

- Instalar: `bash instalar-sessao.sh`, depois dos instaladores de cada peça.
- Desfazer: `bash instalar-sessao.sh desfazer`.
