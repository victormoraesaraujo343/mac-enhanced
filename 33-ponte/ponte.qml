// Membrana da Ponte: ao empurrar o mouse contra uma borda que leva ao outro aparelho, surge ali uma
// membrana de luz (como a do iPhone ao aproximar de outro aparelho). Ela cede onde o cursor empurra
// e fica cada vez mais dura e mais clara, como um balão esticando; ao passar do limite, estoura e o
// cursor atravessa. Se o empurrão para ou recua, ela volta com mola e some.
// Recebe o progresso do relé (ponte.py): mostrar("empurrao", 0..1000, "borda|x|y|nome").
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.redrix.vidro

Window {
    id: win
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    visible: false
    title: "Ponte"

    // medidas: L ao longo da borda, D para dentro da tela
    readonly property real comprimento: 560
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
    // onde o cursor está, no eixo da borda, dentro da janela (no quadro canônico da membrana)
    readonly property real centro: {
        const local = (vertical ? cursorY : cursorX) - inicio
        return borda === "top" ? comprimento - local : local
    }

    // ---- estado ----------------------------------------------------------------------------------
    property real alvo: 0                    // progresso do empurrão (0..1), do Lan Mouse
    property real p: alvo                    // o mesmo, com mola: ao soltar, a membrana balança
    Behavior on p { SpringAnimation { spring: 5; damping: 0.26; epsilon: 0.002 } }
    property real presenca: 0                // a membrana surgindo (0..1)
    property real estouro: 0                 // 0..1 durante o estouro
    property bool ativo: false
    // rigidez: cede fácil no começo e endurece perto do limite (balão)
    readonly property real tensao: (1 - Math.exp(-3 * Math.max(0, p))) / (1 - Math.exp(-3))
    // o balão: encosta já com uma covinha onde está o cursor; empurrando, incha e a covinha afunda
    readonly property real espessura: (26 + 44 * tensao) * presenca * (1 - estouro)
    // o cursor fica preso na borda: a ponta da covinha encosta nele (dedo apertando o balão)
    readonly property real afundado: espessura
    readonly property real covinha: 16 + 10 * tensao          // largura da covinha (desvio)
    readonly property real abertura: 64 + 26 * tensao       // meia-largura do balão (desvio do sino)

    function empurrao(valor, texto) {
        const v = valor / 1000
        const c = texto.split("|")
        if (!ativo && v < 1) {
            if (c[0]) borda = c[0]
            cursorX = Number(c[1]); cursorY = Number(c[2]); outro = c[3] || ""
            some.stop(); sumir.stop(); estouro = 0
            alvo = 0; presenca = 0
            ativo = true; visible = true
            surgir.restart()
            return
        }
        if (!ativo) return
        if (v >= 1) { alvo = 1; estourar.restart(); return }
        alvo = v
        if (v === 0) some.restart()          // desistiu: volta com mola e some
        else some.stop()
    }
    ServicoDBus {
        nome: "org.redrix.Ponte"
        estado: win.ativo ? win.borda + "|" + win.alvo.toFixed(2) : "parada"
        onChamada: (tipo, valor, texto) => { if (tipo === "empurrao") win.empurrao(valor, texto) }
    }

    NumberAnimation { id: surgir; target: win; property: "presenca"; from: 0; to: 1; duration: 180; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
    Timer { id: some; interval: 650; onTriggered: sumir.restart() }
    SequentialAnimation {
        id: sumir
        NumberAnimation { target: win; property: "presenca"; to: 0; duration: 200; easing.type: Easing.InCubic }
        ScriptAction { script: { win.ativo = false; win.visible = false } }
    }
    SequentialAnimation {
        id: estourar
        ScriptAction { script: some.stop() }
        NumberAnimation { target: win; property: "estouro"; from: 0; to: 1; duration: 320; easing.type: Easing.OutCubic }
        ScriptAction { script: { win.ativo = false; win.visible = false; win.estouro = 0; win.presenca = 0 } }
    }

    // ---- membrana, desenhada com a borda à esquerda e virada para a borda de verdade ---------------
    Item {
        id: canon
        width: win.fundo; height: win.comprimento
        transformOrigin: Item.TopLeft
        x: win.borda === "right" ? win.fundo : win.borda === "top" ? win.comprimento : 0
        y: win.borda === "bottom" ? win.fundo : 0
        rotation: win.borda === "top" ? 90 : win.borda === "bottom" ? -90 : 0
        transform: Scale { xScale: win.borda === "right" ? -1 : 1 }

        // perfil: um sino ao longo da borda, com a covinha onde o cursor empurra
        function perfil(esp, afundar, largura) {
            const n = 72, pts = [Qt.point(0, 0)]
            const s = largura, sd = win.covinha
            for (let i = 0; i <= n; i++) {
                const a = win.comprimento * i / n, z = (a - win.centro) / s, zd = (a - win.centro) / sd
                const d = Math.max(0, esp * Math.exp(-z * z / 2) - afundar * Math.exp(-zd * zd / 2))
                pts.push(Qt.point(d, a))
            }
            pts.push(Qt.point(0, win.comprimento))
            return pts
        }

        Shape {   // halo
            anchors.fill: parent
            opacity: 0.35 * win.presenca * (1 - win.estouro)
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: win.espessura * 1.4 + 1; y2: 0
                    GradientStop { position: 0; color: Qt.rgba(0.55, 0.75, 1, 0.9) }
                    GradientStop { position: 1; color: Qt.rgba(0.35, 0.55, 1, 0) }
                }
                PathPolyline { path: canon.perfil(win.espessura * 1.4, win.afundado * 1.4, win.abertura * 1.25) }
            }
        }
        Shape {   // membrana
            anchors.fill: parent
            opacity: win.presenca
            ShapePath {
                // a superfície fica mais clara e fina conforme estica
                strokeWidth: 1.2 + 0.8 * win.tensao
                strokeColor: Qt.rgba(1, 1, 1, 0.35 + 0.6 * win.tensao)
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: win.espessura + 1; y2: 0
                    GradientStop { position: 0; color: Qt.rgba(0.80, 0.90, 1, 0.95) }
                    GradientStop { position: 0.7; color: Qt.rgba(0.50, 0.70, 1, 0.55 + 0.3 * win.tensao) }
                    GradientStop { position: 1; color: Qt.rgba(0.45, 0.65, 1, 0.25) }
                }
                PathPolyline { path: canon.perfil(win.espessura, win.afundado, win.abertura) }
            }
        }
        // estouro: anel e clarão que vão para o outro lado
        Rectangle {
            visible: win.estouro > 0
            width: 40 + 240 * win.estouro; height: width; radius: width / 2
            x: -width / 2; y: win.centro - height / 2
            color: "transparent"
            border.width: 4 * (1 - win.estouro) + 0.5; border.color: Qt.rgba(0.85, 0.93, 1, 1 - win.estouro)
        }
        Rectangle {
            visible: win.estouro > 0
            width: 46 * (1 - win.estouro * 0.5); height: width * 2.2; radius: width / 2
            x: -width / 2; y: win.centro - height / 2
            color: Qt.rgba(1, 1, 1, 0.9 * (1 - win.estouro))
        }
    }

    // para onde vai: aparece quando a membrana já está esticada
    Squircle {
        id: chip
        readonly property real dentro: 22 + win.espessura
        readonly property real meio: win.borda === "top" ? win.comprimento - win.centro : win.centro
        width: linhaChip.implicitWidth + 22; height: 30; radius: 15
        x: win.borda === "left" ? dentro : win.borda === "right" ? win.width - dentro - width : Math.max(0, Math.min(win.width - width, meio - width / 2))
        y: win.borda === "top" ? dentro : win.borda === "bottom" ? win.height - dentro - height : Math.max(0, Math.min(win.height - height, meio - height / 2))
        color: Qt.rgba(0.08, 0.08, 0.10, 0.88)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
        opacity: Math.max(0, Math.min(1, (win.p - 0.3) / 0.25)) * win.presenca * Math.max(0, 1 - 3 * win.estouro)
        visible: opacity > 0.01 && win.outro !== ""
        Row {
            id: linhaChip
            anchors.centerIn: parent; spacing: 7
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
                source: /note|lap/i.test(win.outro) ? "computer-laptop" : "computer"
            }
            Text { anchors.verticalCenter: parent.verticalCenter; text: win.outro; color: "white"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
        }
    }
}
