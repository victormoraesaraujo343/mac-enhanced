# 26 · Notificações do Mac

## Balões (`baloes.qml`)
O applet de notificações do Plasma sai da bandeja e `baloes.qml` vira o servidor de notificações
da sessão, usando o **backend do próprio KDE** (`org.kde.notificationmanager`): ações, respostas,
trabalhos de arquivo (cópias, downloads) e Não Perturbe continuam funcionando.
- Balão do Mac: canto superior direito, ícone do app à esquerda, título, 2 linhas, "agora";
  no hover aparecem o × e os botões; tocar abre o app; some em 5 s (críticas ficam).
- Foco/Não Perturbe (a mesma conta que o applet fazia): só as críticas aparecem; as que chegaram
  durante o Foco não viram balão depois — ficam na Central de Notificações.
- O serviço reinicia sempre (é o servidor da sessão). Desfazer: `bash instalar-baloes.sh desfazer`.

## Central de Notificações (`notificacoes.qml`)
Clique na data. Histórico (`registro.py`), grupos empilhados, widgets.

Testes: `20-testes/baloes.sh` (9), `20-testes/notificacoes.sh` (8).
