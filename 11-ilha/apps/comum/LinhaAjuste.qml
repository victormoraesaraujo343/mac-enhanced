// LinhaAjuste: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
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
    id: la
    property string rotulo
    property bool ligado: false
    signal alternado()
    width: parent ? parent.width : 0; height: 24
    Text { anchors.verticalCenter: parent.verticalCenter; text: la.rotulo; color: "white"; font.pixelSize: Tema.chamada }
    Rectangle {   // interruptor do Mac
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 30; height: 18; radius: 9
        color: la.ligado ? Tema.verde : Qt.rgba(1, 1, 1, 0.18)
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            width: 14; height: 14; radius: 7; color: "white"; y: 2
            x: la.ligado ? parent.width - width - 2 : 2
            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }
    TapHandler { onTapped: la.alternado() }
}
