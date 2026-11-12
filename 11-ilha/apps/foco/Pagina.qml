// App "foco": Pomodoro. Durante o foco, o Não Perturbe fica ligado (foco.service, o mesmo Foco da
// Central); no fim de cada bloco, um aviso na pílula e a pausa. O tempo corre na ilha (ilha.pomodoro),
// com a página aberta ou não.
import QtQuick
import QtQuick.Controls
import QtMultimedia
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import "../comum"

Item {
    id: pagina
    property var ilha: null
    readonly property var p: ilha.pomodoro
    readonly property color cor: p.fase === "pausa" ? Tema.verde : "#bf5af2"
    readonly property real total: (p.fase === "pausa" ? p.minPausa : p.minFoco) * 60
    Row {
        anchors.centerIn: parent; spacing: 22
        Item {
            width: 120; height: 120
            Canvas {
                anchors.fill: parent
                property real f: pagina.p.fase === "" ? 0 : 1 - pagina.p.restante / pagina.total
                onFChanged: requestPaint()
                onPaint: { const c = getContext("2d"); c.reset(); c.lineWidth = 7; c.lineCap = "round"
                    c.strokeStyle = Qt.rgba(1, 1, 1, 0.1); c.beginPath(); c.arc(60, 60, 54, 0, 2 * Math.PI); c.stroke()
                    c.strokeStyle = pagina.cor; c.beginPath(); c.arc(60, 60, 54, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * f); c.stroke() }
            }
            Column {
                anchors.centerIn: parent
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: ilha.mmss(pagina.p.fase === "" ? pagina.p.minFoco * 60 : pagina.p.restante); color: "white"; font.pixelSize: Tema.tituloGrande; font.weight: Font.Light; font.features: { "tnum": 1 } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pagina.p.fase === "foco" ? "foco" : pagina.p.fase === "pausa" ? "pausa" : "pronto"; color: pagina.cor; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold }
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 10
            Row { spacing: 8
                Pilula { texto: pagina.p.fase === "" ? "Começar" : "Parar"; corTexto: "white"; fundo: Qt.alpha(pagina.cor, 0.35); onClicado: pagina.p.fase === "" ? pagina.p.comecar() : pagina.p.parar() }
                Pilula { visible: pagina.p.fase !== ""; texto: "Pular"; corTexto: "white"; fundo: Qt.rgba(1, 1, 1, 0.08); onClicado: pagina.p.proxima() }
            }
            Row { spacing: 6
                Text { text: "Foco"; color: ilha.secundario; font.pixelSize: Tema.chamada; anchors.verticalCenter: parent.verticalCenter; width: 40 }
                Repeater { model: [25, 50]; Pilula { required property int modelData; texto: modelData + " min"; corTexto: ilha.config.pomodoroFoco === modelData ? pagina.cor : "white"
                           fundo: ilha.config.pomodoroFoco === modelData ? Qt.alpha(pagina.cor, 0.18) : Qt.rgba(1, 1, 1, 0.08); onClicado: ilha.config.pomodoroFoco = modelData } }
            }
            Row { spacing: 6
                Text { text: "Pausa"; color: ilha.secundario; font.pixelSize: Tema.chamada; anchors.verticalCenter: parent.verticalCenter; width: 40 }
                Repeater { model: [5, 10]; Pilula { required property int modelData; texto: modelData + " min"; corTexto: ilha.config.pomodoroPausa === modelData ? Tema.verde : "white"
                           fundo: ilha.config.pomodoroPausa === modelData ? Qt.rgba(48 / 255, 209 / 255, 88 / 255, 0.18) : Qt.rgba(1, 1, 1, 0.08); onClicado: ilha.config.pomodoroPausa = modelData } }
            }
            Text { text: pagina.p.ciclos + (pagina.p.ciclos === 1 ? " bloco hoje" : " blocos hoje"); color: ilha.secundario; font.pixelSize: Tema.subtitulo }
        }
    }
}
