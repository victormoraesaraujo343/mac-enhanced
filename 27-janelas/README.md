# 27 · Janelas do Mac

| No Mac | Aqui |
|---|---|
| ⌘W fecha a janela · ⌘Q encerra o app · ⌘M minimiza · ⌘H oculta · ⌥⌘H oculta os outros | script do KWin `redrix-janelas` (⌘ = tecla Pesquisa) |
| Ctrl+↑ Mission Control | Visão Geral em Ctrl+↑ (`atalhos-livres.py`; Meta+W/Meta+Q ficaram para ⌘W/⌘Q) |
| Diálogos em folha, presos ao topo da janela e andando com ela | o mesmo script: diálogo modal encosta sob a barra de título da janela-mãe, centralizado, e a acompanha |
| Parar o mouse no botão verde abre "Mover e Redimensionar" (metades e quartos), Preencher, Centralizar, Tela Cheia | `menu-verde.qml` + o script, que vê o cursor sobre o botão verde de qualquer janela e avisa por DBus; as ações são as do KWin |
| Arrastar a janela até o topo preenche a tela | já é do KWin (ElectricBorderMaximize) |

Testes: `20-testes/janelas.sh` (12 verificações, teclas e mouse reais).
Desfazer os atalhos: `python3 atalhos-livres.py desfazer` e desligar o script em Configurações › Scripts do KWin.
