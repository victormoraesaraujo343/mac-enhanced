// Alternador no estilo do ⌘Tab do macOS 27 (referencia-mac/39-cmd-tab.png).
// Painel escuro arredondado no centro, um ícone de 96 pt por app (o KWin agrupa por app com
// ApplicationsMode), o escolhido numa placa cinza arredondada com o nome embaixo.
// Painel e placa em squircle (Squircle.qml e Borda.qml vêm do 14-vidro: o instalador copia para
// esta pasta), concêntricos: canto do painel = canto da placa + margem, margem igual em volta.
import QtQuick
import QtQuick.Effects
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

        backgroundHints: PlasmaCore.Dialog.NoBackground   // o painel é desenhado aqui
        readonly property int icone: 96
        readonly property int celula: 112          // placa do escolhido: ícone + 8 de cada lado
        readonly property int vao: 8               // entre as placas
        readonly property int margem: 14           // da placa até a borda do painel, nos 4 lados
        readonly property int raioCelula: 20
        readonly property int nome: 22             // linha do nome, embaixo das placas
        readonly property int sombra: 30           // folga da janela para a sombra

        mainItem: Item {
            id: raiz
            width: painel.width + 2 * dialogo.sombra
            height: painel.height + 2 * dialogo.sombra

            RectangularShadow {
                anchors.fill: painel
                radius: painel.radius; blur: 28; offset.y: 8
                color: Qt.rgba(0, 0, 0, 0.45)
            }
            Squircle {
                id: painel
                x: dialogo.sombra; y: dialogo.sombra
                width: Math.min(tabBox.screenGeometry.width * 0.9, lista.contentWidth + 2 * dialogo.margem)
                height: dialogo.celula + dialogo.nome + 2 * dialogo.margem
                radius: dialogo.raioCelula + dialogo.margem
                color: Qt.rgba(0.09, 0.09, 0.1, 0.97)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            }

            ListView {
                id: lista
                x: painel.x + dialogo.margem; y: painel.y + dialogo.margem
                width: painel.width - 2 * dialogo.margem
                height: dialogo.celula
                orientation: ListView.Horizontal
                spacing: dialogo.vao
                interactive: false
                clip: true
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                highlightMoveDuration: 0
                highlight: Squircle {
                    width: dialogo.celula; height: dialogo.celula; radius: dialogo.raioCelula
                    color: Qt.rgba(1, 1, 1, 0.16)
                    x: lista.currentItem ? lista.currentItem.x : 0
                }
                highlightFollowsCurrentItem: false
                delegate: Item {
                    required property int index
                    required property var model
                    width: dialogo.celula; height: dialogo.celula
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
                x: item ? Math.max(lista.x, Math.min(lista.x + lista.width - width, lista.x + item.x - lista.contentX + dialogo.celula / 2 - width / 2)) : 0
                anchors.top: lista.bottom
                height: dialogo.nome; verticalAlignment: Text.AlignVCenter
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
