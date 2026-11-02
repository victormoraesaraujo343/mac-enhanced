# 29 · Tela de login do Mac (SDDM)

Mesmo desenho da tela de bloqueio (28-bloqueio): papel de parede desfocado, data e hora grandes,
foto e nome, senha em pílula (a seta aparece ao digitar; senha errada sacode) e, no pé da tela,
Suspender / Reiniciar / Desligar como a janela de login do Mac. Com mais de um usuário as fotos
ficam lado a lado (clique ou ← → com a senha vazia).

O Plasma Login Manager 6.8 não aceita tema (só papel de parede, relógio e usuário), então o login
passa para o SDDM sobre o KWin (Wayland). É o único passo do repo que usa sudo.

- Instalar: `bash instalar-login.sh` (vale no próximo boot)
- Testar sem sair da sessão: `sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/redrix-mac`
  (o tema instalado: os ícones vêm do 15-icones em branco e o Squircle do 14-vidro, copiados
  pelo instalador)
- Desfazer: `bash instalar-login.sh desfazer` (volta ao Plasma Login Manager)
