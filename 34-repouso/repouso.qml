// Repouso leve (#45): a tela escurece até o preto e o brilho do monitor vai a 0, sem desligar o
// monitor; qualquer movimento, tecla, clique ou toque volta na hora (o monitor nunca dormiu).
// Monitor externo que dorme fundo leva segundos para acordar; o desligamento de verdade fica para
// mais tarde (PowerDevil). O PowerDevil chama repouso.sh depois do tempo parado, e ele chama aqui:
//   qdbus6 org.redrix.Repouso /Hud org.redrix.Hud.mostrar entrar 0 ""
// Roda dentro da sessão (32-sessao).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

QtObject {
    id: raiz
    readonly property string script: Qt.resolvedUrl("repouso.sh").toString().replace("file://", "")
    property bool ativo: false     // cortina preta na tela
    property bool escuro: false    // a cortina chegou ao preto e o brilho foi pedido em 0
    property bool baixando: false  // o "baixar" ainda está rodando
    property real nivel: 0         // opacidade da cortina
    // escurece devagar, como o Mac antes de apagar; volta sem animação
    property var escurecer: NumberAnimation {
        target: raiz; property: "nivel"; from: 0; to: 1; duration: 900; easing.type: Easing.InQuad
        onFinished: raiz.chegouAoPreto()
    }

    function rodar(acao) { exec.connectSource("bash '" + script + "' " + acao + " #" + Date.now()) }
    function entrar() { if (!ativo) { escuro = false; nivel = 0; ativo = true; escurecer.restart() } }
    function chegouAoPreto() { if (ativo && !escuro && nivel >= 1) { escuro = true; baixando = true; rodar("baixar") } }
    function acordar(motivo) {
        if (!ativo) return
        console.log("repouso: acordou por", motivo)
        escurecer.stop(); nivel = 0; ativo = false
        // se o "baixar" ainda roda, o "acordar" vai quando ele terminar (senão o brilho ficaria em 0)
        if (escuro && !baixando) rodar("acordar")
        escuro = false
    }

    // Quando o PowerDevil desliga o monitor (mais tarde), o repouso sai por baixo: o toque que religa a
    // tela o KWin consome, e ela voltaria preta e com brilho 0 até um segundo movimento
    property var vigia: Timer {
        interval: 30000; repeat: true; running: raiz.escuro
        onTriggered: exec.connectSource("kscreen-doctor --dpms show #" + Date.now())
    }

    property var exec: P5S.DataSource {
        engine: "executable"
        onNewData: (fonte, dados) => {
            disconnectSource(fonte)
            if (fonte.startsWith("kscreen-doctor") && /: off/.test(dados["stdout"] + dados["stderr"])) raiz.acordar("monitor desligado")
            if (fonte.indexOf(" baixar ") > 0) { raiz.baixando = false; if (!raiz.ativo) raiz.rodar("acordar") }
        }
    }

    property var servico: ServicoDBus {
        nome: "org.redrix.Repouso"
        estado: raiz.ativo ? (raiz.escuro ? "escuro" : "escurecendo") : "acordado"
        onChamada: (tipo) => { if (tipo === "entrar") raiz.entrar(); else if (tipo === "acordar") raiz.acordar("dbus") }
    }

    // uma cortina por tela
    property var telas: Instantiator {
        model: Qt.application.screens
        delegate: Window {
            id: win
            required property var modelData
            screen: modelData
            visible: raiz.ativo
            color: "transparent"
            flags: Qt.FramelessWindowHint
            title: "Repouso"

            LayerShell.Window.scope: "repouso"
            LayerShell.Window.layer: LayerShell.Window.LayerOverlay
            LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                                       | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
            LayerShell.Window.exclusionZone: -1
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

            property bool teveFoco: false
            // outra coisa tomou o foco (bloqueio de tela, janela que abriu): volta, para ninguém ficar no escuro
            onActiveChanged: { if (active) teveFoco = true; else if (teveFoco && raiz.ativo) raiz.acordar("foco") }
            onVisibleChanged: { teveFoco = false; mouse.inicio = Qt.point(-1, -1); if (visible) { requestActivate(); teclas.forceActiveFocus() } }

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: raiz.nivel
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
                property point inicio: Qt.point(-1, -1)
                // a primeira posição é onde o cursor já estava; só o movimento de verdade acorda
                onPositionChanged: (m) => {
                    if (inicio.x < 0) { inicio = Qt.point(m.x, m.y); return }
                    if (Math.abs(m.x - inicio.x) + Math.abs(m.y - inicio.y) > 3) raiz.acordar("mouse")
                }
                onPressed: raiz.acordar("clique")
                onWheel: raiz.acordar("roda")
            }
            Item {
                id: teclas
                focus: true
                Keys.onPressed: (e) => { e.accepted = true; raiz.acordar("tecla") }
            }
        }
    }

    // brilho que ficou em 0 (a sessão caiu no meio do repouso) volta ao iniciar
    Component.onCompleted: rodar("acordar")
}
