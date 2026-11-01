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
