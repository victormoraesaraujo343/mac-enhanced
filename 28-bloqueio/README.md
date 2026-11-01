# 28 · Tela de bloqueio do Mac

Data e hora grandes no alto; avatar, nome e a senha em pílula translúcida embaixo; sem os botões
Suspender/Alternar usuário (o bloqueio do Mac não tem). Baseada na tela do Plasma 6.8.2
(plasma-desktop, `desktoppackage/contents/lockscreen`), com a autenticação intacta.

O kscreenlocker 6.8 só lê a tela de bloqueio do *pacote de shell* (`plasmashellrc` › ShellPackage):
- `org.redrix.desktop` é um shell que só tem `lockscreen/`; o resto herda do padrão;
- o plasmashell fica preso ao shell padrão por um drop-in do systemd (`-p org.kde.plasma.desktop`),
  para o painel e o layout não mudarem.

Se algo falhar, o greeter usa a tela embutida dele (não tranca ninguém fora).
Testar sem bloquear: `/usr/lib/kscreenlocker_greet --testing` (fechar: `pkill -f kscreenlocker_greet`).
Desfazer: `bash instalar-bloqueio.sh desfazer`.
Ao atualizar o Plasma para 6.9+, comparar com os arquivos novos do plasma-desktop.
