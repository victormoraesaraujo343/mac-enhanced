// App "prateleira" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    Item {
        anchors.fill: parent
        Shape {   // vazia: retângulo tracejado
            anchors.fill: parent
            visible: ilha.modeloPrateleira.count === 0 || ilha.arrastando
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: ilha.arrastando ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                strokeColor: Qt.rgba(1, 1, 1, ilha.arrastando ? 0.6 : 0.18); strokeWidth: 0.75
                strokeStyle: ShapePath.DashLine; dashPattern: ilha.arrastando ? [5, 4] : [4, 5]
                PathRectangle { x: 0.5; y: 0.5; width: pagina.width - 1; height: pagina.height - 1; radius: ilha.arrastando ? 16 : 20 }
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 8
            visible: ilha.modeloPrateleira.count === 0 || ilha.arrastando
            Icone { anchors.horizontalCenter: parent.horizontalCenter; width: 26; height: 26; nome: "arrow-down"; peso: "regular"; cor: Qt.rgba(1, 1, 1, 0.5) }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ilha.arrastando ? "Solte para guardar na ilha.modeloPrateleira" : "Arraste arquivos até o topo da tela"; color: ilha.secundario; font.pixelSize: 12 }
        }
        ListView {
            anchors.fill: parent
            visible: !ilha.arrastando && ilha.modeloPrateleira.count > 0
            orientation: ListView.Horizontal
            spacing: 10; clip: true
            model: ilha.modeloPrateleira
            delegate: Item {
                id: arq
                required property string url
                required property int index
                width: 84; height: 110
                readonly property string nome: decodeURIComponent(url.split("/").pop())
                readonly property bool imagem: /\.(png|jpe?g|gif|webp|svg|bmp)$/i.test(url)
                Rectangle { anchors.fill: parent; radius: 14; color: Qt.rgba(1, 1, 1, ha.hovered ? 0.09 : 0.045) }
                HoverHandler { id: ha }
                Column {
                    anchors.centerIn: parent; spacing: 6; width: parent.width - 12
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter; width: 56; height: 56
                        Capa { anchors.fill: parent; raio: 10; url: arq.imagem ? arq.url : ""; visible: arq.imagem; fundo: "transparent" }
                        Kirigami.Icon { anchors.fill: parent; visible: !arq.imagem; source: "text-x-generic" }
                    }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: arq.nome; color: "white"; font.pixelSize: 11 }
                }
                Item {
                    anchors.fill: parent
                    Drag.active: dh.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: { "text/uri-list": arq.url }
                    DragHandler { id: dh; target: null }
                }
                Rectangle {
                    visible: ha.hovered
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4
                    width: 18; height: 18; radius: 9; color: Qt.rgba(1, 1, 1, 0.2)
                    Icone { anchors.centerIn: parent; width: 10; height: 10; nome: "x"; peso: "bold"; cor: "white" }
                    TapHandler { onTapped: { ilha.modeloPrateleira.remove(arq.index); ilha.salvarPrateleira() } }
                }
            }
        }
    }
}
