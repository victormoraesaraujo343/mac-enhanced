// Relógio da barra no estilo do macOS: "Sáb 31 out  22:51".
// - 13 pt, o mesmo tamanho do texto dos menus (HIG: corpo do macOS = 13 pt), sem crescer com o painel;
// - dia da semana e mês abreviados, com inicial maiúscula e sem o ponto das abreviações em português;
// - dígitos de largura fixa, para a hora não "pular" quando muda;
// - clique abre o calendário do mês.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: raiz
    preferredRepresentation: compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    property date agora: new Date()
    Timer {
        // acorda no início de cada minuto
        interval: (60 - raiz.agora.getSeconds()) * 1000 + 50
        running: true; repeat: true
        onTriggered: { raiz.agora = new Date(); interval = (60 - raiz.agora.getSeconds()) * 1000 + 50 }
    }

    function abreviado(fmt) {
        const t = Qt.locale().toString(agora, fmt).replace(/\.$/, "")
        return t.charAt(0).toUpperCase() + t.slice(1)
    }
    readonly property string textoData: abreviado("ddd") + " " + agora.getDate() + " " + Qt.locale().toString(agora, "MMM").replace(/\.$/, "")
    readonly property string textoHora: Qt.locale().toString(agora, "HH:mm")

    toolTipMainText: Qt.locale().toString(agora, "dddd, d 'de' MMMM 'de' yyyy")
    toolTipSubText: ""

    compactRepresentation: MouseArea {
        Layout.minimumWidth: linha.implicitWidth + 8
        Layout.preferredWidth: linha.implicitWidth + 8
        onClicked: raiz.expanded = !raiz.expanded
        hoverEnabled: true
        Rectangle {   // realce de clique/menu aberto, como os itens da barra do Mac
            anchors.fill: parent; anchors.topMargin: 3; anchors.bottomMargin: 3
            radius: height / 2
            color: Qt.rgba(1, 1, 1, raiz.expanded ? 0.18 : parent.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Row {
            id: linha
            anchors.centerIn: parent
            spacing: 7
            Text {
                text: raiz.textoData
                color: Kirigami.Theme.textColor
                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Normal
            }
            Text {
                text: raiz.textoHora
                color: Kirigami.Theme.textColor
                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Normal
                font.features: { "tnum": 1 }
            }
        }
    }

    fullRepresentation: PlasmaCalendar.MonthView {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 16
        today: raiz.agora
        showWeekNumbers: false
    }
}
