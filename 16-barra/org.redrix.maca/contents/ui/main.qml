// Maçã da barra: pílula igual às dos outros itens (hover 8%, menu aberto 18%); o clique abre o
// menu da maçã (16-barra/menu-maca.qml), uma janela própria logo abaixo, como os menus de status.
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5S
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: raiz
    // sem popup do Plasma: o conteúdo é o próprio botão (o menu é uma janela à parte)
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "start-here-kde"

    readonly property string lancador: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "") + "/.local/bin/menu-maca"
    property bool aberto: false
    readonly property string sonda: "pgrep -f 'menu-maca.qml'"
    P5S.DataSource {
        id: exec
        engine: "executable"
        interval: 400
        connectedSources: [raiz.sonda]
        onNewData: (fonte, dados) => {
            if (fonte === raiz.sonda) { raiz.aberto = dados["stdout"].trim() !== ""; return }
            disconnectSource(fonte)
        }
    }

    fullRepresentation: MouseArea {
        id: botao
        Layout.minimumWidth: 40
        Layout.preferredWidth: 40
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: {
            const g = botao.mapToGlobal(0, 0)
            // #35: x relativo à tela deste painel (o menu abre nela e conta da borda dela)
            const p = Qt.point(g.x >= Screen.virtualX ? g.x - Screen.virtualX : g.x, g.y)
            raiz.aberto = !raiz.aberto
            exec.connectSource("setsid -f " + raiz.lancador + " --x=" + Math.round(p.x) + " >/dev/null 2>&1 #" + Date.now())
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: 22; radius: 11
            color: Qt.rgba(1, 1, 1, raiz.aberto || botao.pressed ? 0.18 : botao.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16; height: 16
            source: "start-here-kde"
        }
    }
}
