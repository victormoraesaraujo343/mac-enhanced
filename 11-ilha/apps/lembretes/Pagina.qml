// App "lembretes": água e postura de tempos em tempos (aviso na pílula). Os timers correm na ilha.
import QtQuick
import QtQuick.Controls
import QtMultimedia
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import "../comum"

Item {
    id: pagina
    property var ilha: null
    Row {
        anchors.fill: parent; spacing: 10
        Repeater {
            model: [ { id: "agua", t: "Água", g: "drop", cor: "#64d2ff", chave: "lembreteAgua", opcoes: [0, 30, 45, 60] },
                     { id: "postura", t: "Postura", g: "person-simple", cor: Tema.laranja, chave: "lembretePostura", opcoes: [0, 20, 30, 45] } ]
            delegate: Squircle {
                id: cartao
                required property var modelData
                width: (parent.width - 10) / 2; height: parent.height; radius: 16; color: Tema.realceSutil
                Column {
                    x: 12; y: 12; width: parent.width - 24; spacing: 10
                    Row { spacing: 8
                        Icone { width: 18; height: 18; nome: modelData.g; cor: modelData.cor; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.t; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold } }
                    Flow { width: parent.width; spacing: 6
                        Repeater { model: modelData.opcoes
                            Pilula { required property int modelData; readonly property bool sel: ilha.config[cartao.modelData.chave] === modelData
                                     texto: modelData === 0 ? "Desligado" : "a cada " + modelData + " min"
                                     corTexto: sel ? cartao.modelData.cor : "white"
                                     fundo: sel ? Qt.alpha(cartao.modelData.cor, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                                     onClicado: ilha.config[cartao.modelData.chave] = modelData } }
                    }
                    Row {
                        visible: modelData.id === "agua"; spacing: 10
                        Pilula { texto: "Bebi água"; corTexto: "white"; fundo: Qt.rgba(100 / 255, 210 / 255, 1, 0.3); onClicado: ilha.bebiAgua() }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: ilha.coposHoje + (ilha.coposHoje === 1 ? " copo hoje" : " copos hoje"); color: ilha.secundario; font.pixelSize: Tema.chamada }
                    }
                }
            }
        }
    }
}
