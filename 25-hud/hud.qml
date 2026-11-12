// Indicador de volume, brilho, luz do teclado e microfone no estilo do macOS 26/27: uma cápsula de
// vidro escuro no canto superior direito, logo abaixo da barra, com o símbolo e a barra de nível;
// aparece ao apertar as teclas e some sozinha. Substitui o popup do Plasma (desligado no instalar).
// Recebe pelo DBus (org.redrix.Hud), alimentado por ouvinte.py. Teste:
//   qdbus6 org.redrix.Hud /Hud org.redrix.Hud.mostrar volume 40 ""
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.redrix.vidro

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Indicador"
    width: 300; height: 72

    LayerShell.Window.scope: "hud"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.top: 2
    LayerShell.Window.margins.right: 4
    // exclusionZone 0 (padrão): o compositor põe a janela abaixo da barra, como o HUD do Mac
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // só mostra: não recebe clique nem toque (a região de entrada fica vazia)
    AreaDeEntrada { visible: false }

    property string tipo: "volume"
    property real nivel: 0            // 0..1 (acima de 1 = volume com reforço)
    property string texto: ""
    property string iconeTexto: ""
    property bool mostrando: false

    readonly property string simbolo: {
        if (tipo === "volume") return nivel <= 0 ? "speaker-x" : nivel < 0.34 ? "speaker-none" : nivel < 0.67 ? "speaker-low" : "speaker-high"
        if (tipo === "brilho") return nivel < 0.5 ? "sun-dim" : "sun"
        if (tipo === "teclado") return "keyboard"
        if (tipo === "microfone") return nivel <= 0 ? "microphone-slash" : "microphone"
        return ""
    }

    ServicoDBus {
        nome: "org.redrix.Hud"
        estado: (win.mostrando ? "mostrando" : "escondido") + "|" + win.tipo + "|" + Math.round(win.nivel * 100)
        onChamada: (t, v, txt) => {
            if (t === "texto") { win.tipo = "texto"; win.texto = txt.split("|")[1] ?? txt; win.iconeTexto = txt.split("|")[0] }
            else { win.tipo = t; win.nivel = Math.max(0, v) / 100; win.texto = txt }
            win.mostrando = true; esconder.restart()
        }
    }
    Timer { id: esconder; interval: 1500; onTriggered: win.mostrando = false }

    Item {
        id: capsula
        anchors.right: parent.right; anchors.rightMargin: 6
        y: 6
        width: 280; height: 52
        opacity: win.mostrando ? 1 : 0
        scale: win.mostrando ? 1 : 0.96
        transformOrigin: Item.TopRight
        Behavior on opacity { NumberAnimation { duration: win.mostrando ? 120 : 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        visible: opacity > 0.01

        AreaDeVidro { anchors.fill: parent; raio: 26; contraste: true }
        Squircle {
            anchors.fill: parent; radius: 26
            color: Qt.rgba(0.10, 0.10, 0.12, 0.72)
            border.width: 1; border.color: Tema.separador
        }
        Icone {
            id: ic
            visible: win.tipo !== "texto"
            x: 18; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20
            nome: win.simbolo; cor: Tema.texto
        }
        Kirigami.Icon {
            id: iconeTexto
            visible: win.tipo === "texto" && valid   // ícone que não existe: só o texto
            x: 16; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22
            source: win.iconeTexto; isMask: true; color: Tema.texto
        }
        // barra de nível (some quando é só texto)
        Item {
            visible: win.tipo !== "texto"
            anchors { left: ic.right; leftMargin: 14; right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
            height: 6
            Rectangle { anchors.fill: parent; radius: 3; color: Tema.realceForte }
            Rectangle {
                height: parent.height; radius: 3
                width: Math.max(win.nivel > 0 ? 6 : 0, parent.width * Math.min(1, win.nivel))
                color: win.nivel > 1 ? Tema.laranja : Tema.texto
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            visible: win.tipo === "texto"
            anchors { left: parent.left; leftMargin: iconeTexto.visible ? 50 : 20; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight; text: win.texto
            color: Tema.texto; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold
        }
    }
}
