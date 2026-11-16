// App "agentes" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    // altura do maior cartão (conteúdo + 12 em cima e embaixo)
    readonly property real altura: Math.max(96, cartoes.count === 2 && cartoes.itemAt(0) && cartoes.itemAt(1)
                                                ? Math.max(cartoes.itemAt(0).precisa, cartoes.itemAt(1).precisa) : 0)
    Row {
        anchors.fill: parent
        spacing: 10
        Repeater {
            id: cartoes
            model: ["claude", "codex"]
            Squircle {
                id: card
                required property string modelData
                readonly property var d: ilha.agentes[modelData]
                readonly property bool ativo: d?.estado === "trabalhando"
                readonly property color tinta: ilha.tintas[modelData]
                width: (parent.width - 10) / 2; height: parent.height
                radius: 16; color: Tema.realceSutil
                readonly property real precisa: col.implicitHeight + 24
                Column {
                    id: col
                    anchors { fill: parent; margins: 12 }
                    spacing: 6
                    Row {
                        spacing: 6; width: parent.width
                        // pulso a 30 quadros/s (#47)
                        Rectangle {
                            id: pulso
                            property real t: 0
                            width: 13; height: 13; radius: 6.5; color: card.tinta; anchors.verticalCenter: parent.verticalCenter
                            opacity: card.ativo ? 0.65 + 0.35 * Math.cos(2 * Math.PI * t / 1.2) : 1
                            Timer { interval: 33; repeat: true; running: card.ativo && pulso.visible; onTriggered: pulso.t += 0.033 }
                        }
                        Text { text: card.modelData === "claude" ? "Claude" : "Codex"; color: "white"; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold }
                        Rectangle {
                            height: 16; width: chip.implicitWidth + 12; radius: 8; color: Qt.alpha(card.tinta, 0.14)
                            anchors.verticalCenter: parent.verticalCenter
                            Text { id: chip; anchors.centerIn: parent; text: card.d ? (card.ativo ? "trabalhando" : "parado") : "sem uso"; color: card.tinta; font.pixelSize: 9; font.weight: Font.DemiBold }
                        }
                    }
                    Text { width: parent.width; elide: Text.ElideRight; text: card.d?.projeto || "—"; color: Tema.rotulo; font.pixelSize: Tema.chamada }
                    // Claude: tokens de hoje
                    Column {
                        visible: card.modelData === "claude"; spacing: 0
                        Text { text: ilha.milhares(card.d?.tokensHoje); color: "white"; font.pixelSize: ilha.limitesClaude.length ? 17 : 22; font.weight: Font.Medium }
                        Text { text: "tokens de saída hoje"; color: ilha.secundario; font.pixelSize: Tema.nota }
                    }
                    // limites (sessão de 5 h e semana): Codex pelos logs, Claude pelo /usage
                    Repeater {
                        model: card.modelData === "codex" ? (card.d?.limites ?? []) : ilha.limitesClaude
                        Column {
                            required property var modelData
                            width: parent.width; spacing: 3
                            Item {
                                width: parent.width; height: 14
                                Text { text: modelData.rotulo === "5 h" ? "Sessão" : "Semana"; color: Tema.rotulo; font.pixelSize: Tema.nota; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    text: (modelData.reset ? "volta " + modelData.reset + "   " : "") + modelData.usado + "%"
                                    color: "white"; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                                }
                            }
                            Rectangle {
                                width: parent.width; height: 4; radius: 2; color: Tema.realceMedio
                                Rectangle { height: 4; radius: 2; width: parent.width * modelData.usado / 100
                                            color: modelData.usado >= 95 ? Tema.vermelho : modelData.usado >= 80 ? ilha.laranja : card.tinta }
                            }
                        }
                    }
                }
            }
        }
    }
}
