// Spotlight do macOS 26/27 (⌘Espaço) sobre a busca do KDE (Milou/KRunner: apps, arquivos,
// calculadora, conversões, comandos, configurações). Barra em cápsula no alto da tela; os
// resultados aparecem embaixo, agrupados por tipo. ↑↓ escolhe, Enter abre, Esc limpa e fecha.
// Residente (spotlight.service, --residente): só mostra/esconde a janela, como o Apps.
// Rodar: spotlight (alterna)
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import org.redrix.vidro

Window {
    id: win
    readonly property bool residente: Qt.application.arguments.indexOf("--residente") >= 0
    visible: !residente
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Spotlight"
    width: 680; height: 520

    LayerShell.Window.scope: "spotlight"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.margins.top: Math.round(Screen.height * 0.2)
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    AreaDeEntrada { visible: false }

    readonly property color texto: Tema.texto
    readonly property color texto2: Qt.rgba(1, 1, 1, 0.5)
    readonly property real alturaBarra: 54

    Milou.ResultsModel { id: resultados; limit: 14; queryString: campo.text }
    readonly property bool temResultados: campo.text !== "" && lista.count > 0

    function mostrar() {
        saida.stop(); campo.text = ""; lista.currentIndex = 0
        raiz.opacity = 0; raiz.scale = 0.97
        visible = true; requestActivate(); campo.forceActiveFocus(); entrada.restart()
    }
    function sair() { if (!saida.running && visible) saida.start() }
    function abrir(i) {
        if (i < 0 || i >= lista.count) return
        resultados.run(resultados.index(i, 0))
        sair()
    }
    ServicoDBus {
        nome: "org.redrix.Spotlight"
        estado: win.visible ? "aberto|" + lista.count : "fechado"
        onChamada: (tipo) => { if (tipo === "alternar") win.visible && !saida.running ? win.sair() : win.mostrar() }
    }
    onActiveChanged: if (!active && visible) sair()
    Component.onCompleted: if (!residente) mostrar()

    Item {
        id: raiz
        anchors.fill: parent
        transformOrigin: Item.Top

        ParallelAnimation {
            id: entrada
            NumberAnimation { target: raiz; property: "opacity"; to: 1; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: raiz; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            id: saida
            ParallelAnimation {
                NumberAnimation { target: raiz; property: "opacity"; to: 0; duration: 110; easing.type: Easing.InCubic }
                NumberAnimation { target: raiz; property: "scale"; to: 0.98; duration: 110; easing.type: Easing.InCubic }
            }
            ScriptAction { script: { if (win.residente) { win.visible = false; win.releaseResources() } else Qt.quit() } }
        }

        // uma superfície só: a cápsula vira um cartão quando chegam resultados
        Item {
            id: cartao
            width: parent.width
            height: win.temResultados ? Math.min(parent.height, win.alturaBarra + 8 + lista.contentHeight + 10) : win.alturaBarra
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            AreaDeEntrada { anchors.fill: parent }
            AreaDeVidro { anchors.fill: parent; raio: win.temResultados ? 22 : height / 2; contraste: true }
            Squircle {
                anchors.fill: parent; radius: win.temResultados ? 22 : height / 2
                color: Qt.rgba(0.09, 0.09, 0.11, 0.86)
                border.width: 1; border.color: Tema.contorno
            }

            // ---- barra de busca ----
            Item {
                width: parent.width; height: win.alturaBarra
                Icone { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; nome: "magnifying-glass"; peso: "bold"; cor: win.texto2 }
                TextInput {
                    id: campo
                    x: 54; width: parent.width - 54 - 20; anchors.verticalCenter: parent.verticalCenter
                    color: win.texto; font.family: Tema.fonte; font.pixelSize: Tema.titulo1
                    selectByMouse: true; clip: true
                    onTextChanged: lista.currentIndex = 0
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !parent.text
                        text: "Busca do Spotlight"; color: win.texto2; font: parent.font
                    }
                    Keys.onPressed: (ev) => {
                        if (ev.key === Qt.Key_Escape) { if (text) text = ""; else win.sair() }
                        else if (ev.key === Qt.Key_Down) lista.currentIndex = Math.min(lista.count - 1, lista.currentIndex + 1)
                        else if (ev.key === Qt.Key_Up) lista.currentIndex = Math.max(0, lista.currentIndex - 1)
                        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) win.abrir(lista.currentIndex)
                        else return
                        ev.accepted = true
                    }
                }
            }
            Rectangle { y: win.alturaBarra; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.08); visible: win.temResultados }

            // ---- resultados, agrupados por tipo ----
            ListView {
                id: lista
                x: 8; y: win.alturaBarra + 6; width: parent.width - 16
                height: parent.height - y - 6
                visible: win.temResultados
                clip: true; interactive: contentHeight > height
                model: resultados
                highlightMoveDuration: 0
                section.property: "category"
                section.delegate: Text {
                    required property string section
                    leftPadding: 12; topPadding: 8; bottomPadding: 3
                    text: section; color: win.texto2; font.family: Tema.fonte; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold
                }
                delegate: Squircle {   // concêntrico: cartão de 22 com 8 de margem
                    id: linha
                    required property int index
                    required property var model
                    width: lista.width; height: 38; radius: 14
                    color: ListView.isCurrentItem ? Tema.azulSelecao : hl.hovered ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                    Kirigami.Icon {
                        id: ic
                        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
                        source: linha.model.decoration ?? ""; fallback: "application-x-executable"
                    }
                    Text {
                        x: 44; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - sub.implicitWidth - 24; elide: Text.ElideRight
                        text: linha.model.display ?? ""; color: win.texto; font.family: Tema.fonte; font.pixelSize: 14
                    }
                    Text {
                        id: sub
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.4); elide: Text.ElideMiddle
                        text: linha.model.subtext ?? ""; color: linha.ListView.isCurrentItem ? Qt.rgba(1, 1, 1, 0.75) : win.texto2
                        font.family: Tema.fonte; font.pixelSize: Tema.chamada
                    }
                    HoverHandler { id: hl }
                    TapHandler { onTapped: win.abrir(linha.index) }
                }
            }
        }
    }
}
