// App "downloads" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    // a altura do que há para mostrar (até 3 linhas), sem sobra embaixo
    readonly property real altura: { const n = Math.min(3, ilha.dl.andamento.length + ilha.dl.recentes.length); return n ? 46 * n - 6 : 64 }
    Item {
        anchors.fill: parent
        Text {
            visible: ilha.dl.andamento.length === 0 && ilha.dl.recentes.length === 0
            anchors.centerIn: parent; text: "Nenhum download nas últimas 24 horas"; color: ilha.secundario; font.pixelSize: Tema.corpo
        }
        Column {
            anchors.fill: parent; spacing: 6
            Repeater {   // em andamento
                model: ilha.dl.andamento
                Squircle {
                    required property var modelData
                    width: parent.width; height: 40; radius: 12; color: Tema.realceSutil
                    Icone { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; nome: "download-simple"; cor: Tema.azul }
                    Text { x: 40; y: 5; width: parent.width - 52; elide: Text.ElideMiddle; text: modelData.nome; color: "white"; font.pixelSize: Tema.chamada }
                    Text { x: 40; y: 21; text: ilha.bytes(modelData.bytes) + "  ·  " + ilha.bytes(ilha.dlTaxa[modelData.nome] || 0, true); color: ilha.secundario; font.pixelSize: Tema.nota }
                }
            }
            Repeater {   // prontos: tocar abre; arrastar leva o arquivo para outro app
                model: ilha.dl.recentes.slice(0, Math.max(0, 3 - ilha.dl.andamento.length))
                Squircle {
                    id: dlItem
                    required property var modelData
                    width: parent.width; height: 40; radius: 12
                    color: Qt.rgba(1, 1, 1, hdl.hovered ? 0.10 : 0.045)
                    Kirigami.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; source: "text-x-generic"; fallback: "text-x-generic" }
                    Text { x: 40; y: 5; width: parent.width - 52; elide: Text.ElideMiddle; text: modelData.nome; color: "white"; font.pixelSize: Tema.chamada }
                    Text { x: 40; y: 21; text: ilha.bytes(modelData.bytes) + "  ·  arraste para usar"; color: ilha.secundario; font.pixelSize: Tema.nota }
                    HoverHandler { id: hdl }
                    TapHandler { onTapped: Qt.openUrlExternally(modelData.url) }
                    Drag.active: arrastoDl.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: { "text/uri-list": modelData.url }
                    DragHandler { id: arrastoDl; target: null }
                }
            }
        }
    }
}
