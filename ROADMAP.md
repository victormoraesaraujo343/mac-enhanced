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
- **Um pacote do pacman** (todos os PCs são CachyOS): o tema instalado em `/usr`, separado do
  repositório; atualizar e voltar vêm do próprio pacman.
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

### 2. Pacote
- [ ] `PKGBUILD` a partir da tag: tema em `/usr/share/macos-enhanced`, serviços em
      `/usr/lib/systemd/user`, widgets e script do KWin nos caminhos do sistema, vidro compilado
- [ ] `macos-enhanced atualizar` e `voltar`
- [ ] Login e regra dos gestos dentro do pacote

### 3. Qualidade
- [ ] Arquivo único de medidas usado por todas as peças
- [ ] Medidas relativas à escala; dois monitores (#35)
- [ ] Suítes sem coordenadas do notebook (#24)
- [ ] `qmllint` e `shellcheck` no GitHub
- [ ] Conferência com prints depois de atualizar

### 4. Acabamento
- [ ] Canais de teste e estável
- [ ] `macos-enhanced diagnosticar` e `desinstalar`
- [ ] Toque e gestos acertados no notebook

## Pronto quando

Em dois PCs, um comando leva os dois para a mesma versão sem mexer no papel de parede nem nos
ajustes locais, e um conserto feito num deles chega ao outro pela atualização.
