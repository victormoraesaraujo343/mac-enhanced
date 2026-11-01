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

Se a altura do conteúdo mudar (abas, listas), declare na página:

```qml
readonly property real altura: <altura>
```

A ilha segue esse valor no lugar do valor do registro (o Ajustes faz isso por aba).

Componentes compartilhados ficam em `apps/comum/`: `Capa`, `Equalizador`, `Transporte`, `Pilula` e `LinhaAjuste`. Use com `import "../comum"`.

## Ajustes guardados (Settings, categoria `Ilha`)

| Chave | O que faz |
|---|---|
| `appsOcultos` | ids que saem da tela Apps (Ajustes › Apps, olho) |
| `atalhosLaterais` | até 5 ids: 2 à esquerda, 2 à direita, 1 embaixo (Ajustes › Apps, alfinete). Vazio usa `atalhosPadrao`; `-` = nenhum botão |
| `cartoes`, `cartaoFixo`, `cidade` | cartões da pílula parada |

## Estado que fica na ilha

Os 8 apps (Música, Prateleira, Timer, Agentes, Notas, Sistema, Downloads e Ajustes) já estão nas
pastas deles. O estado que roda mesmo com a ilha fechada continua no `ilha.qml`: player, timer,
downloads, agentes, notas, limites e clima. As páginas leem esse estado por `ilha.<propriedade>`.

A ilha também expõe:
- `ilha.config`: os Settings;
- `ilha.relogio`: o timer;
- `ilha.modeloPrateleira`;
- `ilha.registro`.

Um app novo que precise de algo rodando em segundo plano pode ter um serviço próprio, como `eq.py`, ou pedir esse estado à ilha.
