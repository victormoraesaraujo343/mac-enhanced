// Data e hora da tela de bloqueio do macOS 26/27: a data em cima, menor, e a hora enorme, em
// branco levemente translúcido, centralizadas no alto da tela.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

Column {
    id: relogio
    spacing: 0
    P5Support.DataSource {
        id: fonte
        engine: "time"
        connectedSources: "Local"
        intervalAlignment: P5Support.Types.AlignToMinute
        interval: 60000
    }
    readonly property date agora: fonte.data["Local"] ? fonte.data["Local"]["DateTime"] : new Date()
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        // o tema é em português: com a sessão em inglês, Qt.locale() dava "Thursday, 12 de November"
        text: { const t = Qt.locale("pt_BR").toString(relogio.agora, "dddd, d 'de' MMMM"); return t.charAt(0).toUpperCase() + t.slice(1) }
        color: Qt.rgba(1, 1, 1, 0.88)
        font.family: "Inter"; font.pixelSize: 24; font.weight: Font.DemiBold
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatTime(relogio.agora, "HH:mm")
        color: Qt.rgba(1, 1, 1, 0.82)
        font.family: "Inter"; font.pixelSize: 118; font.weight: Font.Bold
        font.letterSpacing: -4
        font.features: { "tnum": 1 }
    }
}
