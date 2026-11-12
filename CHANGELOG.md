# Versões

Cada versão em poucas linhas: o que muda para quem usa.

## v0.2.0 (12/11/2026)
O tema deixa de rodar da pasta do repositório.
- Versões instaladas em `~/.local/share/macos-enhanced/versoes`; `atual` aponta para a que roda.
- `macos-enhanced instalar | atualizar | voltar | desenvolver | versoes | diagnosticar | desinstalar`.
- `atualizar` aplica só as peças que mudaram, confere se tudo subiu e volta sozinho se não subiu.
- Canais no perfil da máquina: `CANAL=estavel` (versões marcadas) ou `teste` (o main).
- `Tema` (14-vidro): fontes, cores do sistema, texto e realces num arquivo só, usado por 32 peças.
- `status` acha serviço rodando a versão anterior, atalho apontando para outra pasta e ponte desligada.
- Verificação no GitHub a cada push (QML, shell, Python, lista de peças).

## v0.1.0 (12/11/2026)
Primeira versão marcada; tudo até aqui é a base.
- Comando `macos-enhanced`: `status`, `reiniciar` (o tema inteiro na ordem certa, ou uma peça) e
  `consertar` (reinstala do repositório o que está diferente e desliga serviços em dobro).
- Grupo `macos-enhanced.target`: os serviços do tema passam a ser um conjunto.
- Perfil da máquina (`~/.config/macos-enhanced/maquina.conf`): o instalador do tema não troca mais
  o papel de parede de um PC já configurado (#22).
- Instaladores avulsos não religam HUD, menu verde, Apps e Spotlight fora da sessão.
- Ilha reinicia junto com a barra e não fica mais escondida atrás dela.
- Botões das janelas à direita (#3); Dock e Ilha voltam sozinhos quando a tela apaga.
