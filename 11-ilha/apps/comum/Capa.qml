// Capa: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
// imagem com cantos arredondados (capa de música, miniatura): a própria imagem desenhada com uma
// máscara arredondada. Antes era ShadowedTexture lendo uma Image escondida, que com algumas
// capas (KDE Connect) falhava ("No QSGTexture…") e travava a pintura da ilha.
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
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
    readonly property bool pronta: img.status === Image.Ready
    Rectangle {
        anchors.fill: parent; radius: cp.raio; color: cp.fundo; visible: !cp.pronta
        Icone { visible: cp.iconeVazio !== ""; anchors.centerIn: parent; width: parent.width * 0.5; height: width; nome: cp.iconeVazio; cor: Qt.rgba(1, 1, 1, 0.55) }
    }
    // a máscara só existe com a imagem carregada: trocar de capa (o KDE Connect troca o arquivo a
    // cada vídeo) não deixa o efeito ler uma textura vazia ("No QSGTexture…", que derrubava a ilha)
    Image {
        id: img
        anchors.fill: parent
        source: cp.url; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
        sourceSize: Qt.size(Math.max(16, cp.width * 2), Math.max(16, cp.height * 2))
        visible: cp.pronta
        layer.enabled: cp.pronta
        layer.effect: MultiEffect { maskEnabled: true; maskSource: mascara; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
    }
    Item {
        id: mascara; anchors.fill: parent; visible: false; layer.enabled: true; layer.smooth: true
        Rectangle { anchors.fill: parent; radius: cp.raio; antialiasing: true }
    }
    Rectangle { anchors.fill: parent; radius: cp.raio; color: "transparent"; visible: cp.borda; border.width: 0.5; border.color: Qt.rgba(1, 1, 1, 0.14) }
}
