# 14 · Vidro (desfoque do KWin na forma exata, para QML)

Módulo QML `org.redrix.vidro` em C++. `AreaDeVidro { raio: 44; contraste: true }` marca um
retângulo arredondado; o módulo junta as áreas da janela e pede ao KWin desfoque (e ajuste de
contraste) só nessas formas, acompanhando posição, escala e visibilidade a cada quadro.

Serve para superfícies com o raio que o design pede (o diálogo do Plasma só desfoca na forma
do tema). Usado pela Central de Controle.

```bash
bash ~/Documents/Projetos/redrix-visual-mac/14-vidro/compilar.sh   # instala em ~/.local/lib/qt6/qml
```
Os lançadores exportam `QML_IMPORT_PATH=~/.local/lib/qt6/qml`. Depende de qt6, kwindowsystem,
cmake e ninja (todos já no CachyOS).

## AreaDeEntrada
Marca onde a janela recebe mouse e toque; fora da união das áreas visíveis, o clique passa para
a janela de trás (`QWindow::setMask`, que no Wayland vira a região de entrada da superfície).
O Dock usa isso para ter **tamanho fixo**: redimensionar uma superfície layer-shell a cada hover
fazia o Dock "pular" gigante por um quadro quando o mouse entrava e saía rápido.

## Squircle

`Squircle { radius: 16; color: …; border.width: 1; border.color: … }` no lugar do `Rectangle` em
superfícies de cantos arredondados: cantos contínuos como os da Apple (suavização 0,6). Raio na
metade do lado menor vira pílula. `corFim` faz degradê vertical. A `AreaDeVidro` usa o mesmo
contorno, então o desfoque do KWin acompanha a forma. Pílulas e círculos continuam `Rectangle`.

### Regra de cantos e margens (vale para todas as superfícies)

- Canto de fora = canto de dentro + margem entre eles (concêntricos). Ex.: Central 40 = blocos 28 + 12;
  ilha aberta 38 = cartões 16 + 22; menus 12 com 5 de margem → linhas 7.
- Margem interna igual nos quatro lados de cada cartão (páginas da ilha: 12).
- A página/cartão tem a altura do conteúdo, sem sobra embaixo.
- Pílulas e círculos ficam pílulas e círculos (como no Mac).
