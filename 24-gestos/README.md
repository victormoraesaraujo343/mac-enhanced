# 24 · Gestos do Mac

| Gesto (Mac) | Touchscreen | Touchpad |
|---|---|---|
| 3 dedos para cima → Mission Control | KWin (já vem) | `gestos.py` (o KWin só usa 4) |
| 3 dedos para baixo → janelas do app (App Exposé) | — | `gestos.py` (Window View só com as janelas do app da frente) |
| Pinça com polegar e 3 dedos → Launchpad | `gestos.py` → Apps | `gestos.py` → Apps |
| Abrir polegar e 3 dedos → mostrar a Mesa | `gestos.py` | `gestos.py` |
| 4 dedos para cima | — | KWin: Visão Geral |

`gestos.py` lê os eventos do touchscreen e do touchpad **sem capturar** (o KWin e os apps
continuam recebendo tudo) e reconhece a pinça pela razão entre o espalhamento final e o inicial
dos dedos. O acesso vem de uma regra de udev (`uaccess`) que dá ao usuário logado leitura só de
touchscreens e touchpads — teclados continuam fora.

Detalhe que os testes acharam: o kernel não reenvia uma coordenada igual à anterior do mesmo
slot; um dedo que encosta na mesma coluna em que outro saiu chegava sem o X. O serviço lê o
estado de todos os slots do kernel ao abrir (`EVIOCGMTSLOTS`) e guarda a última posição de cada um.

Testes: `20-testes/gestos.sh` (touchscreen e touchpad virtuais).
