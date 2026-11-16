# 34 · Repouso leve

Monitor externo que dorme fundo demora para acordar (o monitor do PC leva ~6 s, e entra nesse sono ~39 s depois de apagar). O repouso leve fica antes do desligamento: a tela escurece até o preto e o brilho do monitor vai a 0, sem desligar. Qualquer movimento, tecla, clique ou toque volta na hora (#45).

- **10 min parado** (o tempo em que a tela apagava): repouso leve.
- **30 min:** o PowerDevil desliga o monitor. O repouso sai por baixo, para o KWin religar direto na área de trabalho.
- **Sem o "escurecer" do PowerDevil:** o Mac de mesa não escurece monitor externo, e no PowerDevil 6.8 o escurecimento às vezes ficava preso em 30% (#46).
- Não entra com a tela bloqueada nem quando um app pede a tela acesa (vídeo, apresentação).

Peças:
- `repouso.qml`: a cortina, dentro da sessão (32-sessao).
- `repouso.sh`: o PowerDevil chama depois do tempo parado; guarda e devolve o brilho.
- `instalar-repouso.sh`: tempos do PowerDevil. Só age em computador sem tela interna; `REPOUSO=sim|nao|auto` no `maquina.conf` muda isso. Desfazer: `bash instalar-repouso.sh desfazer`.

Testar: `bash repouso.sh` entra na hora; `qdbus6 org.redrix.Repouso /Hud org.redrix.Hud.estado` diz `escurecendo`, `escuro` ou `acordado`.
