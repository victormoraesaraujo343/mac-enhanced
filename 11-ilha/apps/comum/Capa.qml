// Capa: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
// imagem com cantos arredondados (capa de música, miniatura): a própria imagem desenhada com uma
// máscara arredondada. Antes era ShadowedTexture lendo uma Image escondida, que com algumas
// capas (KDE Connect) falhava ("No QSGTexture…") e travava a pintura da ilha.
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Shapes
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Item {
    id: cp
    property url url
    property real raio: 8
    property bool borda: false
    property color fundo: "#1c1c1e"
    property string iconeVazio: ""      // sem imagem (player sem capa): este ícone no lugar
    property bool pronta: false
    Squircle {
        id: fundoSq
        anchors.fill: parent; radius: cp.raio; color: cp.fundo; visible: !cp.pronta
        Icone { visible: cp.iconeVazio !== ""; anchors.centerIn: parent; width: parent.width * 0.5; height: width; nome: cp.iconeVazio; cor: Tema.textoSecundario }
    }
    // a capa desenhada num Canvas, recortada pelo mesmo contorno do Squircle (cantos contínuos) e
    // preenchendo como PreserveAspectCrop. Funciona com a placa de vídeo e no desenho por software (o
    // redrix-sessao, onde está a Central). Antes: MultiEffect com máscara, que não desenha por software
    // e recriava os itens internos quando a escala da janela mudava, derrubando o processo (ilha, Central)
    Canvas {
        id: tela
        anchors.fill: parent
        visible: cp.pronta
        property url atual: ""
        function carregar() {
            if (atual != "") unloadImage(atual)
            atual = cp.url; cp.pronta = false
            if (atual != "") { if (isImageLoaded(atual)) imagemPronta(); else loadImage(atual) }
            requestPaint()
        }
        function imagemPronta() { cp.pronta = !isImageError(atual) && medida.status === Image.Ready; requestPaint() }
        onImageLoaded: if (isImageLoaded(atual)) imagemPronta()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: carregar()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            if (!cp.pronta || width <= 0 || height <= 0) return
            const iw = medida.sourceSize.width, ih = medida.sourceSize.height
            if (iw <= 0 || ih <= 0) return
            // PreserveAspectCrop: o lado menor da imagem cobre a área, o resto é cortado no meio
            const e = Math.max(width / iw, height / ih)
            const sw = width / e, sh = height / e
            c.save()
            c.path = fundoSq.caminho(0, 0, width, height, cp.raio)
            c.clip()
            c.drawImage(atual, (iw - sw) / 2, (ih - sh) / 2, sw, sh, 0, 0, width, height)
            c.restore()
        }
    }
    // só para saber o tamanho natural da capa (o Canvas não informa)
    Image {
        id: medida
        visible: false; asynchronous: true; cache: false
        source: cp.url
        onStatusChanged: if (status === Image.Ready && tela.isImageLoaded(tela.atual)) tela.imagemPronta()
    }
    onUrlChanged: tela.carregar()
    Squircle { anchors.fill: parent; radius: cp.raio; color: "transparent"; visible: cp.borda; border.width: 0.5; border.color: Qt.rgba(1, 1, 1, 0.14) }
}
