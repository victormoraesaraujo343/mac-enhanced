// Transporte: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
// controles de transporte desenhados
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
    id: tr
    property string tipo
    property real glifo: 19
    property bool tocando
    signal clicado()
    width: 44; height: 44
    opacity: ttr.pressed ? 0.8 : 1
    scale: ttr.pressed ? 0.965 : htr.hovered ? 1.022 : 1
    Behavior on scale { SpringAnimation { spring: 4; damping: 0.7 } }
    Icone {
        anchors.centerIn: parent
        width: tr.glifo; height: tr.glifo
        nome: tr.tipo === "play" ? (tr.tocando ? "pause" : "play") : tr.tipo === "next" ? "fast-forward" : "rewind"
        cor: "white"
    }
    HoverHandler { id: htr }
    TapHandler { id: ttr; onTapped: tr.clicado() }
}
