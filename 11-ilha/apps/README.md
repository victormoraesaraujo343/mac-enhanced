# Apps da ilha

Tudo o que aparece na tela **Apps** da ilha vem de `registro.js`:
- a grade (10 por página; com mais de 10 surgem as bolinhas e o deslize para o lado);
- o nome e o ícone dos botões laterais;
- o tamanho da página de cada app.

O `ilha.qml` não tem lista própria de apps.

## Criar um app

1. Copie `apps/_modelo/` para `apps/<id>/` (por exemplo, `apps/clima/`).
2. Escreva a página em `apps/<id>/Pagina.qml`. A propriedade `ilha` recebe a janela da ilha
   (veja o comentário do modelo para o que ela oferece).
3. Registre o app em `registro.js`:

   ```js
   { id: "clima", nome: "Clima", icone: "cloud-sun", cor: "#64d2ff", largura: 504, altura: 150, pagina: "apps/clima/Pagina.qml" },
   ```

   - `largura`: 344 (estreita) ou 504 (larga).
   - `altura`: só a do conteúdo.
   - `icone`: um nome do Phosphor (pasta `15-icones`), sem o `-fill`.
4. Reinicie a ilha:

   ```bash
   systemctl --user restart ilha.service
   ```

   Antes, confira se carrega:

   ```bash
   QT_QPA_PLATFORM=offscreen qml6 11-ilha/ilha.qml
   ```

A página só é carregada enquanto o app está aberto (`Loader`). App fechado não gasta nada.

## Ajustes guardados (Settings, categoria `Ilha`)

| Chave | O que faz |
|---|---|
| `appsOcultos` | ids separados por vírgula que saem da tela Apps |
| `atalhosLaterais` | 5 ids: 2 à esquerda, 2 à direita, 1 embaixo. Vazio usa `atalhosPadrao` do registro |
| `cartoes`, `cartaoFixo`, `cidade` | cartões da pílula parada |

## Apps "embutidos"

Os apps com `pagina: "embutida"` (Música, Timer, Notas e os demais) ainda vivem dentro do
`ilha.qml`, porque dependem do estado da ilha (player, timer, downloads…). Para migrar um deles:
1. leve a página para `apps/<id>/Pagina.qml`;
2. use `ilha.<propriedade>` para o estado;
3. troque `pagina` no registro.

O resto continua igual.
