// App "timer" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
import "../comum"

Item {
    id: pagina
    property var ilha: null
    // a página tem a altura do conteúdo (sem sobra embaixo)
    readonly property real altura: conteudo.implicitHeight
    Column {
        id: conteudo
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 12
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 16
            Rectangle {
                width: 52; height: 52; radius: 26; anchors.verticalCenter: parent.verticalCenter
                color: Qt.alpha(ilha.laranja, 0.28)
                Icone { anchors.centerIn: parent; width: 22; height: 22; nome: ilha.timerAtivo ? "stop" : "play"; cor: ilha.laranja }
                TapHandler { onTapped: ilha.timerAtivo ? ilha.relogio.parar() : ilha.relogio.iniciar(ilha.relogio.total > 0 ? ilha.relogio.total / 60 : 5) }
            }
            Text {
                text: ilha.mmss(ilha.timerAtivo ? ilha.relogio.restante : (ilha.relogio.total || 300))
                color: ilha.laranja; font.pixelSize: 62; font.weight: Font.Thin; font.features: { "tnum": 1 }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
            visible: !ilha.timerAtivo
            Repeater {
                model: [1, 5, 10, 25, 50]
                Pilula {
                    required property int modelData
                    texto: modelData + " min"
                    corTexto: (ilha.relogio.total || 300) === modelData * 60 ? ilha.laranja : "white"
                    fundo: (ilha.relogio.total || 300) === modelData * 60 ? Qt.alpha(ilha.laranja, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                    onClicado: ilha.relogio.total = modelData * 60
                }
            }
        }
    }
}
