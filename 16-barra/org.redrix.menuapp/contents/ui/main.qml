// Menu do app na barra de cima, como o do macOS: títulos em 13 pt; os que não cabem antes do
// notch somem inteiros (o applet do KDE cortava "Pesquisa" no meio); clicar abre o menu suspenso
// escuro com atalhos à direita e submenus ›; com um menu aberto, passar sobre outro título troca
// de menu; Esc/clique fora fecha. O menu vem do próprio app (com.canonical.dbusmenu, MenuDBus).
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQml
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.layershell as LayerShell
import org.redrix.vidro

PlasmoidItem {
    id: raiz
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // ---- menu do app ativo -----------------------------------------------------------------------
    TaskManager.TasksModel { id: tarefas; filterByVirtualDesktop: false; filterByActivity: false }
    property var ativa: null
    Instantiator {
        model: tarefas
        delegate: QtObject {
            required property var model
            readonly property bool ativo: model.IsActive === true
            onAtivoChanged: if (ativo) raiz.ativa = model
            Component.onCompleted: if (ativo) raiz.ativa = model
        }
    }
    MenuDBus {
        id: menu
        servico: raiz.ativa ? (raiz.ativa.ApplicationMenuServiceName || "") : ""
        caminho: raiz.ativa ? (raiz.ativa.ApplicationMenuObjectPath || "") : ""
    }
    // tira separadores do começo/fim e repetidos
    function limpar(lista) {
        const r = []
        for (const i of lista) {
            if (i.separador && (r.length === 0 || r[r.length - 1].separador)) continue
            r.push(i)
        }
        while (r.length && r[r.length - 1].separador) r.pop()
        return r
    }
    // atalhos com os símbolos do Mac
    function simbolos(a) {
        return a.replace("Ctrl+", "⌃").replace("Shift+", "⇧").replace("Alt+", "⌥").replace("Meta+", "⌘")
                .replace("Return", "↩").replace("Backspace", "⌫").replace("Delete", "⌦").replace("Escape", "⎋")
                .replace("Left", "←").replace("Right", "→").replace("Up", "↑").replace("Down", "↓").replace("Space", "␣")
    }

    property int aberto: -1               // índice do título com o menu aberto
    property int ultimoClique: -1
    // o kded (módulo appmenu) só pede os menus aos apps quando existe "org.kde.kappmenuview" no
    // barramento — quem registrava era o applet de menu do KDE que este substitui
    ServicoDBus { nome: "org.kde.kappmenuview"; caminho: "" }
    // estado para os testes: serviço|caminho|nº de menus|app ativo
    ServicoDBus { nome: "org.redrix.MenuApp"; estado: menu.servico + "|" + menu.caminho + "|" + menu.itens.length + "|" + (raiz.ativa ? raiz.ativa.AppName : "-") + "|aberto=" + raiz.aberto + "|clicado=" + raiz.ultimoClique }
    readonly property color cor: Kirigami.Theme.textColor

    fullRepresentation: Item {
        id: barra
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: linha.implicitWidth
        clip: false

        // até onde dá para ir: a borda esquerda do notch (meio da tela - metade do notch - folga)
        readonly property real limite: {
            const p = barra.mapToGlobal(0, 0)
            const tela = barra.Window.window ? barra.Window.window.screen : null
            const meio = tela ? tela.virtualX + tela.width / 2 : Screen.width / 2
            return Math.max(0, meio - 100 - 12 - p.x)
        }

        Row {
            id: linha
            height: parent.height
            spacing: 0
            // nome do app ativo em negrito, como o do Mac
            Item {
                visible: raiz.ativa !== null
                width: nomeApp.implicitWidth + 20; height: linha.height
                Text {
                    id: nomeApp
                    anchors.centerIn: parent
                    text: raiz.ativa ? (raiz.ativa.AppName || raiz.ativa.display || "") : ""
                    color: raiz.cor; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.Bold
                }
            }
            Repeater {
                model: menu.itens
                MouseArea {
                    id: titulo
                    required property var modelData
                    required property int index
                    // some inteiro se não couber antes do notch (como no Mac)
                    readonly property bool cabe: x + width <= barra.limite
                    visible: cabe
                    width: rotulo.implicitWidth + 20
                    height: linha.height
                    hoverEnabled: true
                    onClicked: raiz.aberto = raiz.aberto === index ? -1 : index
                    onContainsMouseChanged: if (containsMouse && raiz.aberto >= 0 && raiz.aberto !== index) raiz.aberto = index
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 22; radius: 11
                        color: Qt.rgba(1, 1, 1, raiz.aberto === titulo.index ? 0.18 : titulo.containsMouse ? 0.08 : 0)
                        Behavior on color { ColorAnimation { duration: 100 } }
                    }
                    Text {
                        id: rotulo
                        anchors.centerIn: parent
                        text: titulo.modelData.rotulo
                        color: raiz.cor
                        font.family: Tema.fonte; font.pixelSize: Tema.corpo
                    }
                }
            }
        }

        // ---- menu suspenso (janela própria, como os menus de status) --------------------------------
        Window {
            id: suspenso
            visible: raiz.aberto >= 0 && menu.itens.length > raiz.aberto
            color: "transparent"
            flags: Qt.FramelessWindowHint
            readonly property var tituloAberto: raiz.aberto >= 0 ? linha.children[raiz.aberto] : null
            // cobre a tela abaixo da barra enquanto aberto (o clique fora fecha, como no Mac) e NÃO
            // pega o foco: o nome do app continua na barra e passar pelos títulos troca de menu
            LayerShell.Window.scope: "menu-app"
            LayerShell.Window.layer: LayerShell.Window.LayerTop
            LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight | LayerShell.Window.AnchorBottom
            LayerShell.Window.margins.top: 0
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
            onVisibleChanged: if (visible) { raiz.sub = []; raiz.subY = 0; menu.vaiAbrir(menu.itens[raiz.aberto].id) }
            // clique fora das colunas fecha (TapHandler: não rouba o toque dos itens do menu)
            Item {
                anchors.fill: parent
                TapHandler {
                    onTapped: (ev) => {
                        const p = colunas.mapFromItem(null, ev.scenePosition.x, ev.scenePosition.y)
                        if (!colunas.contains(p)) raiz.aberto = -1
                    }
                }
            }
            Shortcut { sequence: "Escape"; onActivated: raiz.aberto = -1 }

            Row {
                id: colunas
                x: suspenso.tituloAberto ? Math.max(4, suspenso.tituloAberto.mapToGlobal(0, 0).x - 8) : 0
                y: 4
                spacing: 2
                Coluna { itens: raiz.aberto >= 0 && menu.itens[raiz.aberto] ? raiz.limpar(menu.itens[raiz.aberto].submenu) : []; nivel: 0 }
                Coluna { visible: raiz.sub.length > 0; itens: raiz.sub; nivel: 1; y: raiz.subY }
            }
        }
    }

    // submenu aberto (um nível, como a grande maioria dos menus de app)
    property var sub: []
    property int subId: -1
    property real subY: 0
    property var alturas: [0, 0]
    function alturaColuna(n) { return alturas[n] || 0 }

    component Coluna: Item {
        id: col
        property var itens: []
        property int nivel: 0
        width: 260
        height: lista.height + 10
        onHeightChanged: { const a = raiz.alturas.slice(); a[nivel] = height; raiz.alturas = a }
        AreaDeVidro { anchors.fill: parent; raio: 12; contraste: true }
        Squircle { anchors.fill: parent; radius: 12; color: Qt.rgba(0.11, 0.11, 0.13, 0.84); border.width: 1; border.color: Tema.contorno }
        Column {
            id: lista
            x: 5; y: 5; width: parent.width - 10
            Repeater {
                model: col.itens
                Loader {
                    required property var modelData
                    width: lista.width
                    height: modelData.separador ? 11 : 24
                    sourceComponent: modelData.separador ? separador : linhaMenu
                    Component {
                        id: separador
                        Item { Rectangle { anchors.centerIn: parent; width: parent.width - 18; height: 1; color: Tema.realceMedio } }
                    }
                    Component {
                        id: linhaMenu
                        Squircle {   // concêntrico: menu de 12 com 5 de margem
                            id: ln
                            radius: 7
                            readonly property bool ativo: modelData.ativo
                            readonly property bool destacado: hl.hovered && ativo
                            color: destacado || (col.nivel === 0 && modelData.temSubmenu && raiz.subId === modelData.id && raiz.sub.length > 0) ? Tema.azulSelecao : "transparent"
                            Text {
                                x: 6; anchors.verticalCenter: parent.verticalCenter
                                visible: modelData.marcado; text: modelData.tipoMarca === "radio" ? "•" : "✓"
                                color: "white"; font.pixelSize: Tema.chamada
                            }
                            Text {
                                x: 22; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - (at.visible ? at.implicitWidth + 16 : 24); elide: Text.ElideRight
                                text: modelData.rotulo
                                color: ln.ativo ? Tema.texto : Qt.rgba(1, 1, 1, 0.35)
                                font.family: Tema.fonte; font.pixelSize: Tema.corpo
                            }
                            Text {
                                id: at
                                visible: modelData.atalho !== "" && !modelData.temSubmenu
                                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                text: raiz.simbolos(modelData.atalho)
                                color: ln.destacado ? Qt.rgba(1, 1, 1, 0.8) : Qt.rgba(1, 1, 1, 0.4)
                                font.family: Tema.fonte; font.pixelSize: Tema.corpo
                            }
                            Icone {
                                visible: modelData.temSubmenu
                                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10; nome: "caret-right"; peso: "bold"; cor: Qt.rgba(1, 1, 1, ln.ativo ? 0.8 : 0.35)
                            }
                            HoverHandler {
                                id: hl
                                onHoveredChanged: if (hovered && col.nivel === 0) {
                                    if (modelData.temSubmenu && ln.ativo) {
                                        menu.vaiAbrir(modelData.id)
                                        raiz.sub = raiz.limpar(modelData.submenu); raiz.subId = modelData.id
                                        raiz.subY = ln.mapToItem(col, 0, 0).y - 5
                                    } else raiz.sub = []
                                }
                            }
                            TapHandler {
                                enabled: ln.ativo && !modelData.temSubmenu
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                onTapped: { const id = modelData.id; raiz.ultimoClique = id; menu.clicar(id); raiz.aberto = -1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
