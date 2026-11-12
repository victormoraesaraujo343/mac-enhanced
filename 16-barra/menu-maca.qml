// Menu da maçã do macOS 27 (referencia-mac/35-menu-maca.png, Retina 2x):
//   linhas de 24 pt e texto de 13 pt; separadores com 11 pt; ícone de 16 pt nos três primeiros;
//   atalho em cinza à direita; destaque azul arredondado sob o mouse; "Itens Recentes ›" abre ao lado.
// Janela própria (layer-shell) logo abaixo da maçã, como os menus de status da barra. Antes ele
// era o popup de um plasmoide, que não abria no painel de cima.
// Rodar: menu-maca --x=ESQ   (o plasmoide org.redrix.maca faz isso; clicar de novo fecha)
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
    title: "Menu da maçã"

    readonly property real largura: 320
    readonly property real folga: 12          // borda transparente em volta do cartão (sombra/arredondado)
    width: 2 * largura + 2 * folga + 2         // + espaço do submenu à direita (mesma largura do menu)
    height: Math.max(cartao.height, win.noSub ? subY + sub.height : 0) + 2 * folga

    function arg(p) { for (const a of Qt.application.arguments) if (a.startsWith(p)) return a.slice(p.length); return "" }
    LayerShell.Window.scope: "menu-maca"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
    LayerShell.Window.margins.top: 2
    LayerShell.Window.margins.left: Math.max(0, parseFloat(arg("--x=") || "4") - folga)
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    readonly property color texto: Tema.texto
    readonly property color texto2: Qt.rgba(1, 1, 1, 0.45)
    readonly property color azul: Tema.azulSelecao
    readonly property color fundo: Qt.rgba(0.11, 0.11, 0.13, 0.80)

    // ---- comandos ------------------------------------------------------------------------------
    property string usuario: ""
    property var recentes: []
    readonly property string pasta: Qt.resolvedUrl(".").toString().replace("file://", "")
    P5S.DataSource {
        id: exec
        engine: "executable"
        connectedSources: ["sh -c 'getent passwd \"$USER\" | cut -d: -f5 | cut -d, -f1'", "python3 '" + win.pasta + "recentes.py'"]
        onNewData: (fonte, dados) => {
            if (fonte.startsWith("sh -c 'getent")) win.usuario = dados["stdout"].trim().split(" ").slice(0, 2).join(" ") || "Usuário"
            else if (fonte.endsWith("recentes.py'")) { try { win.recentes = JSON.parse(dados["stdout"]) } catch (e) {} }
            disconnectSource(fonte)
        }
    }
    function citar(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    // setsid -f: o programa não morre quando o menu fecha
    function rodar(cmd) { exec.connectSource("setsid -f sh -c " + citar(cmd) + " >/dev/null 2>&1 #" + Date.now()); sair() }

    // Atalhos do KDE mostrados com os símbolos do Mac (⌘ = tecla Pesquisa/Meta)
    readonly property var itens: [
        { t: "Sobre Este Computador", i: "laptop", c: "kinfocenter" },
        { sep: true },
        { t: "Ajustes do Sistema…", i: "gear-six", c: "systemsettings" },
        { t: "Central de Programas…", i: "storefront", c: "plasma-discover" },
        { sep: true },
        { t: "Itens Recentes", sub: true },
        { sep: true },
        { t: "Forçar Encerrar…", a: "⌥⌘⎋", c: "$HOME/.local/bin/encerrar-apps" },
        { sep: true },
        { t: "Repousar", c: "systemctl suspend" },
        { t: "Reiniciar…", c: "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot" },
        { t: "Desligar…", c: "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptShutDown" },
        { sep: true },
        { t: "Bloquear Tela", a: "⌘L", c: "loginctl lock-session" },
        { t: "Finalizar Sessão de " + win.usuario + "…", a: "⌃⌥⌦", c: "qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptLogout" }
    ]
    readonly property var linhasSub: recentes.length
        ? recentes.map(r => ({ t: r.nome, c: "xdg-open " + citar(r.url) })).concat([{ sep: true }, { t: "Limpar Menu", c: "rm -f ~/.local/share/recently-used.xbel" }])
        : [{ t: "Nenhum Documento", desativado: true }]

    // ---- abrir / fechar ----------------------------------------------------------------------------
    property bool podeFechar: false
    Timer { interval: 300; running: true; onTriggered: win.podeFechar = true }
    onActiveChanged: if (!active && podeFechar) sair()
    function sair() { if (!fecha.running) fecha.start() }
    Component.onCompleted: { requestActivate(); teclas.forceActiveFocus() }

    // ---- teclado: ↑ ↓ andam, → abre o submenu, ← volta, Enter escolhe, Esc fecha -----------------
    property int sel: -1
    property int selSub: -1
    property bool noSub: false
    function proximo(lista, de, passo) {
        let i = de
        for (let n = 0; n < lista.length; n++) {
            i = (i + passo + lista.length) % lista.length
            if (!lista[i].sep && !lista[i].desativado) return i
        }
        return de
    }
    function escolher(item) {
        if (!item || item.desativado) return
        if (item.sub) { noSub = true; selSub = proximo(linhasSub, -1, 1); return }
        rodar(item.c)
    }
    Item {
        id: teclas
        focus: true
        Keys.onEscapePressed: win.noSub ? (win.noSub = false) : win.sair()
        Keys.onDownPressed: win.noSub ? (win.selSub = win.proximo(win.linhasSub, win.selSub, 1)) : (win.sel = win.proximo(win.itens, win.sel, 1))
        Keys.onUpPressed: win.noSub ? (win.selSub = win.proximo(win.linhasSub, win.selSub, -1)) : (win.sel = win.proximo(win.itens, win.sel < 0 ? 0 : win.sel, -1))
        Keys.onRightPressed: if (!win.noSub && win.sel >= 0 && win.itens[win.sel].sub) win.escolher(win.itens[win.sel])
        Keys.onLeftPressed: win.noSub = false
        Keys.onReturnPressed: win.noSub ? win.escolher(win.linhasSub[win.selSub]) : win.escolher(win.itens[win.sel])
        Keys.onEnterPressed: win.noSub ? win.escolher(win.linhasSub[win.selSub]) : win.escolher(win.itens[win.sel])
    }

    // tocar fora do cartão (na folga transparente) fecha
    MouseArea { anchors.fill: parent; onClicked: win.sair() }

    component Cartao: Item {
        default property alias conteudo: col.data
        width: win.largura
        height: col.height + 10
        AreaDeVidro { anchors.fill: parent; raio: 12; contraste: true }
        Squircle { anchors.fill: parent; radius: 12; color: win.fundo; border.width: 1; border.color: Tema.contorno }
        MouseArea { anchors.fill: parent }   // não fecha ao tocar no cartão
        Column { id: col; x: 5; y: 5; width: parent.width - 10 }
    }
    component Linha: Item {
        id: ln
        property var dados
        property bool marcada: false
        signal escolhida()
        signal entrou()
        width: parent ? parent.width : 0
        height: dados.sep ? 11 : 24
        Rectangle { visible: !!ln.dados.sep; anchors.centerIn: parent; width: parent.width - 18; height: 1; color: Tema.realceMedio }
        Squircle {   // concêntrico: menu de 12 com 5 de margem
            visible: !ln.dados.sep
            anchors.fill: parent; radius: 7
            color: ln.marcada && !ln.dados.desativado ? win.azul : "transparent"
            Icone {
                visible: !!ln.dados.i
                x: 10; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
                nome: ln.dados.i || ""; peso: "regular"; cor: win.texto
            }
            Text {
                x: ln.dados.i ? 34 : 10; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - (atalho.visible ? atalho.width + 18 : 24); elide: Text.ElideRight
                text: ln.dados.t || ""; color: ln.dados.desativado ? win.texto2 : win.texto
                font.family: Tema.fonte; font.pixelSize: Tema.corpo
            }
            Text {
                id: atalho
                visible: !!ln.dados.a
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                text: ln.dados.a || ""; color: ln.marcada ? Qt.rgba(1, 1, 1, 0.75) : win.texto2
                font.family: Tema.fonte; font.pixelSize: Tema.corpo
            }
            Icone {
                visible: !!ln.dados.sub
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                width: 10; height: 10; nome: "caret-right"; peso: "bold"; cor: win.texto
            }
            HoverHandler { onHoveredChanged: if (hovered) ln.entrou() }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: ln.escolhida() }
        }
    }

    Item {
        id: conteudoMenu
        anchors.fill: parent
        opacity: 0
        Cartao {
            id: cartao
            x: win.folga; y: win.folga
            Repeater {
                model: win.itens
                Linha {
                    id: lm
                    required property var modelData
                    required property int index
                    dados: modelData
                    marcada: win.sel === index || (!!modelData.sub && win.noSub)
                    onEntrou: { win.sel = index; win.noSub = !!modelData.sub; if (modelData.sub) { win.subY = lm.y; win.selSub = -1 } }
                    onEscolhida: win.escolher(modelData)
                }
            }
        }
        Cartao {
            id: sub
            visible: win.noSub
            x: cartao.x + cartao.width + 2
            y: win.folga + win.subY - 5
            Repeater {
                model: win.linhasSub
                Linha {
                    required property var modelData
                    required property int index
                    dados: modelData
                    marcada: win.selSub === index
                    onEntrou: win.selSub = index
                    onEscolhida: win.escolher(modelData)
                }
            }
        }
    }
    property real subY: 0

    // abre com um fade curto (Mac: ~0,1 s), fecha mais rápido ainda
    NumberAnimation { running: true; target: conteudoMenu; property: "opacity"; to: 1; duration: 110; easing.type: Easing.OutQuad }
    SequentialAnimation {
        id: fecha
        NumberAnimation { target: conteudoMenu; property: "opacity"; to: 0; duration: 90 }
        ScriptAction { script: Qt.quit() }
    }
}
