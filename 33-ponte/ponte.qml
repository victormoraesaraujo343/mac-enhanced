// Fenda da Ponte (modelo aprovado no laboratório, laboratorio/ponte): ao empurrar o mouse contra uma
// borda que leva ao outro aparelho, surge ali uma linha de luz branca que cresce e brilha com a
// força; perto do limite aparece o nome do outro aparelho; no limite ela se abre e o cursor passa.
// Se o empurrão para ou recua, ela encolhe com mola e some. No aparelho de destino, a mesma fenda se
// abre onde o cursor reaparece e se fecha.
// Recebe do relé (ponte.py): mostrar("empurrao", 0..1000, "borda|x|y|nome") e mostrar("chegada", 0, "borda|x|y|").
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Effects
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.redrix.vidro

Window {
    id: win
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    visible: false
    title: "Ponte"

    // medidas: comprimento ao longo da borda, fundo para dentro da tela
    readonly property real comprimento: 400
    readonly property real fundo: 240
    property string borda: "right"
    readonly property bool vertical: borda === "left" || borda === "right"
    property real cursorX: 0
    property real cursorY: 0
    property string outro: ""
    width: vertical ? fundo : comprimento
    height: vertical ? comprimento : fundo

    LayerShell.Window.scope: "ponte"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.anchors: borda === "left" ? (LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop)
                             : borda === "right" ? (LayerShell.Window.AnchorRight | LayerShell.Window.AnchorTop)
                             : borda === "top" ? (LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft)
                             : (LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft)
    // a janela fica centrada no cursor ao longo da borda (sem sair da tela)
    readonly property real inicio: vertical ? Math.max(0, Math.min(Screen.height - comprimento, cursorY - comprimento / 2))
                                            : Math.max(0, Math.min(Screen.width - comprimento, cursorX - comprimento / 2))
    LayerShell.Window.margins.top: vertical ? inicio : 0
    LayerShell.Window.margins.left: vertical ? 0 : inicio
    readonly property real centro: {
        const local = (vertical ? cursorY : cursorX) - inicio
        return borda === "top" ? comprimento - local : local
    }

    // ---- estado ----------------------------------------------------------------------------------
    property string modo: ""                 // "", empurro, solta, estouro, chegada
    property real alvo: 0                    // progresso do empurrão (0..1), do Lan Mouse
    property real p: alvo                    // o mesmo, com mola: ao soltar, a linha balança
    Behavior on p { SpringAnimation { spring: 5; damping: 0.32; epsilon: 0.002 } }
    property real presenca: 0                // surgindo (0..1)
    property real e: 0                       // 0..1 durante a abertura
    // endurece no fim: cresce rápido no começo e cada vez menos perto do limite
    readonly property real t: (1 - Math.exp(-3 * Math.max(0, p))) / (1 - Math.exp(-3))
    readonly property real comp: (40 + 260 * t) * presenca
    readonly property real larg: 3 + 5 * t

    function posicionar(c) {
        if (c[0]) borda = c[0]
        cursorX = Number(c[1]); cursorY = Number(c[2]); outro = c[3] || ""
    }
    function empurrao(valor, texto) {
        const v = valor / 1000
        const c = texto.split("|")
        if (modo !== "empurro" && modo !== "solta" && v < 1) {
            posicionar(c)
            some.stop(); sumir.stop(); abrir.stop(); e = 0
            alvo = 0; presenca = 0
            modo = "empurro"; visible = true
            surgir.restart()
            return
        }
        if (modo !== "empurro" && modo !== "solta") return
        if (v >= 1) { alvo = 1; some.stop(); modo = "estouro"; abrir.duracao = 320; abrir.restart(); return }
        alvo = v
        if (v === 0) { modo = "solta"; some.restart() }
        else { modo = "empurro"; some.stop(); sumir.stop(); presenca = 1 }
    }
    function chegada(texto) {
        posicionar(texto.split("|"))
        some.stop(); sumir.stop(); surgir.stop(); e = 0
        alvo = 0; presenca = 1
        modo = "chegada"; visible = true
        abrir.duracao = 450; abrir.restart()
    }
    ServicoDBus {
        nome: "org.redrix.Ponte"
        estado: win.modo ? win.modo + "|" + win.borda + "|" + win.alvo.toFixed(2) : "parada"
        onChamada: (tipo, valor, texto) => {
            if (tipo === "empurrao") win.empurrao(valor, texto)
            else if (tipo === "chegada") win.chegada(texto)
        }
    }

    NumberAnimation { id: surgir; target: win; property: "presenca"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
    Timer { id: some; interval: 450; onTriggered: sumir.restart() }
    SequentialAnimation {
        id: sumir
        NumberAnimation { target: win; property: "presenca"; to: 0; duration: 180; easing.type: Easing.InCubic }
        ScriptAction { script: { win.modo = ""; win.visible = false } }
    }
    SequentialAnimation {
        id: abrir
        property int duracao: 320
        NumberAnimation { target: win; property: "e"; from: 0; to: 1; duration: abrir.duracao; easing.type: Easing.OutCubic }
        ScriptAction { script: { win.modo = ""; win.visible = false; win.e = 0; win.presenca = 0 } }
    }

    // ---- desenhada com a borda à esquerda e virada para a borda de verdade -------------------------
    Item {
        id: canon
        width: win.fundo; height: win.comprimento
        transformOrigin: Item.TopLeft
        x: win.borda === "right" ? win.fundo : win.borda === "top" ? win.comprimento : 0
        y: win.borda === "bottom" ? win.fundo : 0
        rotation: win.borda === "top" ? 90 : win.borda === "bottom" ? -90 : 0
        transform: Scale { xScale: win.borda === "right" ? -1 : 1 }

        // a linha, com brilho que cresce junto
        Rectangle {
            id: linha
            visible: win.modo === "empurro" || win.modo === "solta"
            x: 0; y: win.centro - height / 2
            width: win.larg; height: Math.max(0, win.comp); radius: width / 2
            color: "white"
            opacity: 0.55 + 0.45 * win.t
            layer.enabled: visible
            layer.effect: MultiEffect {
                autoPaddingEnabled: true
                shadowEnabled: true; shadowColor: "white"; shadowBlur: 0.5 + 0.5 * win.t
                shadowHorizontalOffset: 0; shadowVerticalOffset: 0; shadowOpacity: 0.5 + 0.5 * win.t
                blurMax: 48
            }
        }
        // a abertura (de um lado o cursor entra; do outro, sai e ela se fecha)
        Shape {
            visible: win.modo === "estouro" || win.modo === "chegada"
            anchors.fill: parent
            opacity: 1 - win.e
            preferredRendererType: Shape.CurveRenderer
            readonly property real rx: Math.max(0.5, win.modo === "chegada" ? 30 * (1 - win.e)
                                                                            : 30 * Math.sin(Math.PI * Math.min(1, win.e * 1.3)))
            readonly property real ry: (win.modo === "chegada" ? 130 : Math.max(20, 150)) * (1 - 0.25 * win.e)
            id: abertura
            ShapePath {
                strokeWidth: 3; strokeColor: "white"; fillColor: Qt.rgba(1, 1, 1, 0.3)
                startX: 0; startY: win.centro - abertura.ry
                PathArc { x: 0; y: win.centro + abertura.ry; radiusX: abertura.rx; radiusY: abertura.ry; direction: PathArc.Clockwise }
            }
        }
    }

    // para onde vai: aparece perto do fim
    Squircle {
        id: chip
        readonly property real dentro: 44 + 10 * win.t
        readonly property real meio: win.borda === "top" ? win.comprimento - win.centro : win.centro
        width: linhaChip.implicitWidth + 22; height: 30; radius: 15
        x: win.borda === "left" ? dentro : win.borda === "right" ? win.width - dentro - width : Math.max(0, Math.min(win.width - width, meio - width / 2))
        y: win.borda === "top" ? dentro : win.borda === "bottom" ? win.height - dentro - height : Math.max(0, Math.min(win.height - height, meio - height / 2))
        color: Qt.rgba(0.08, 0.08, 0.10, 0.88)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
        opacity: win.modo === "chegada" ? 0 : Math.max(0, Math.min(1, (win.p - 0.35) / 0.25)) * win.presenca * Math.max(0, 1 - 3 * win.e)
        visible: opacity > 0.01 && win.outro !== ""
        Row {
            id: linhaChip
            anchors.centerIn: parent; spacing: 7
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
                source: /note|lap/i.test(win.outro) ? "computer-laptop" : "computer"
            }
            Text { anchors.verticalCenter: parent.verticalCenter; text: win.outro; color: "white"; font.family: Tema.fonte; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
        }
    }
}
