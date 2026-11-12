# Rumo a um tema de verdade

Plano da issue #34. Hoje o macOS Enhanced roda direto da pasta do repositório e se atualiza
rodando instaladores à mão; cada PC acaba numa montagem um pouco diferente. O objetivo é virar um
tema instalado como qualquer app: um comando instala, um comando atualiza, um comando volta, e
o próprio tema diz em que estado está.

## De onde vêm as inconsistências

1. **Roda da pasta onde se edita.** Um arquivo salvo pela metade ou um `git pull` já muda o PC.
2. **Atualizar é rodar instalador.** Os instaladores não sabem uns dos outros (o das janelas
   religava o `menu-verde` que a sessão tinha juntado).
3. **Sem versões.** Não dá para dizer em que versão cada PC está nem voltar para a anterior.
4. **Código, gosto e máquina misturados.** O instalador do tema troca o papel de parede (#22);
   testes e medidas saíram do notebook (#24); dois monitores quebram (#35).
5. **Serviços soltos.** Não existe "o tema" para reiniciar, e a ordem entre as peças fica na
   sorte (a barra cobrindo a ilha).

## Como fica

- **Três camadas:** o **tema** (código, serviços, widgets; só muda com versão nova), a
  **aplicação no KDE** (cores, fontes, painéis, atalhos; um aplicador que corrige só o que está
  diferente) e o **perfil da máquina** (`~/.config/macos-enhanced/maquina.conf`; a atualização
  nunca toca).
- **Um comando:** `macos-enhanced status | reiniciar | consertar | atualizar | voltar |
  diagnosticar | desinstalar`.
- **Um grupo de serviços:** `macos-enhanced.target` responde pelo tema inteiro, na ordem certa.
- **Versões instaladas, separadas do repositório:** cada versão em
  `~/.local/share/macos-enhanced/versoes/<versão>` e o link `atual` apontando para a que roda.
  Atualizar é baixar e virar o link; voltar é virar de volta. Sem sudo, igual em todo PC. (Um
  pacote do pacman foi descartado: pediria senha a cada atualização e a maior parte do tema é
  configuração do usuário, que o pacman não faz.)
- **Uma fonte das medidas do Mac:** cores, vidro, cantos, espaços e animações num arquivo só,
  tudo relativo à escala da tela.
- **Testes que barram antes do PC:** verificação de QML e shell no GitHub, suítes sem
  coordenadas fixas, conferência com prints depois de cada atualização (falhou, volta sozinho).
- **Versões e canais:** tag com duas linhas do que mudou (`CHANGELOG.md`); o PC de
  desenvolvimento no canal de teste, notebook e o outro notebook no estável.

## Fases

### 1. Fundação
- [x] `macos-enhanced.target`: o tema inteiro como um grupo, depois da barra
- [x] `macos-enhanced status`: versão, serviços e arquivos instalados diferentes do repositório
- [x] `macos-enhanced reiniciar`: barra e tema inteiro numa vez só, na ordem certa
- [x] `macos-enhanced consertar`: reinstala os serviços do repositório e liga só o que deve
- [x] Perfil da máquina com o papel de parede; o instalador do tema respeita
- [x] Versões marcadas (`v0.1.0`) e `CHANGELOG.md`

### 2. Versões instaladas
- [x] `macos-enhanced instalar`: o PC passa a rodar de `~/.local/share/macos-enhanced/atual`
- [x] `macos-enhanced atualizar`: baixa a versão do canal, aplica só as peças que mudaram,
      confere se tudo subiu e volta sozinho se não subiu
- [x] `macos-enhanced voltar` e `versoes`
- [x] `macos-enhanced desenvolver`: roda direto da pasta do repositório para editar e ver na hora
- [x] Canais no perfil da máquina: `CANAL=estavel` (tags) ou `teste` (o main)

### 3. Qualidade
- [x] Arquivo único de medidas (`14-vidro/Tema.qml`) usado por 32 peças
- [x] Dois monitores (#35): Dock na tela em foco, janelas na tela do mouse (falta rodar o
      `telas.sh` com duas telas de verdade)
- [x] Suítes sem coordenadas do notebook (#24), provadas em dois tamanhos de tela
- [x] `qmllint` e `shellcheck` no GitHub
- [x] `macos-enhanced conferir`: testes reais e prints comparados com a versão anterior

### 4. Acabamento
- [x] Canais de teste e estável
- [x] `macos-enhanced diagnosticar` e `desinstalar`
- [ ] Toque e gestos acertados no notebook

## Pronto quando

Em dois PCs, um comando leva os dois para a mesma versão sem mexer no papel de parede nem nos
ajustes locais, e um conserto feito num deles chega ao outro pela atualização.
