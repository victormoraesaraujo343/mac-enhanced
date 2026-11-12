// Pilula: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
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

Rectangle {
    id: pl
    property string texto
    property color corTexto: "white"
    property color fundo: Qt.rgba(1, 1, 1, 0.14)
    signal clicado()
    height: 28; width: tpl.implicitWidth + 24; radius: 14
    color: hpl.hovered ? Qt.lighter(fundo, 1.4) : fundo
    Text { id: tpl; anchors.centerIn: parent; text: pl.texto; color: pl.corTexto; font.pixelSize: Tema.chamada; font.weight: Font.Medium }
    HoverHandler { id: hpl }
    TapHandler { onTapped: pl.clicado() }
}
