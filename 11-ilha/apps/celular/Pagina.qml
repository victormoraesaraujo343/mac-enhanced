// App "celular": aparelhos do KDE Connect (bateria, notificações, fazer tocar) e baterias de fones,
// mouses e canetas (upower). Atualiza a cada 10 s enquanto aberto.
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
    property var dados: ({ aparelhos: [], acessorios: [] })
    readonly property string script: Qt.resolvedUrl("celular.py").toString().replace("file://", "")
    P5S.DataSource {
        id: exec; engine: "executable"; interval: 10000
        connectedSources: ["python3 '" + pagina.script + "'"]
        onNewData: (f, d) => { if (!f.includes("tocar")) { try { pagina.dados = JSON.parse(d["stdout"]) } catch (e) {} } else disconnectSource(f) }
    }
    readonly property var itens: dados.aparelhos.filter(a => a.tipo !== "desktop" || a.bateria >= 0).concat(dados.acessorios.map(a => Object.assign({ acessorio: true }, a)))
    readonly property var notificacoes: { let l = []; for (const a of dados.aparelhos) for (const n of a.notificacoes) l.push(Object.assign({ de: a.nome }, n)); return l.slice(0, 4) }
    readonly property real altura: itens.length ? 96 + (notificacoes.length ? 22 + notificacoes.length * 30 : 0) : 70

    Text {
        visible: !pagina.itens.length; anchors.centerIn: parent
        text: "Nenhum aparelho ao alcance"; color: ilha.secundario; font.pixelSize: Tema.corpo
    }
    Row {
        id: linha
        spacing: 10
        Repeater {
            model: pagina.itens
            delegate: Squircle {
                required property var modelData
                width: 112; height: 88; radius: 16; color: Tema.realceSutil
                readonly property int pct: modelData.bateria ?? -1
                Item {
                    x: 12; y: 12; width: 36; height: 36
                    Canvas {   // anel da bateria
                        anchors.fill: parent
                        property real p: Math.max(0, parent.parent.pct) / 100
                        onPChanged: requestPaint()
                        onPaint: { const c = getContext("2d"); c.reset(); c.lineWidth = 3.5; c.lineCap = "round"
                            c.strokeStyle = Tema.realceMedio; c.beginPath(); c.arc(18, 18, 15, 0, 2 * Math.PI); c.stroke()
                            c.strokeStyle = parent.parent.modelData.carregando ? Tema.verde : (p < 0.2 ? Tema.vermelho : "white")
                            c.beginPath(); c.arc(18, 18, 15, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * p); c.stroke() }
                    }
                    Icone { anchors.centerIn: parent; width: 16; height: 16; cor: "white"
                            nome: ({ phone: "device-mobile", tablet: "device-mobile", fone: "headphones", mouse: "mouse", teclado: "keyboard", caneta: "pen" })[parent.parent.modelData.tipo] ?? "computer-tower" }
                }
                Text { x: 56; y: 18; text: parent.pct >= 0 ? parent.pct + "%" : "–"; color: "white"; font.pixelSize: Tema.titulo3; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                Text { x: 12; y: 56; width: parent.width - 24; elide: Text.ElideRight; text: parent.modelData.nome; color: ilha.secundario; font.pixelSize: Tema.subtitulo }
                Rectangle {   // fazer tocar
                    visible: parent.modelData.podeTocar === true
                    anchors.right: parent.right; anchors.rightMargin: 8; y: 8; width: 24; height: 24; radius: 12
                    color: Qt.rgba(1, 1, 1, ht.hovered ? 0.18 : 0.08)
                    Icone { anchors.centerIn: parent; width: 12; height: 12; nome: "bell-ringing"; cor: "white" }
                    HoverHandler { id: ht }
                    TapHandler { onTapped: exec.connectSource("python3 '" + pagina.script + "' tocar " + parent.parent.modelData.id + " #" + Date.now()) }
                }
            }
        }
    }
    Column {
        visible: pagina.notificacoes.length > 0
        anchors.top: linha.bottom; anchors.topMargin: 12; width: parent.width; spacing: 4
        Text { text: "Notificações"; color: ilha.secundario; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold }
        Repeater {
            model: pagina.notificacoes
            delegate: Text {
                required property var modelData
                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                text: modelData.app + "  ·  " + (modelData.titulo || modelData.texto); color: "white"; font.pixelSize: Tema.chamada
            }
        }
    }
}
