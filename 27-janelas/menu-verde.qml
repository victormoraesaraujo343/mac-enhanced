// Menu do botão verde do macOS 26/27: parar o mouse sobre o botão verde da janela abre, logo
// abaixo dele, "Mover e Redimensionar" (metades e quartos em ícones), Preencher, Centralizar e
// Tela Cheia. O script redrix-janelas (KWin) avisa quando o cursor entra/sai do botão
// (org.redrix.MenuVerde) e as ações são as do próprio KWin (atalhos invocados pelo kglobalaccel).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Menu do botão verde"
    width: 236; height: cartao.height + 16

    LayerShell.Window.scope: "menu-verde"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
    LayerShell.Window.margins.left: Math.max(0, px - 18)
    LayerShell.Window.margins.top: Math.max(0, py + 8)
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    property int px: 0
    property int py: 0
    property bool sobreBotao: false
    property bool aberto: false
    // sem menu aberto, a janela não pega nenhum clique
    AreaDeEntrada { anchors.fill: cartao; visible: win.aberto }
    AreaDeEntrada { visible: false }

    ServicoDBus {
        nome: "org.redrix.MenuVerde"
        estado: win.aberto ? "aberto" : "fechado"
        onChamada: (tipo, valor, texto) => {
            if (tipo === "entrou") {
                const p = texto.split(",")
                win.px = parseInt(p[0]); win.py = parseInt(p[1]); win.sobreBotao = true
                if (!win.aberto) abrir.restart()
            } else if (tipo === "saiu") {
                win.sobreBotao = false; abrir.stop(); fechar.restart()
            }
        }
    }
    Timer { id: abrir; interval: 450; onTriggered: if (win.sobreBotao) win.aberto = true }      // como o Mac: espera um instante
    Timer { id: fechar; interval: 350; onTriggered: if (!win.sobreBotao && !hcartao.hovered) win.aberto = false }

    P5S.DataSource { id: exec; engine: "executable"; onNewData: (f, d) => { if (d["exit code"]) console.warn("menu verde: falhou", f, d["stderr"]); disconnectSource(f) } }
    function acao(nome) {
        console.warn("menu verde:", nome)
        win.aberto = false
        const k = "qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut "
        exec.connectSource("sh -c \"" + k + "'Redrix: ativar janela do botão verde'; " + k + "'" + nome + "'\" #" + Date.now())
    }

    readonly property color texto: Qt.rgba(1, 1, 1, 0.92)
    readonly property color texto2: Qt.rgba(1, 1, 1, 0.5)

    Item {
        id: cartao
        x: 8; y: 8
        width: win.width - 16; height: col.height + 12
        opacity: win.aberto ? 1 : 0
        scale: win.aberto ? 1 : 0.96
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        visible: opacity > 0.01
        HoverHandler { id: hcartao; onHoveredChanged: if (!hovered) fechar.restart() }
        AreaDeVidro { anchors.fill: parent; raio: 12; contraste: true }
        Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(0.11, 0.11, 0.13, 0.82); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12) }

        Column {
            id: col
            x: 6; y: 6; width: parent.width - 12
            Text { x: 8; height: 22; verticalAlignment: Text.AlignVCenter; text: "Mover e Redimensionar"; color: win.texto2; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.DemiBold }
            // metades e quartos: miniaturas da tela com a parte ocupada acesa
            Grid {
                x: 4; columns: 4; spacing: 6
                Repeater {
                    model: [ { a: "Window Quick Tile Left", r: [0, 0, .5, 1], t: "Esquerda" },
                             { a: "Window Quick Tile Right", r: [.5, 0, .5, 1], t: "Direita" },
                             { a: "Window Quick Tile Top", r: [0, 0, 1, .5], t: "Em cima" },
                             { a: "Window Quick Tile Bottom", r: [0, .5, 1, .5], t: "Embaixo" },
                             { a: "Window Quick Tile Top Left", r: [0, 0, .5, .5], t: "Superior esquerdo" },
                             { a: "Window Quick Tile Top Right", r: [.5, 0, .5, .5], t: "Superior direito" },
                             { a: "Window Quick Tile Bottom Left", r: [0, .5, .5, .5], t: "Inferior esquerdo" },
                             { a: "Window Quick Tile Bottom Right", r: [.5, .5, .5, .5], t: "Inferior direito" } ]
                    Rectangle {
                        required property var modelData
                        width: 46; height: 34; radius: 7
                        color: hq.hovered ? "#0a64d6" : Qt.rgba(1, 1, 1, 0.07)
                        Rectangle {
                            x: 7; y: 6; width: 32; height: 22; radius: 3; color: "transparent"
                            border.width: 1.2; border.color: Qt.rgba(1, 1, 1, 0.55)
                            Rectangle {
                                x: 2 + (parent.width - 4) * modelData.r[0]; y: 2 + (parent.height - 4) * modelData.r[1]
                                width: (parent.width - 4) * modelData.r[2] - 1; height: (parent.height - 4) * modelData.r[3] - 1
                                radius: 1.5; color: win.texto
                            }
                        }
                        HoverHandler { id: hq }
                        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.acao(modelData.a) }
                    }
                }
            }
            Item { width: 1; height: 6 }
            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
            Item { width: 1; height: 4 }
            Repeater {
                model: [ { t: "Preencher", a: "Window Maximize" },
                         { t: "Centralizar", a: "Redrix: centralizar" },
                         { sep: true },
                         { t: "Tela Cheia", a: "Window Fullscreen" } ]
                Loader {
                    required property var modelData
                    width: col.width; height: modelData.sep ? 9 : 26
                    sourceComponent: modelData.sep ? sep : linha
                    Component { id: sep; Item { Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) } } }
                    Component {
                        id: linha
                        Rectangle {
                            radius: 6; color: hl.hovered ? "#0a64d6" : "transparent"
                            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.t; color: win.texto; font.family: "Inter"; font.pixelSize: 13 }
                            HoverHandler { id: hl }
                            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.acao(modelData.a) }
                        }
                    }
                }
            }
        }
    }
}
