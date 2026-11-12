// App "sistema" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    Row {
        anchors.fill: parent
        spacing: 10
        Repeater {
            model: [
                { t: "CPU", v: ilha.sisTaxas.cpu + "%", p: ilha.sisTaxas.cpu / 100, s: ilha.sis.temp ? ilha.sis.temp + " °C" : "", g: "cpu" },
                { t: "Memória", v: ilha.sis.mem_total ? Math.round(100 * (1 - ilha.sis.mem_livre / ilha.sis.mem_total)) + "%" : "–",
                  p: ilha.sis.mem_total ? 1 - ilha.sis.mem_livre / ilha.sis.mem_total : 0, s: ilha.sis.mem_total ? ilha.bytes(ilha.sis.mem_total - ilha.sis.mem_livre) + " em uso" : "", g: "circuitry" },
                { t: "Rede", v: "↓ " + ilha.bytes(ilha.sisTaxas.rx, true), p: -1, s: "↑ " + ilha.bytes(ilha.sisTaxas.tx, true) + (ilha.sis.ip ? "  ·  " + ilha.sis.ip : ""), g: ilha.sis.cabo ? "plugs-connected" : "wifi-high" },
                // sem bateria (PC), o último cartão é o disco
                ilha.sis.tem_bateria === false ? { t: "Disco", v: ilha.sis.disco_total ? Math.round(100 * (1 - ilha.sis.disco_livre / ilha.sis.disco_total)) + "%" : "–",
                  p: ilha.sis.disco_total ? 1 - ilha.sis.disco_livre / ilha.sis.disco_total : 0, s: ilha.sis.disco_livre ? ilha.bytes(ilha.sis.disco_livre) + " livres" : "", g: "hard-drive" } :
                { t: "Bateria", v: ilha.sis.bat_saude ? ilha.sis.bat_saude + "%" : "–", p: (ilha.sis.bat_saude || 0) / 100,
                  s: "saúde · " + (ilha.sis.bat_ciclos || 0) + " ciclos" + (ilha.sis.potencia ? "  ·  " + String(ilha.sis.potencia).replace(".", ",") + " W" : ""), g: "battery-full" } ]
            Squircle {
                required property var modelData
                width: (parent.width - 30) / 4; height: parent.height; radius: 16; color: Tema.realceSutil
                Column {
                    anchors { fill: parent; margins: 12 } spacing: 6
                    Row { spacing: 6
                        Icone { width: 14; height: 14; nome: modelData.g; cor: Qt.rgba(1, 1, 1, 0.7); anchors.verticalCenter: parent.verticalCenter }
                        Text { text: modelData.t; color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold } }
                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.v; color: "white"; font.pixelSize: Tema.titulo2; font.weight: Font.Medium }
                    Rectangle {
                        visible: modelData.p >= 0
                        width: parent.width; height: 4; radius: 2; color: Tema.realceMedio
                        Rectangle { height: 4; radius: 2; width: parent.width * Math.min(1, modelData.p)
                                    color: modelData.p > 0.85 ? Tema.vermelho : modelData.p > 0.6 ? ilha.laranja : Tema.verde
                                    Behavior on width { NumberAnimation { duration: 300 } } }
                    }
                    Text { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: modelData.s; color: Tema.textoSecundario; font.pixelSize: Tema.nota }
                }
            }
        }
    }
}
