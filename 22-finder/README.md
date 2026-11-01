# 22 · Dolphin como o Finder

| No Finder (macOS 27) | No Dolphin |
|---|---|
| Favoritos: Mesa, Documentos, Downloads… | mesma ordem + Projetos, Imagens, Início; Música e Vídeos ocultos (clique direito › Mostrar Todos) |
| Barra: ‹ ›, título, modos de exibição, ordenar, busca, ⋯ | igual (`dolphinui.rc`); sem "Dividir" |

Achado ao estudar: os atalhos de sistema da barra lateral ainda apontavam para `~/Documentos`,
`~/Área de trabalho` etc., que deixaram de existir quando as pastas viraram `Documents`, `Desktop`…
(`lugares.py` corrige pelo `user-dirs.dirs`). Testado clicando em cada atalho (título da janela).

Se o Dolphin for atualizado e a versão do `dolphinui.rc` dele passar de 49, o KDE passa a usar o
do sistema: basta baixar o novo e trocar só o bloco `<ToolBar name="mainToolBar">`.

## Visualização Rápida (Quick Look) e atalhos do Finder
- **Espaço** abre a prévia do item selecionado (`olhar.qml`): imagem, PDF com todas as páginas,
  vídeo/áudio tocando, texto; o resto mostra ícone, tipo, tamanho e data. Espaço/Esc fecha, ← →
  passam pelos itens selecionados, Enter ou "Abrir com …" abre no app padrão. O Espaço era do modo
  de seleção do Dolphin (que continua no botão da barra).
- **⌘I** Obter Informações (Propriedades), **⌘⌫** para a Lixeira, **⌘↑** pasta de cima,
  **⇧⌘N** nova pasta — junto com os atalhos do KDE.

Testes: `20-testes/olhar.sh`.
