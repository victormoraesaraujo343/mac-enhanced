// Equalizador: componente compartilhado da ilha e dos apps (apps/<id>/Pagina.qml).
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
    property var ilha: null      // a janela da ilha (ilha.qml)
    id: eq
    property int barras: 7
    property real larg: 1.8
    property color cor: "white"
    property bool ativo: true
    property real t: 0
    width: barras * larg + (barras - 1) * larg * 0.85
    Timer { interval: 33; repeat: true; running: eq.ativo && eq.visible; onTriggered: eq.t += 0.033 }
    Repeater {
        model: eq.barras
        Rectangle {
            required property int index
            readonly property real centro: (eq.barras - 1) / 2
            readonly property real env: Math.pow(1 - Math.abs(index - centro) / Math.max(1, centro), 1.5)
            readonly property real baixo: eq.height * (0.12 + 0.25 * env)
            readonly property real alto: eq.height * (0.12 + 0.88 * env)
            readonly property real fase: (1 - Math.cos((5.2 + 0.61 * index) * eq.t + 0.17 * index)) / 2
            x: index * eq.larg * 1.85
            width: eq.larg; radius: eq.larg / 2; color: eq.cor
            // nível real da faixa correspondente (7 faixas espalhadas nas barras), suavizado
            readonly property real real: ilha.eqReal ? ilha.eqNiveis[Math.round(index * 6 / Math.max(1, eq.barras - 1))] : 0
            height: !eq.ativo ? eq.larg : ilha.eqReal ? eq.larg + (alto - eq.larg) * real : baixo + (alto - baixo) * fase
            // sem animação entre os níveis: eles chegam 25 vezes por segundo, e uma animação a cada um
            // emendava na seguinte e fazia a ilha desenhar a cada quadro do monitor (#47)
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
