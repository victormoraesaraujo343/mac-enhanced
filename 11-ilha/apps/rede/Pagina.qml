// App "rede": Wi-Fi, velocidade (do sistema.py da ilha) e os aparelhos do Tailscale; o marcado como
// servidor (clique) mostra a latência.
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
    property var dados: ({ wifi: {}, tailscale: { ligado: false, aparelhos: [] } })
    property int ms: -2
    // até a primeira leitura (o tailscale status leva 1–2 s) não afirma nada: sem isto a página abria
    // mostrando "Sem rede" e "Tailscale desligado" num aparelho conectado
    property bool lido: false
    readonly property string script: Qt.resolvedUrl("rede.py").toString().replace("file://", "")
    readonly property var servidor: dados.tailscale.aparelhos.find(a => a.nome === ilha.config.servidor)
    P5S.DataSource {
        id: exec; engine: "executable"; interval: 8000
        connectedSources: ["python3 '" + pagina.script + "'"]
        onNewData: (f, d) => {
            try { const j = JSON.parse(d["stdout"]); if (f.includes(" ping ")) pagina.ms = j.ms; else { pagina.dados = j; pagina.lido = true } } catch (e) {}
            if (f.includes(" #")) disconnectSource(f)   // leituras avulsas (a primeira e os pings)
        }
        // o intervalo só entrega a primeira leitura depois de 8 s: uma leitura avulsa logo ao abrir
        Component.onCompleted: connectSource("python3 '" + pagina.script + "' #" + Date.now())
    }
    Timer { interval: 8000; running: !!pagina.servidor && pagina.servidor.online; repeat: true; triggeredOnStart: true
            onTriggered: exec.connectSource("python3 '" + pagina.script + "' ping " + pagina.servidor.ip + " #" + Date.now()) }
    // sem Tailscale não há aparelhos a listar: a página fica só com a altura da rede; com ele, cresce
    // com a lista de aparelhos (título 34 + linhas + 12), até 260
    readonly property real altura: dados.tailscale.ligado ? Math.max(150, Math.min(260, 34 + fluxo.implicitHeight + 12)) : 104

    Row {
        anchors.fill: parent; spacing: 10
        Squircle {   // Wi-Fi e velocidade
            width: 180; height: parent.height; radius: 16; color: Tema.realceSutil
            Column {
                x: 12; y: 12; width: parent.width - 24; spacing: 6
                Row { spacing: 6
                    Icone { visible: pagina.lido; width: 14; height: 14; nome: pagina.dados.wifi.nome ? "wifi-high" : pagina.dados.cabo ? "plugs-connected" : "wifi-slash"; cor: Qt.rgba(1, 1, 1, 0.7); anchors.verticalCenter: parent.verticalCenter }
                    Text { text: !pagina.lido ? "" : pagina.dados.wifi.nome || (pagina.dados.cabo ? "Cabo" : "Sem rede"); color: "white"; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold } }
                Text { visible: !!pagina.dados.wifi.sinal; text: "sinal " + pagina.dados.wifi.sinal + "%"; color: ilha.secundario; font.pixelSize: Tema.subtitulo }
                Item { width: 1; height: 6 }
                Text { text: "↓ " + ilha.bytes(ilha.sisTaxas.rx, true); color: "white"; font.pixelSize: Tema.titulo2; font.weight: Font.Medium; font.features: { "tnum": 1 } }
                Text { text: "↑ " + ilha.bytes(ilha.sisTaxas.tx, true); color: ilha.secundario; font.pixelSize: Tema.corpo; font.features: { "tnum": 1 } }
            }
        }
        Squircle {   // Tailscale
            width: parent.width - 190; height: parent.height; radius: 16; color: Tema.realceSutil
            Text { x: 12; y: 12; text: !pagina.lido || pagina.dados.tailscale.ligado ? "Tailscale" : "Tailscale desligado"; color: ilha.secundario; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold }
            Text {
                visible: !!pagina.servidor; anchors.right: parent.right; anchors.rightMargin: 12; y: 12
                text: pagina.servidor && !pagina.servidor.online ? "servidor desligado" : pagina.ms >= 0 ? "servidor · " + pagina.ms + " ms" : "servidor · …"
                color: pagina.servidor && pagina.servidor.online ? Tema.verde : Tema.vermelho; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold
            }
            Flow {
                id: fluxo
                x: 12; y: 34; width: parent.width - 24; height: parent.height - 46; spacing: 6; clip: true
                Repeater {
                    model: pagina.dados.tailscale.aparelhos
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool eServidor: modelData.nome === ilha.config.servidor
                        width: tn.implicitWidth + 30; height: 24; radius: 12
                        color: eServidor ? Qt.rgba(48 / 255, 209 / 255, 88 / 255, 0.18) : Qt.rgba(1, 1, 1, hp.hovered ? 0.12 : 0.06)
                        Rectangle { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: parent.modelData.online ? Tema.verde : Qt.rgba(1, 1, 1, 0.25) }
                        Text { id: tn; x: 21; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.nome; color: parent.modelData.online ? "white" : ilha.secundario; font.pixelSize: Tema.chamada }
                        HoverHandler { id: hp }
                        TapHandler { onTapped: { ilha.config.servidor = parent.eServidor ? "" : parent.modelData.nome; pagina.ms = -2 } }
                    }
                }
            }
        }
    }
}
