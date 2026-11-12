// Central de Notificações do macOS 27: abre ao clicar na data/hora da barra; desliza da direita.
// Em cima, as notificações agrupadas por app (a mais nova por cima, as outras empilhadas atrás;
// tocar na pilha abre o grupo; × limpa); embaixo, widgets (Calendário pequeno, Bateria e o mês).
// Superfícies escuras (preferência do Victor), cartões de 22 pt de raio como os widgets do Mac.
// Histórico: registro.py (o Plasma não expõe o dele). Rodar: central-notificacoes (abre/fecha).
// Residente (--residente, dentro do redrix-sessao): fica carregada e só mostra/esconde, para poder
// seguir o dedo que desce do topo da tela (#39).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Window {
    id: win
    readonly property bool residente: Qt.application.arguments.indexOf("--residente") >= 0
    visible: !residente
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Central de Notificações"

    readonly property real largura: 344
    readonly property real folga: 10
    width: largura + 2 * folga
    height: Screen.height - 40

    LayerShell.Window.scope: "central-notificacoes"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.top: 2
    LayerShell.Window.margins.right: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand

    readonly property color texto: Tema.texto
    readonly property color texto2: Tema.textoSecundario
    readonly property color cartao: Qt.rgba(0.11, 0.11, 0.13, 0.78)
    readonly property color vermelho: Tema.vermelho

    // ---- dados -------------------------------------------------------------------------------
    readonly property string pasta: Qt.resolvedUrl(".").toString().replace("file://", "")
    property var lista: []
    property var bat: ({ tem: true, pct: 0, disco: 0, estado: "", tempo: "", tomada: false })
    property real agora: Date.now()
    P5S.DataSource {
        id: exec
        engine: "executable"
        interval: 2000
        // residente escondida não fica lendo (ao mostrar, lê na hora)
        connectedSources: win.visible ? ["cat ~/.local/share/redrix-notificacoes.json 2>/dev/null || echo []",
                                         "python3 '" + win.pasta + "../13-central-controle/cc.py' bateria"] : []
        onNewData: (fonte, dados) => {
            try {
                const d = JSON.parse(dados["stdout"] || "[]")
                if (fonte.startsWith("cat ")) win.lista = d
                else if (fonte.includes("cc.py")) win.bat = d
            } catch (e) {}
            win.agora = Date.now()
            if (fonte.includes("#")) disconnectSource(fonte)
        }
    }
    function rodar(cmd) { exec.connectSource("setsid -f sh -c " + citar(cmd) + " >/dev/null 2>&1 #" + Date.now()) }
    function citar(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function limpar(app) {
        win.lista = app ? win.lista.filter(n => n.app !== app) : []
        exec.connectSource("python3 '" + pasta + "registro.py' limpar" + (app ? " " + citar(app) : "") + " #" + Date.now())
    }
    // grupos por app, o mais recente primeiro
    readonly property var grupos: {
        const g = {}
        for (const n of lista) (g[n.app] = g[n.app] || []).push(n)
        return Object.keys(g).map(k => ({ app: k, itens: g[k].slice().reverse() }))
                             .sort((a, b) => b.itens[0].hora - a.itens[0].hora)
    }
    property string expandido: ""
    function quando(t) {
        const s = (agora / 1000 - t)
        if (s < 60) return "agora"
        if (s < 3600) return Math.floor(s / 60) + " min"
        const d = new Date(t * 1000), h = new Date()
        if (d.toDateString() === h.toDateString()) return Qt.formatTime(d, "HH:mm")
        return Qt.locale().toString(d, "ddd").replace(/\.$/, "")
    }

    // ---- abrir / fechar ------------------------------------------------------------------------
    property bool podeFechar: false
    Timer { id: liberarFechar; interval: 400; running: !win.residente; onTriggered: win.podeFechar = true }
    onActiveChanged: if (!active && podeFechar && !pux.emMovimento) sair()
    Shortcut { sequence: "Escape"; onActivated: win.expandido !== "" ? (win.expandido = "") : win.sair() }
    Component.onCompleted: if (!residente) requestActivate()
    function sair() { if (!fecha.running && visible) fecha.start() }
    // residente: tudo como na primeira abertura
    function preparar() {
        fecha.stop(); entra.stop(); pux.zerar(); deslizeToque.y = 0
        expandido = ""; rolar.contentY = 0; rolar.opacity = 0; rolar.deslize = 40
        podeFechar = false; liberarFechar.restart()
        visible = true
    }
    function mostrar() { preparar(); requestActivate(); entra.restart() }
    function esconder() { visible = false; pux.zerar(); deslizeToque.y = 0; fechouEm = Date.now(); releaseResources() }
    // clicar na data com o painel aberto: o clique fora já o fecha antes de o pedido chegar
    property real fechouEm: 0
    function alternar() {
        if (pux.emMovimento) return
        if (visible) { if (!fecha.running) sair() }
        else if (Date.now() - fechouEm > 400) mostrar()
    }
    ServicoDBus {
        nome: win.residente ? "org.redrix.Notificacoes" : ""
        estado: win.visible ? (pux.emMovimento ? "puxando" : "aberta") : "fechada"
        onChamada: (tipo, valor, texto) => {
            if (tipo === "alternar") win.alternar()
            else if (tipo === "fechar") win.sair()
            else if (tipo === "puxar") win.puxar(valor)
            else if (tipo === "puxarFim") { if (pux.puxando) pux.soltar(valor / 10000 * Screen.height) }
        }
    }
    // ---- deslizar do topo (#39) ------------------------------------------------------------------------
    // O 24-gestos/gestos.py avisa o dedo descendo da barra (fora do canto direito, que é da Central de
    // Controle). A coluna desce de baixo da barra acompanhando o dedo; soltando com embalo ou passando
    // da metade, abre; senão volta.
    readonly property real alturaVisivel: Math.min(rolar.height, coluna.height + 20)
    function puxar(valor) {
        if (!pux.puxando) {
            if (visible && !pux.emMovimento) return              // já aberta
            preparar()
            rolar.opacity = 1; rolar.deslize = 0
            deslizeToque.y = -alturaVisivel - 8
            requestActivate()
        }
        pux.puxar(valor / 10000 * Screen.height)
    }
    Puxador {
        id: pux
        distancia: Math.min(win.alturaVisivel, Screen.height * 0.45)
        onProgressoChanged: if (emMovimento) deslizeToque.y = -(win.alturaVisivel + 8) * (1 - progresso)
        onChegou: (aberto) => { if (aberto) { deslizeToque.y = 0; win.podeFechar = true } else win.esconder() }
    }

    // ---- peças ---------------------------------------------------------------------------------
    component Cartao: Item {
        default property alias conteudo: dentro.data
        property real raio: 22
        AreaDeVidro { anchors.fill: parent; raio: parent.raio; contraste: true }
        Squircle { anchors.fill: parent; radius: parent.raio; color: win.cartao; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09) }
        Item { id: dentro; anchors.fill: parent }
    }
    component Texto: Text { font.family: Tema.fonte; font.pixelSize: Tema.corpo; color: win.texto }

    // fora dos cartões: fecha
    MouseArea { anchors.fill: parent; onClicked: win.sair() }

    Flickable {
        id: rolar
        // 10 a mais em cada lado: o recorte da lista não corta o × que passa da borda do cartão
        x: win.folga + deslize - 10; y: 4
        width: win.largura + 20; height: parent.height - 8
        contentHeight: coluna.height + 20
        clip: true
        boundsBehavior: Flickable.DragAndOvershootBounds
        property real deslize: 40
        opacity: 0
        transform: Translate { id: deslizeToque }

        Column {
            id: coluna
            x: 10
            width: win.largura
            spacing: 10

            // cabeçalho das notificações
            Item {
                width: parent.width; height: 26
                visible: win.grupos.length > 0
                Texto { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "Notificações"; font.pixelSize: Tema.titulo3; font.weight: Font.Bold }
                Rectangle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: tl.implicitWidth + 20; height: 24; radius: 12
                    color: Qt.rgba(0.11, 0.11, 0.13, hlim.hovered ? 0.9 : 0.7)
                    Texto { id: tl; anchors.centerIn: parent; text: win.expandido ? "Mostrar Menos" : "Limpar Tudo"; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
                    HoverHandler { id: hlim }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.expandido ? (win.expandido = "") : win.limpar("") }
                }
            }

            // grupos
            Repeater {
                model: win.grupos
                Item {
                    id: grupo
                    required property var modelData
                    readonly property bool aberto: win.expandido === modelData.app
                    readonly property int extras: Math.min(2, modelData.itens.length - 1)
                    width: coluna.width
                    height: aberto ? colItens.height : 76 + extras * 8
                    Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    // recorta só enquanto abre ou fecha: parado, o × passa da borda do cartão
                    clip: height < colItens.height - 1

                    // pilha (fechado): cartões finos atrás, como as notificações empilhadas do Mac
                    Repeater {
                        model: grupo.aberto ? 0 : grupo.extras
                        Cartao {
                            required property int index
                            // só a ponta aparece embaixo: atrás do texto o cartão da frente, translúcido, a mostraria
                            raio: 14
                            x: 10 * (index + 1); width: grupo.width - 20 * (index + 1)
                            y: 76 - 20; height: 20 + 8 * (index + 1)
                            opacity: 0.75 - 0.2 * index
                            z: -1 - index
                        }
                    }
                    Column {
                        id: colItens
                        width: parent.width; spacing: 8
                        Repeater {
                            model: grupo.aberto ? grupo.modelData.itens : grupo.modelData.itens.slice(0, 1)
                            Cartao {
                                id: not
                                required property var modelData
                                width: colItens.width; height: 76
                                Kirigami.Icon {
                                    x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34
                                    source: not.modelData.desktop || not.modelData.icone || not.modelData.app.toLowerCase()
                                    fallback: "preferences-desktop-notification"
                                }
                                Column {
                                    x: 60; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60 - 14
                                    spacing: 1
                                    Item {
                                        width: parent.width; height: 18
                                        Texto { width: parent.width - 60; elide: Text.ElideRight; text: not.modelData.titulo || not.modelData.app; font.weight: Font.DemiBold }
                                        Texto { anchors.right: parent.right; text: win.quando(not.modelData.hora); color: win.texto2; font.pixelSize: Tema.subtitulo }
                                    }
                                    Texto { width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; text: not.modelData.corpo; color: Qt.rgba(1, 1, 1, 0.78) }
                                }
                                // × aparece no hover (como no Mac)
                                Rectangle {
                                    visible: hnot.hovered
                                    x: -6; y: -6; width: 22; height: 22; radius: 11
                                    color: Qt.rgba(0.2, 0.2, 0.23, 1); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                                    Icone { anchors.centerIn: parent; width: 10; height: 10; nome: "x"; peso: "bold"; cor: win.texto }
                                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.limpar(grupo.modelData.app) }
                                }
                                HoverHandler { id: hnot }
                                TapHandler {
                                    onTapped: {
                                        // pilha fechada: abre o grupo; aberto (ou sozinha): abre o app
                                        if (!grupo.aberto && grupo.modelData.itens.length > 1) { win.expandido = grupo.modelData.app; return }
                                        if (not.modelData.desktop) { win.rodar("gtk-launch " + win.citar(not.modelData.desktop)); win.sair() }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Texto {
                visible: win.grupos.length === 0
                width: parent.width; height: 40; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: "Nenhuma notificação"; color: win.texto2
            }

            // ---------------- widgets ----------------
            Row {
                spacing: 12
                // Calendário (pequeno): dia da semana em vermelho, número grande
                Cartao {
                    id: diaW
                    width: (coluna.width - 12) / 2; height: width
                    readonly property date hoje: new Date(win.agora)
                    Column {
                        x: 16; y: 14; spacing: 0
                        Texto { text: Qt.locale().toString(diaW.hoje, "dddd").toUpperCase(); color: win.vermelho; font.pixelSize: Tema.chamada; font.weight: Font.Bold }
                        Texto { text: diaW.hoje.getDate(); font.pixelSize: 44; font.weight: Font.Light }
                    }
                    Texto { x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; text: "Nenhum evento hoje"; color: win.texto2; font.pixelSize: Tema.chamada }
                    TapHandler { onTapped: { win.rodar("kalendar || merkuro-calendar || korganizer"); win.sair() } }
                }
                // Bateria: anel com a porcentagem
                Cartao {
                    width: (coluna.width - 12) / 2; height: width
                    Item {
                        id: anel
                        anchors.horizontalCenter: parent.horizontalCenter; y: 20
                        width: 84; height: 84
                        Canvas {
                            anchors.fill: parent
                            property real p: (win.bat.tem === false ? win.bat.disco : win.bat.pct) / 100
                            onPChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d"); c.reset(); c.lineWidth = 8; c.lineCap = "round"
                                c.strokeStyle = Qt.rgba(1, 1, 1, 0.14); c.beginPath(); c.arc(42, 42, 36, 0, 2 * Math.PI); c.stroke()
                                c.strokeStyle = win.bat.tem === false ? (win.bat.disco >= 90 ? Tema.vermelho : Tema.verde) : win.bat.pct <= 20 && !win.bat.tomada ? Tema.vermelho : Tema.verde
                                c.beginPath(); c.arc(42, 42, 36, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * p); c.stroke()
                            }
                        }
                        Icone { anchors.centerIn: parent; width: 26; height: 26; nome: win.bat.tem === false ? "hard-drive" : win.bat.tomada ? "lightning" : "laptop"; cor: win.texto }
                    }
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; text: (win.bat.tem === false ? win.bat.disco : win.bat.pct) + "%"; font.pixelSize: Tema.titulo2; font.weight: Font.DemiBold }
                }
            }
            // Calendário do mês (médio)
            Cartao {
                id: mes
                // altura das semanas do mês: a mesma folga (16) em cima, nos lados e embaixo
                width: coluna.width; height: gradeMes.y + gradeMes.implicitHeight + 12
                readonly property date hoje: new Date(win.agora)
                readonly property int primeiro: new Date(hoje.getFullYear(), hoje.getMonth(), 1).getDay()
                readonly property int dias: new Date(hoje.getFullYear(), hoje.getMonth() + 1, 0).getDate()
                Texto { x: 16; y: 13; text: Qt.locale().toString(mes.hoje, "MMMM").toUpperCase(); color: win.vermelho; font.pixelSize: Tema.chamada; font.weight: Font.Bold }
                Grid {
                    id: gradeMes
                    x: 12; y: 35; columns: 7; columnSpacing: 0; rowSpacing: 0
                    Repeater {
                        model: ["D", "S", "T", "Q", "Q", "S", "S"]
                        Texto { required property string modelData; width: (coluna.width - 24) / 7; height: 18; horizontalAlignment: Text.AlignHCenter; text: modelData; color: win.texto2; font.pixelSize: Tema.nota; font.weight: Font.DemiBold }
                    }
                    Repeater {
                        model: 42
                        Item {
                            required property int index
                            readonly property int dia: index - mes.primeiro + 1
                            readonly property bool eHoje: dia === mes.hoje.getDate()
                            width: (coluna.width - 24) / 7; height: 20
                            visible: index < Math.ceil((mes.primeiro + mes.dias) / 7) * 7
                            Rectangle { anchors.centerIn: parent; width: 20; height: 20; radius: 10; color: win.vermelho; visible: parent.eHoje }
                            Texto {
                                anchors.centerIn: parent; font.pixelSize: Tema.subtitulo
                                text: parent.dia >= 1 && parent.dia <= mes.dias ? parent.dia : ""
                                font.weight: parent.eHoje ? Font.Bold : Font.Normal
                            }
                        }
                    }
                }
            }
            Rectangle {   // "Editar Widgets" como o do Mac (abre os widgets do Plasma)
                anchors.horizontalCenter: parent.horizontalCenter
                width: te.implicitWidth + 28; height: 28; radius: 14
                color: Qt.rgba(0.11, 0.11, 0.13, hed.hovered ? 0.9 : 0.7)
                Texto { id: te; anchors.centerIn: parent; text: "Editar Widgets"; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
                HoverHandler { id: hed }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { win.rodar("qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.toggleWidgetExplorer"); win.sair() } }
            }
        }
    }

    // entra deslizando da direita (Mac), sai mais rápido
    ParallelAnimation {
        id: entra
        running: !win.residente
        NumberAnimation { target: rolar; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
        NumberAnimation { target: rolar; property: "deslize"; to: 0; duration: 280; easing.type: Easing.OutQuint }
    }
    SequentialAnimation {
        id: fecha
        ParallelAnimation {
            NumberAnimation { target: rolar; property: "opacity"; to: 0; duration: 140; easing.type: Easing.InQuad }
            NumberAnimation { target: rolar; property: "deslize"; to: 30; duration: 140; easing.type: Easing.InQuad }
        }
        ScriptAction { script: win.residente ? win.esconder() : Qt.quit() }
    }
}
