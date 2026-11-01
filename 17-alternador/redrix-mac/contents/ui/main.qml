// Alternador no estilo do ⌘Tab do macOS 27 (referencia-mac/39-cmd-tab.png).
// Painel escuro arredondado no centro, um ícone de 96 pt por app (o KWin agrupa por app com
// ApplicationsMode), o escolhido numa placa cinza arredondada com o nome embaixo.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox
    currentIndex: (instantiator.object as Painel)?.currentIndex ?? currentIndex

    Instantiator {
        id: instantiator
        active: tabBox.visible
        delegate: Painel { }
    }

    component Painel: PlasmaCore.Dialog {
        id: dialogo
        property alias currentIndex: lista.currentIndex
        location: PlasmaCore.Types.Floating
        visible: tabBox.visible
        flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
        x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - raiz.width) / 2
        y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - raiz.height) / 2

        readonly property int icone: 96
        readonly property int celula: 112          // placa do escolhido: ícone + 8 de cada lado
        readonly property int passo: 120

        mainItem: Item {
            id: raiz
            width: Math.min(tabBox.screenGeometry.width * 0.9, Math.max(1, lista.count) * dialogo.passo + 12)
            height: dialogo.celula + 30

            ListView {
                id: lista
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: Math.min(parent.width - 12, count * dialogo.passo)
                height: dialogo.celula
                orientation: ListView.Horizontal
                interactive: false
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                highlightMoveDuration: 0
                highlight: Rectangle {
                    width: dialogo.celula; height: dialogo.celula; radius: 20
                    color: Qt.rgba(1, 1, 1, 0.16)
                    x: lista.currentItem ? lista.currentItem.x + (dialogo.passo - dialogo.celula) / 2 : 0
                }
                highlightFollowsCurrentItem: false
                delegate: Item {
                    required property int index
                    required property var model
                    width: dialogo.passo; height: dialogo.celula
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: dialogo.icone; height: dialogo.icone
                        source: model.icon
                        roundToIconSize: false
                    }
                    TapHandler {
                        onSingleTapped: index === lista.currentIndex ? lista.model.activate(index) : (lista.currentIndex = index)
                        onDoubleTapped: lista.model.activate(index)
                    }
                }
            }
            Text {   // nome do app escolhido, centralizado sob a placa
                readonly property var item: lista.currentItem
                x: item ? Math.max(0, Math.min(raiz.width - width, lista.x + item.x + dialogo.passo / 2 - width / 2)) : 0
                anchors.top: lista.bottom; anchors.topMargin: 4
                text: item ? (item.model.caption.split(" — ").pop().split(" - ").pop()) : ""
                color: Kirigami.Theme.textColor
                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
            }
            Connections {
                target: tabBox
                function onCurrentIndexChanged() { lista.currentIndex = tabBox.currentIndex }
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) lista.decrementCurrentIndex()
                else if (event.key === Qt.Key_Right) lista.incrementCurrentIndex()
            }
        }
        onSceneGraphError: () => {}
    }
}
