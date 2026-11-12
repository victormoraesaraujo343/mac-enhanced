// Central de Controle do macOS 27, recriada para o KDE.
// Medidas tiradas do print do macOS 27.2 (referencia-mac/30-central-controle.png, Retina 2x):
//   unidade 64 pt, espaço 12 pt, largura 292 pt (4 colunas); pílula 140×64 com círculo de 36
//   a 14 da borda (concêntrico); sliders 292×64; "Tocando agora" 140×140.
// Regras das HIG: texto 13 pt (títulos semibold, subtítulo em rótulo secundário), cor só no
// estado ligado (símbolo azul do sistema em círculo branco), formas concêntricas.
// Superfície: vidro ESCURO (preferência do Victor), desfoque do KWin na forma exata do painel.
// Rodar: central-controle (abre; se já estiver aberta, fecha). Residente (--residente, dentro do
// redrix-sessao): fica carregada e só mostra/esconde, para poder seguir o dedo que desce do canto de
// cima à direita (#38); os menus da barra (--menu=) continuam abrindo à parte.
import QtQuick
import QtQuick.Window
import QtCore
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5S
import org.kde.plasma.private.volume as Vol
import org.redrix.vidro
import "../11-ilha/apps/som/aparelhos.js" as Aparelhos
import "../11-ilha/apps/comum"

Window {
    id: win
    readonly property bool residente: Qt.application.arguments.indexOf("--residente") >= 0
    visible: !residente
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Central de Controle"

    // ---- medidas (pt = px lógico do Plasma) ---------------------------------------------------
    readonly property real u: 64            // unidade
    readonly property real g: 12            // espaço entre blocos
    readonly property real margem: 12       // borda do painel até os blocos
    readonly property real largura: 4 * u + 3 * g           // 292
    // blocos em squircle de 28 (o contorno do Mac 27 equivale a um canto circular de ~22,5 pt, com
    // trecho reto na lateral); botões avulsos de 64 continuam círculos
    readonly property real raioBloco: 28
    readonly property real raioPainel: raioBloco + margem    // 40: concêntrico com os blocos
    readonly property real circ: 36                          // círculo dentro da pílula
    readonly property real recuo: (u - circ) / 2             // 14

    readonly property real alturaGrade: 7 * u + 6 * g + 2 * margem
    width: largura + 2 * margem
    height: alturaGrade + 46          // + botão "Editar Controles" embaixo do painel, como no Mac

    // Modo menu da barra (--menu=wifi|bateria --x=ESQ --xd=DIR): só o cartão daquele item, embaixo
    // dele, como os menus da barra do Mac: alinha pela esquerda do item; se não couber, pela direita.
    readonly property string modoMenu: arg("--menu=")
    function arg(p) { for (const a of Qt.application.arguments) if (a.startsWith(p)) return a.slice(p.length); return "" }
    readonly property real menuEsq: {
        const x = parseFloat(arg("--x=") || "0"), xd = parseFloat(arg("--xd=") || "0")
        // a janela tem "margem" de folga em volta do cartão
        const cartao = width - 2 * margem
        return Math.max(4, x + cartao <= Screen.width - 4 ? x : xd - cartao) - margem
    }

    LayerShell.Window.scope: "central-controle"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: modoMenu ? (LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft)
                                        : (LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight)
    // o compositor já posiciona abaixo da área reservada pela barra: só o espaço dos outros popups
    LayerShell.Window.margins.top: 4
    LayerShell.Window.margins.right: 6
    LayerShell.Window.margins.left: modoMenu ? menuEsq : 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand

    // ---- cores (HIG: rótulos e cores do sistema, modo escuro) -------------------------------------
    readonly property color rotulo: Tema.texto
    readonly property color rotulo2: Tema.textoSecundario      // secondaryLabel
    readonly property color azul: Qt.rgba(0 / 255, 145 / 255, 255 / 255, 1)    // systemBlue (escuro)
    readonly property color indigo: Qt.rgba(109 / 255, 124 / 255, 255 / 255, 1) // Foco
    readonly property color painel: Qt.rgba(0.08, 0.08, 0.10, 0.80)
    readonly property color bloco: Qt.rgba(1, 1, 1, 0.07)
    readonly property color blocoBorda: Qt.rgba(1, 1, 1, 0.07)
    readonly property color circDesl: Qt.rgba(1, 1, 1, 0.13)
    readonly property string fonte: "Inter"

    // ---- estado ----------------------------------------------------------------------------------
    property var e: ({ luzTeclado: true, temWifi: true, cabo: false, wifi: true, rede: "", bluetooth: true, btDispositivo: "", volume: 50, mudo: false, brilho: 50, escuro: true, foco: false, micMudo: false, energia: false })
    readonly property string script: Qt.resolvedUrl("estado.sh").toString().replace("file://", "")
    P5S.DataSource {
        id: exec
        engine: "executable"
        interval: 2000
        // residente escondida não fica lendo o estado (ao mostrar, lê na hora)
        connectedSources: win.visible ? ["bash '" + win.script + "'"] : []
        onNewData: (fonte, dados) => {
            if (fonte === "bash '" + win.script + "'") { try { win.e = JSON.parse(dados["stdout"]) } catch (err) {} return }
            const m = fonte.match(/cc\.py' (\w+)/)
            if (m) {
                try {
                    const d = JSON.parse(dados["stdout"])
                    if (m[1] === "redes") win.redes = d
                    else if (m[1] === "bt") win.aparelhos = d
                    else if (m[1] === "luz") win.luzNoturna = d.luz
                    else if (m[1] === "teclado") win.brilhoTeclado = d.teclado
                    else if (m[1] === "telas") win.telas = d
                    else if (m[1] === "bateria") win.bat = d
                } catch (err) {}
            }
            disconnectSource(fonte)
        }
    }
    function acao(nome, valor) {
        exec.connectSource("bash '" + script + "' " + nome + (valor !== undefined ? " " + valor : "") + " #" + Date.now())
    }
    readonly property string ccpy: Qt.resolvedUrl("cc.py").toString().replace("file://", "")
    property var redes: []
    property var aparelhos: []
    property bool luzNoturna: false
    property int brilhoTeclado: 0
    property var telas: []
    property var bat: ({ pct: 0, estado: "", tempo: "", tomada: false, pouca: false })
    function cc(args) { exec.connectSource("python3 '" + ccpy + "' " + args + " #" + Date.now()) }
    function citar(t) { return "'" + String(t).replace(/'/g, "'\\''") + "'" }
    // abre um programa e fecha a Central. setsid -f: o programa fica numa sessão própria e não
    // morre junto quando a Central sai (antes, Calculadora/Captura/Ajustes morriam no Qt.quit).
    function rodar(cmd) { exec.connectSource("setsid -f sh -c " + citar(cmd) + " >/dev/null 2>&1 #" + Date.now()); sair() }

    // ---- controles da fileira de baixo (editáveis, como "Editar Controles" do Mac) ------------------
    Settings {
        id: ajustes
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/redrix-central.conf"
        category: "Controles"
        property var atalhos: ["gravar", "calculadora", "captura"]
    }
    readonly property int maxAtalhos: 4
    readonly property var ordemCatalogo: ["gravar", "calculadora", "captura", "microfone", "energia", "luz", "bloquear", "monitor", "terminal", "emoji"]
    // cmd = abre um programa; estado/acao = liga e desliga (círculo branco quando ligado)
    readonly property var catalogo: ({
        gravar:      { nome: "Gravação de Tela", icone: "record", cmd: "spectacle --record r" },
        calculadora: { nome: "Calculadora", icone: "calculator", cmd: "kcalc" },
        captura:     { nome: "Captura de Tela", icone: "selection-all", cmd: "spectacle -r" },
        microfone:   { nome: "Silenciar Microfone", icone: "microphone-slash", estado: () => win.e.micMudo, acao: () => { win.acao("microfone"); win.e = Object.assign({}, win.e, { micMudo: !win.e.micMudo }) } },
        energia:     { nome: "Pouca Energia", icone: "battery-low", corLigado: "#ffcc00", estado: () => win.e.energia, acao: () => { win.acao("energia"); win.e = Object.assign({}, win.e, { energia: !win.e.energia }) } },
        luz:         { nome: "Luz Noturna", icone: "sun-horizon", corLigado: "#ff9500", estado: () => win.luzNoturna, acao: () => { win.cc("luzalternar"); win.luzNoturna = !win.luzNoturna } },
        bloquear:    { nome: "Bloquear Tela", icone: "lock", cmd: "loginctl lock-session" },
        monitor:     { nome: "Monitor de Atividade", icone: "chart-line", cmd: "plasma-systemmonitor" },
        terminal:    { nome: "Terminal", icone: "terminal-window", cmd: "konsole" },
        emoji:       { nome: "Emoji e Símbolos", icone: "smiley", cmd: "plasma-emojier" }
    })
    function alternarAtalho(k) {
        const l = ajustes.atalhos.slice(), i = l.indexOf(k)
        if (i >= 0) l.splice(i, 1)
        else if (l.length < maxAtalhos) l.push(k)
        ajustes.atalhos = l
    }
    property bool editando: false

    Mpris.Mpris2Model { id: mpris }
    readonly property var player: mpris.currentPlayer
    readonly property bool tocando: player !== null && player.playbackStatus === Mpris.PlaybackStatus.Playing

    // ---- abrir / fechar --------------------------------------------------------------------------
    property bool podeFechar: false
    Timer { id: liberarFechar; interval: 400; running: !win.residente; onTriggered: win.podeFechar = true }
    onActiveChanged: if (!active && podeFechar && !pux.emMovimento) sair()
    Shortcut { sequence: "Escape"; onActivated: win.modoMenu ? win.sair() : painelDetalhe.aberto ? painelDetalhe.fechar() : win.editando ? (win.editando = false) : win.sair() }
    Component.onCompleted: {
        if (residente) return
        requestActivate(); entrada.start(); cc("luz")
        if (modoMenu) painelDetalhe.abrir(modoMenu, null)
        for (const a of Qt.application.arguments) if (a.startsWith("--detalhe=")) { testeDetalhe.tipo = a.slice(10); testeDetalhe.start() }
    }
    Timer {   // teste: --detalhe=wifi|bt|localsend|foco|tela|som|teclado|telas
        id: testeDetalhe
        property string tipo
        interval: 900
        onTriggered: {
            win.podeFechar = false
            const alvo = ({ wifi: pilWifi, bt: pilBt, localsend: pilLs, foco: foco, tela: regTela, som: regSom, teclado: teclado, telas: espelhar, editar: fileira })[tipo]
            painelDetalhe.abrir(tipo, alvo)
        }
    }
    function sair() { if (!saida.running && visible) saida.start() }
    // residente: tudo como na primeira abertura (sem detalhe, sem edição, blocos fora do lugar)
    function preparar() {
        saida.stop(); entrada.stop(); pux.zerar(); deslizeToque.y = 0
        painelDetalhe.fechar(); editando = false
        grade.entrou = 0; grade.deslize = -56; raiz.opacity = 0
        podeFechar = false; liberarFechar.restart()
        visible = true
    }
    function mostrar() { preparar(); requestActivate(); entrada.start(); cc("luz") }
    function esconder() { visible = false; pux.zerar(); deslizeToque.y = 0; fechouEm = Date.now(); releaseResources() }
    // clicar no ícone da barra com a Central aberta: o clique fora já a fecha (perde o foco) antes de o
    // pedido chegar; fechando ou recém-fechada, o pedido não a reabre
    property real fechouEm: 0
    function alternar() {
        if (pux.emMovimento) return
        if (visible) { if (!saida.running) sair() }
        else if (Date.now() - fechouEm > 400) mostrar()
    }
    ServicoDBus {
        nome: win.residente && !win.modoMenu ? "org.redrix.Central" : ""
        estado: win.visible ? (pux.emMovimento ? "puxando" : "aberta") : "fechada"
        onChamada: (tipo, valor, texto) => {
            if (tipo === "alternar") win.alternar()
            else if (tipo === "fechar") win.sair()
            else if (tipo === "puxar") win.puxar(valor)
            else if (tipo === "puxarFim") { if (pux.puxando) pux.soltar(valor / 10000 * Screen.height) }
        }
    }
    // ---- deslizar do canto de cima à direita (#38) ---------------------------------------------------
    // O 24-gestos/gestos.py avisa o dedo descendo da barra, à direita ("puxar": quanto desceu, em décimos
    // de milésimo da altura da tela). O painel sai de baixo da barra acompanhando o dedo; soltando com
    // embalo ou passando da metade, abre; senão volta para dentro da barra.
    function puxar(valor) {
        if (!pux.puxando) {
            if (visible && !pux.emMovimento) return              // já aberta
            preparar()
            grade.entrou = 1; grade.deslize = 0; raiz.opacity = 1
            deslizeToque.y = -raiz.height
            requestActivate()
        }
        pux.puxar(valor / 10000 * Screen.height)
    }
    Puxador {
        id: pux
        distancia: win.alturaGrade * 0.8
        onProgressoChanged: if (emMovimento) deslizeToque.y = -(win.alturaGrade + 8) * (1 - progresso)
        onChegou: (aberto) => { if (aberto) { deslizeToque.y = 0; win.podeFechar = true } else win.esconder() }
    }

    // --perf: registra o intervalo entre quadros (ms) para medir a fluidez das animações
    readonly property bool perf: Qt.application.arguments.indexOf("--perf") >= 0
    property real ultimoQuadro: 0
    onFrameSwapped: if (perf) { const t = Date.now(); if (ultimoQuadro) console.warn("quadro", (t - ultimoQuadro).toFixed(1)); ultimoQuadro = t }

    // ---- componentes -----------------------------------------------------------------------------
    component Texto: Text {
        font.family: win.fonte; font.pixelSize: Tema.corpo; color: win.rotulo
    }
    component Bloco: Squircle {
        radius: win.raioBloco
        color: win.bloco
        border.width: 1; border.color: win.blocoBorda
    }
    // símbolo do tema (monocromático, recolorido)
    // símbolos: pack Phosphor (peso fill, o mais próximo do SF Symbols)
    // o Wi-Fi no peso fill vira uma cunha cheia; em bold fica com os arcos, como o SF Symbol
    component Simbolo: Icone { cor: win.rotulo; peso: nome.startsWith("wifi") ? "bold" : "fill" }
    // botão redondo de 64 (ação)
    component Redondo: Bloco {
        id: rd
        property string icone
        signal clicado()
        width: win.u; height: win.u; radius: width / 2
        scale: trd.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Simbolo { anchors.centerIn: parent; width: 26; height: 26; nome: rd.icone }
        TapHandler { id: trd; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: rd.clicado() }
    }
    // círculo de estado dentro de pílula (36) ou sozinho (64): ligado = branco com símbolo colorido
    component Circulo: Rectangle {
        id: ci
        property string icone
        property bool ligado
        property color corLigado: win.azul
        property real lado: win.circ
        signal clicado()
        signal segurado()
        width: lado; height: lado; radius: lado / 2
        color: ligado ? "white" : win.circDesl
        Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
        scale: tci.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Simbolo {
            anchors.centerIn: parent; width: ci.lado > 40 ? 26 : 20; height: width
            nome: ci.icone; cor: ci.ligado ? ci.corLigado : win.rotulo
            Behavior on cor { ColorAnimation { duration: 200 } }
        }
        // exclusivo: tocar no círculo liga/desliga sem abrir também o detalhe da pílula
        // segurar abre o detalhe do bloco (Mac/iPad: toque longo num controle expande o módulo)
        TapHandler { id: tci; gesturePolicy: TapHandler.ReleaseWithinBounds; longPressThreshold: 0.5; onTapped: ci.clicado(); onLongPressed: ci.segurado() }
    }
    // pílula 140×64: círculo concêntrico + título e valor
    component Pilula: Bloco {
        id: pl
        property string icone
        property bool ligado
        property color corLigado: win.azul
        property string titulo
        property string valor
        signal clicado()
        signal detalhe()
        width: 2 * win.u + win.g; height: win.u
        // o bloco todo abre o detalhe; o círculo (por cima) liga e desliga
        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: pl.detalhe() }
        Squircle { anchors.fill: parent; radius: parent.radius; color: Qt.rgba(1, 1, 1, hpl.hovered ? 0.04 : 0); HoverHandler { id: hpl } }
        Circulo {
            x: win.recuo; anchors.verticalCenter: parent.verticalCenter
            icone: pl.icone; ligado: pl.ligado; corLigado: pl.corLigado
            onClicado: pl.clicado()
            onSegurado: pl.detalhe()
        }
        Column {
            x: win.recuo + win.circ + 10; width: pl.width - x - 10
            anchors.verticalCenter: parent.verticalCenter
            Texto { width: parent.width; elide: Text.ElideRight; text: pl.titulo; font.weight: Font.DemiBold }
            Texto { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: pl.valor; color: win.rotulo2 }
        }
    }
    // slider 292×64: título em cima, ícones nas pontas, trilho fino
    component Regulador: Bloco {
        id: rg
        property string titulo
        property int valor
        property string iconeMenor
        property string iconeMaior
        property bool comExtra: false
        signal mudou(int v)
        signal detalhe()
        width: win.largura; height: win.u
        Item { visible: rg.titulo !== ""; x: 0; y: 0; width: parent.width; height: 30; TapHandler { onTapped: rg.detalhe() } }
        Texto { x: 16; y: 10; text: rg.titulo; font.weight: Font.DemiBold }
        // sem título (dentro dos submenus) o slider fica centrado na altura
        // medidas do Mac 27: título a 16; trilho centrado a 42 do topo; trilho começa logo depois do ícone
        readonly property real ySlider: rg.titulo === "" ? (rg.height - 18) / 2 : 33
        Simbolo { id: s1; x: 16; y: rg.ySlider; width: 18; height: 18; nome: rg.iconeMenor }
        Simbolo { id: s2; anchors.right: parent.right; anchors.rightMargin: rg.comExtra ? 48 : 16; y: rg.ySlider; width: 18; height: 18; nome: rg.iconeMaior }
        Item {
            id: trilho
            anchors { left: s1.right; right: s2.left; leftMargin: 4; rightMargin: 6; verticalCenter: s1.verticalCenter }
            height: 20
            property real local: rg.valor / 100
            readonly property bool mexendo: arr.active || tq.pressed
            readonly property real p: mexendo ? local : rg.valor / 100
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Tema.realceForte }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter; height: 4; radius: 2; color: win.rotulo
                width: Math.max(4, parent.width * parent.p)
            }
            function em(x) { local = Math.max(0, Math.min(1, x / width)); rg.mudou(Math.round(local * 100)) }
            DragHandler { id: arr; target: null; yAxis.enabled: false; onCentroidChanged: if (active) trilho.em(centroid.position.x) }
            TapHandler { id: tq; onTapped: (ev) => trilho.em(ev.position.x) }
        }
    }

    // ---- painel ----------------------------------------------------------------------------------
    Item {
        id: raiz
        anchors.fill: parent
        opacity: 0
        transform: Translate { id: deslizeToque }

        // superfície escura com desfoque do KWin exatamente nesta forma. Com um bloco aberto, o
        // painel encolhe até o tamanho do cartão (no Mac o módulo aberto vira o painel inteiro).
        Item {
            id: fundo
            width: parent.width
            height: win.alturaGrade + (painelDetalhe.destH + 2 * win.margem - win.alturaGrade) * painelDetalhe.progresso
            // menus da barra têm cantos menores (Mac: ~14 pt), a Central é concêntrica com os blocos
            readonly property real raio: win.modoMenu ? 14 : win.raioPainel
            AreaDeVidro { anchors.fill: parent; raio: fundo.raio; contraste: true }
            Squircle {
                anchors.fill: parent; radius: fundo.raio; color: win.painel
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
            }
        }

        Item {
            id: grade
            property real deslize: -56
            property real entrou: 0          // animado na entrada/saída
            opacity: entrou * (1 - painelDetalhe.progresso)
            // com um bloco aberto a grade some e não recebe toque (antes dava para clicar nela por trás)
            visible: painelDetalhe.progresso < 0.999 && !win.modoMenu
            enabled: !painelDetalhe.aberto
            x: win.margem + deslize; y: win.margem; width: win.largura; height: win.alturaGrade - 2 * win.margem
            readonly property real l1: 0
            readonly property real l2: win.u + win.g
            readonly property real l3: 2 * (win.u + win.g)
            readonly property real l4: 3 * (win.u + win.g)
            readonly property real l5: 4 * (win.u + win.g)
            readonly property real l6: 5 * (win.u + win.g)
            readonly property real l7: 6 * (win.u + win.g)
            readonly property real c2: win.u + win.g
            readonly property real c3: 2 * (win.u + win.g)
            readonly property real c4: 3 * (win.u + win.g)

            Pilula {
                id: pilWifi
                // PC sem Wi-Fi: a pílula mostra a rede por cabo e abre os Ajustes de Rede
                y: grade.l1; icone: win.e.temWifi ? "wifi-high" : "plugs-connected"; titulo: win.e.temWifi ? "Wi-Fi" : "Rede"
                ligado: win.e.temWifi ? win.e.wifi : win.e.cabo
                valor: win.e.temWifi ? (win.e.wifi ? (win.e.rede || "Ativado") : "Desativado") : (win.e.cabo ? "Cabo" : "Sem rede")
                onClicado: win.e.temWifi ? win.acao("wifi") : win.rodar("systemsettings kcm_networkmanagement")
                onDetalhe: win.e.temWifi ? painelDetalhe.abrir("wifi", pilWifi) : win.rodar("systemsettings kcm_networkmanagement")
            }
            Pilula {
                id: pilBt
                y: grade.l2; icone: "bluetooth"; titulo: "Bluetooth"
                ligado: win.e.bluetooth; valor: win.e.bluetooth ? (win.e.btDispositivo || "Ativado") : "Desativado"
                onClicado: win.acao("bluetooth")
                onDetalhe: painelDetalhe.abrir("bt", pilBt)
            }
            Pilula {
                id: pilLs
                y: grade.l3; icone: "paper-plane-tilt"; titulo: "LocalSend"; valor: "Compartilhar"
                ligado: true
                onClicado: win.rodar("flatpak run org.localsend.localsend_app")
                onDetalhe: painelDetalhe.abrir("localsend", pilLs)
            }

            // Tocando agora (2×2)
            Bloco {
                x: grade.c3; y: grade.l1; width: 2 * win.u + win.g; height: 2 * win.u + win.g
                radius: 28
                TapHandler { onTapped: { if (win.player && win.player.canRaise) { win.player.Raise(); win.sair() } } }
                // capa concêntrica com o bloco: 28 − 14 de folga
                Capa { x: 14; y: 14; width: 40; height: 40; raio: 14; url: win.player?.artUrl ?? ""; fundo: Tema.realce }
                Texto {
                    x: 12; y: 70; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: win.player?.track || "Não Reproduzindo"; font.weight: Font.DemiBold
                    color: win.player ? win.rotulo : win.rotulo2
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 96; spacing: 22
                    Repeater {
                        model: ["rewind", win.tocando ? "pause" : "play", "fast-forward"]
                        Simbolo {
                            required property string modelData
                            required property int index
                            width: index === 1 ? 26 : 22; height: width; anchors.verticalCenter: parent.verticalCenter
                            nome: modelData; cor: win.player ? win.rotulo : win.rotulo2
                            opacity: tm.pressed ? 0.5 : 1
                            TapHandler { id: tm; onTapped: { if (!win.player) return; index === 0 ? win.player.Previous() : index === 1 ? win.player.PlayPause() : win.player.Next() } }
                        }
                    }
                }
            }
            Redondo { id: espelhar; x: grade.c3; y: grade.l3; icone: "screencast"; onClicado: painelDetalhe.abrir("telas", espelhar) }
            Redondo { x: grade.c4; y: grade.l3; icone: "squares-four"; onClicado: win.rodar("qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut Overview") }

            // modo escuro (64, estado), Tela (ação) e Foco (pílula)
            Circulo {
                y: grade.l4; lado: win.u; icone: "circle-half"; ligado: win.e.escuro; corLigado: "black"
                onClicado: win.acao("escuro")
            }
            Redondo { id: teclado; x: grade.c2; y: grade.l4; icone: "keyboard"; onClicado: win.e.luzTeclado ? painelDetalhe.abrir("teclado", teclado) : win.rodar("systemsettings kcm_keyboard") }
            Pilula {
                id: foco
                x: grade.c3; y: grade.l4; icone: "moon"; titulo: "Foco"
                valor: win.e.foco ? "Não Perturbe" : ""; ligado: win.e.foco; corLigado: win.indigo
                onClicado: win.acao("foco")
                onDetalhe: painelDetalhe.abrir("foco", foco)
            }

            Regulador {
                id: regTela
                y: grade.l5; titulo: "Tela"; valor: win.e.brilho
                iconeMenor: "sun-dim"; iconeMaior: "sun"
                onMudou: (v) => win.acao("brilho", v)
                onDetalhe: painelDetalhe.abrir("tela", regTela)
            }
            Regulador {
                id: regSom
                y: grade.l6; titulo: "Som"; valor: win.e.volume; comExtra: true
                iconeMenor: win.e.mudo ? "speaker-x" : "speaker-low"; iconeMaior: "speaker-high"
                onMudou: (v) => win.acao("volume", v)
                onDetalhe: painelDetalhe.abrir("som", regSom)
                // saída de áudio (no lugar do AirPlay): círculo de 26 como o do Mac, centrado na linha
                // do trilho (42), a 14 da direita e 9 do fundo
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 14; y: 29
                    width: 26; height: 26; radius: 13; color: win.circDesl
                    Simbolo { anchors.centerIn: parent; width: 14; height: 14; nome: "airplay" }
                    TapHandler { onTapped: painelDetalhe.abrir("som", regSom) }
                }
            }

            // editando: o resto da grade fica apagado e não responde
            MouseArea { visible: win.editando; width: grade.width; height: grade.l7 - win.g / 2 }
            Squircle {
                visible: opacity > 0; opacity: win.editando ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                width: grade.width; height: grade.l7 - win.g / 2; radius: win.raioBloco
                color: Qt.rgba(0.06, 0.06, 0.08, 0.55)
            }
            // fileira de baixo: controles escolhidos em "Editar Controles" (até 4)
            Row {
                id: fileira
                y: grade.l7; spacing: win.g
                Repeater {
                    model: ajustes.atalhos.filter(k => win.catalogo[k])
                    Item {
                        id: vaga
                        required property string modelData
                        readonly property var c: win.catalogo[modelData]
                        width: win.u; height: win.u
                        Redondo {
                            visible: !vaga.c.estado
                            icone: vaga.c.icone
                            // sem enabled:false (apagaria o símbolo): na edição o toque só não faz nada
                            onClicado: if (!win.editando) win.rodar(vaga.c.cmd)
                        }
                        Circulo {
                            visible: !!vaga.c.estado
                            lado: win.u; icone: vaga.c.icone
                            ligado: vaga.c.estado ? vaga.c.estado() : false
                            corLigado: vaga.c.corLigado ?? win.azul
                            onClicado: if (!win.editando) vaga.c.acao()
                        }
                        // modo de edição: selo "−" para tirar, como no Mac
                        Rectangle {
                            visible: win.editando
                            x: -4; y: -4; width: 22; height: 22; radius: 11
                            color: Qt.rgba(0.30, 0.30, 0.33, 1); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
                            Simbolo { anchors.centerIn: parent; width: 12; height: 12; nome: "minus"; peso: "bold" }
                            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.alternarAtalho(vaga.modelData) }
                        }
                    }
                }
                // vagas livres no modo de edição: "+" abre a lista de controles
                Repeater {
                    model: win.editando ? Math.max(0, win.maxAtalhos - ajustes.atalhos.length) : 0
                    Rectangle {
                        width: win.u; height: win.u; radius: win.u / 2
                        color: Qt.rgba(1, 1, 1, hmais.hovered ? 0.10 : 0.04)
                        border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.28)
                        Simbolo { anchors.centerIn: parent; width: 22; height: 22; nome: "plus"; peso: "bold"; cor: win.rotulo2 }
                        HoverHandler { id: hmais }
                        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: painelDetalhe.abrir("editar", fileira) }
                    }
                }
            }
        }

        // "Editar Controles" (vira "Concluído" no modo de edição), flutuando embaixo do painel
        Item {
            id: botaoEditar
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.alturaGrade + 10
            width: tEditar.implicitWidth + 28; height: 30
            opacity: grade.entrou * (1 - painelDetalhe.progresso)
            visible: opacity > 0.01 && !win.modoMenu
            AreaDeVidro { anchors.fill: parent; raio: 15; contraste: true }
            Squircle {
                anchors.fill: parent; radius: 15
                color: win.editando ? win.azul : Qt.rgba(0.10, 0.10, 0.12, hEditar.hovered ? 0.90 : 0.80)
                border.width: 1; border.color: Tema.contorno
                Behavior on color { ColorAnimation { duration: 160 } }
            }
            Texto { id: tEditar; anchors.centerIn: parent; text: win.editando ? "Concluído" : "Editar Controles" }
            scale: tqEditar.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            HoverHandler { id: hEditar }
            TapHandler { id: tqEditar; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: win.editando = !win.editando }
        }

        // ---- submenu (detalhe): o bloco tocado cresce até virar o cartão, como no Mac (~220 ms) ----
        Item {
            id: painelDetalhe
            property bool aberto: false
            property string tipo: ""
            property rect origem: Qt.rect(0, 0, 0, 0)
            property real progresso: 0          // 0 = no bloco de origem, 1 = cartão aberto
            Behavior on progresso { enabled: !win.modoMenu; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            function abrir(t, item) {
                if (item) {
                    const p = item.mapToItem(raiz, 0, 0)
                    origem = Qt.rect(p.x, p.y, item.width, item.height)
                }
                tipo = t; aberto = true
                progresso = 1
                if (t === "wifi") { win.cc("redes rapido"); win.cc("redes") }
                else if (t === "bt") win.cc("bt")
                else if (t === "tela") win.cc("luz")
                else if (t === "teclado") win.cc("teclado")
                else if (t === "telas") win.cc("telas")
                else if (t === "bateria") win.cc("bateria")
            }
            function fechar() { progresso = 0; aberto = false }

            anchors.fill: parent
            visible: progresso > 0.001
            // tocar fora do cartão volta para a Central (MouseArea: aceita o toque, nada passa para trás)
            // (no modo menu da barra, tocar fora fecha o menu)
            MouseArea { anchors.fill: parent; enabled: painelDetalhe.aberto; onClicked: win.modoMenu ? win.sair() : painelDetalhe.fechar() }

            // destino: largura cheia, encostado em cima, altura do conteúdo
            readonly property real destW: win.largura
            readonly property real destH: Math.min(raiz.height - 2 * win.margem, conteudo.implicitHeight + 24)
            Item {
                id: cartao
                readonly property real p: painelDetalhe.progresso
                x: painelDetalhe.origem.x + (win.margem - painelDetalhe.origem.x) * p
                y: painelDetalhe.origem.y + (win.margem - painelDetalhe.origem.y) * p
                width: painelDetalhe.origem.width + (painelDetalhe.destW - painelDetalhe.origem.width) * p
                height: painelDetalhe.origem.height + (painelDetalhe.destH - painelDetalhe.origem.height) * p
                MouseArea { anchors.fill: parent }   // toque no cartão (fora das linhas) não fecha
                // começa com a cor do bloco e se dissolve no painel, que encolheu até aqui
                Squircle {
                    anchors.fill: parent; radius: 28 + 4 * (1 - cartao.p)
                    color: Qt.rgba(1, 1, 1, 0.07 * (1 - cartao.p))
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.07 * (1 - cartao.p))
                }
                Loader {
                    id: conteudo
                    // criado fora do quadro da animação (antes travava ~100 ms ao abrir o detalhe)
                    asynchronous: true
                    x: 12; y: 12; width: parent.width - 24
                    opacity: Math.max(0, (cartao.p - 0.45) / 0.55)
                    readonly property real implicitHeight: item ? item.implicitHeight : 0
                    sourceComponent: ({ wifi: cWifi, bt: cBt, localsend: cLocalSend, foco: cFoco, tela: cTela, som: cSom, teclado: cTeclado, telas: cTelas, editar: cEditar, bateria: cBateria })[painelDetalhe.tipo] ?? null
                }
            }
        }

        // ---- peças dos submenus ----
        component Cabecalho: Item {
            id: cab
            property string titulo
            property bool comChave: false
            property bool ligado: false
            signal alternar()
            width: parent ? parent.width : 0; height: 32
            Texto { x: 4; anchors.verticalCenter: parent.verticalCenter; text: cab.titulo; font.weight: Font.Bold; font.pixelSize: 14 }
            Rectangle {   // interruptor azul do Mac
                visible: cab.comChave
                anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 22; radius: 11
                color: cab.ligado ? win.azul : Qt.rgba(1, 1, 1, 0.18)
                Behavior on color { ColorAnimation { duration: 160 } }
                Rectangle {
                    width: 18; height: 18; radius: 9; color: "white"; y: 2
                    x: cab.ligado ? parent.width - width - 2 : 2
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: cab.alternar() }
            }
        }
        component Secao: Texto { x: 4; height: 24; verticalAlignment: Text.AlignVCenter; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold; color: win.rotulo2 }
        component Divisor: Item { width: parent ? parent.width : 0; height: 9; Rectangle { anchors.centerIn: parent; width: parent.width - 8; height: 1; color: Tema.realce } }
        // concêntrica com o cartão: 28 de canto com 12 de margem (menus da barra: 14 com 12 -> 6)
        component LinhaMenu: Squircle {
            id: lm
            property string icone
            property bool ativo: false
            property string texto
            property string detalheTexto
            property string extra          // ícone à direita (cadeado, check)
            signal clicado()
            width: parent ? parent.width : 0; height: 34; radius: win.modoMenu ? 6 : 16
            color: hlm.hovered ? Tema.realce : "transparent"
            Rectangle {
                visible: lm.icone !== ""
                x: 4; anchors.verticalCenter: parent.verticalCenter
                width: 26; height: 26; radius: 13
                color: lm.ativo ? win.azul : Qt.rgba(1, 1, 1, 0.14)
                Simbolo { anchors.centerIn: parent; width: 14; height: 14; nome: lm.icone; cor: "white" }
            }
            Column {
                x: lm.icone !== "" ? 40 : 6; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 30
                Texto { width: parent.width; elide: Text.ElideRight; text: lm.texto }
                Texto { visible: lm.detalheTexto !== ""; width: parent.width; elide: Text.ElideRight; text: lm.detalheTexto; font.pixelSize: Tema.subtitulo; color: win.rotulo2 }
            }
            Simbolo { visible: lm.extra !== ""; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; nome: lm.extra; cor: win.rotulo2
                      peso: lm.extra === "check" || lm.extra === "plus" ? "bold" : "fill" }   // no fill, check/plus viram quadrados
            HoverHandler { id: hlm }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: lm.clicado() }
        }
        component Rodape: LinhaMenu { height: 30 }

        Component {
            id: cWifi
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Wi-Fi"; comChave: true; ligado: win.e.wifi; onAlternar: { win.acao("wifi"); win.e.wifi = !win.e.wifi } }
                Secao { visible: win.e.wifi && win.redes.some(r => r.conhecida); text: "Redes Conhecidas" }
                Repeater {
                    model: win.e.wifi ? win.redes.filter(r => r.conhecida) : []
                    LinhaMenu { required property var modelData; icone: "wifi-high"; ativo: modelData.ativa; texto: modelData.ssid; extra: modelData.segura ? "lock-simple" : ""; onClicado: win.cc("conectar " + win.citar(modelData.ssid)) }
                }
                // "Outras Redes ›" fica recolhido, como no Mac; tocar abre a lista
                Item {
                    id: outras
                    property bool aberta: false
                    visible: win.e.wifi && win.redes.some(r => !r.conhecida)
                    width: parent.width; height: 28
                    Secao { anchors.verticalCenter: parent.verticalCenter; text: "Outras Redes" }
                    Simbolo {
                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        width: 11; height: 11; nome: "caret-right"; peso: "bold"; cor: win.rotulo2
                        rotation: outras.aberta ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: outras.aberta = !outras.aberta }
                }
                Repeater {
                    model: win.e.wifi && outras.aberta ? win.redes.filter(r => !r.conhecida).slice(0, 8) : []
                    LinhaMenu { required property var modelData; icone: "wifi-high"; texto: modelData.ssid; extra: modelData.segura ? "lock-simple" : ""; onClicado: win.cc("conectar " + win.citar(modelData.ssid)) }
                }
                Divisor { }
                Rodape { texto: "Ajustes de Wi-Fi…"; onClicado: win.rodar("systemsettings kcm_networkmanagement") }
            }
        }
        Component {
            id: cBt
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Bluetooth"; comChave: true; ligado: win.e.bluetooth; onAlternar: { win.acao("bluetooth"); win.e.bluetooth = !win.e.bluetooth } }
                Secao { visible: win.e.bluetooth; text: win.aparelhos.length ? "Dispositivos" : "Nenhum dispositivo pareado" }
                Repeater {
                    model: win.e.bluetooth ? win.aparelhos : []
                    LinhaMenu { required property var modelData; icone: "bluetooth"; ativo: modelData.conectado; texto: modelData.nome; detalheTexto: modelData.conectado ? "Conectado" : ""; onClicado: { win.cc("btalternar " + modelData.mac); win.cc("bt") } }
                }
                Divisor { }
                Rodape { texto: "Ajustes de Bluetooth…"; onClicado: win.rodar("systemsettings kcm_bluetooth") }
            }
        }
        Component {
            id: cLocalSend
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "LocalSend" }
                LinhaMenu { icone: "paper-plane-tilt"; ativo: true; texto: "Enviar ou receber arquivos"; detalheTexto: "Aparelhos na mesma rede"; onClicado: win.rodar("flatpak run org.localsend.localsend_app") }
            }
        }
        Component {
            id: cFoco
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Foco" }
                LinhaMenu { icone: "moon"; ativo: win.e.foco; texto: "Não Perturbe"; detalheTexto: win.e.foco ? "Ativado" : ""; onClicado: { win.acao("foco"); win.e.foco = !win.e.foco } }
                LinhaMenu { icone: "clock"; texto: "Não Perturbe por 1 hora"; onClicado: { win.rodar("systemctl --user start foco.service && systemd-run --user --on-active=1h --unit=foco-fim-" + Date.now() + " systemctl --user stop foco.service") } }
                Divisor { }
                Rodape { texto: "Ajustes de Notificações…"; onClicado: win.rodar("systemsettings kcm_notifications") }
            }
        }
        Component {
            id: cTela
            Column {
                width: parent ? parent.width : 0
                spacing: 6
                Cabecalho { titulo: "Tela" }
                Regulador { width: parent.width; titulo: ""; valor: win.e.brilho; iconeMenor: "sun-dim"; iconeMaior: "sun"; color: "transparent"; border.width: 0; height: 40; onMudou: (v) => win.acao("brilho", v) }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 28
                    Repeater {
                        model: [ { t: "Modo Escuro", i: "circle-half", on: win.e.escuro, f: () => { win.acao("escuro"); win.e.escuro = !win.e.escuro } },
                                 { t: "Luz Noturna", i: "sun", on: win.luzNoturna, f: () => { win.cc("luzalternar"); win.luzNoturna = !win.luzNoturna } } ]
                        Column {
                            required property var modelData
                            spacing: 4
                            Circulo { anchors.horizontalCenter: parent.horizontalCenter; lado: 36; icone: modelData.i; ligado: modelData.on; corLigado: "black"; onClicado: modelData.f() }
                            Texto { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; font.pixelSize: Tema.subtitulo }
                            Texto { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.on ? "Ativado" : "Desativado"; font.pixelSize: Tema.nota; color: win.rotulo2 }
                        }
                    }
                }
                Divisor { }
                Rodape { texto: "Ajustes de Tela…"; onClicado: win.rodar("systemsettings kcm_kscreen") }
            }
        }
        Component {
            id: cSom
            // como o Mac (volume, saídas e Ajustes de Som…) mais o mixer: entradas (com mais de uma)
            // e os apps tocando, cada um com volume (até 150%), mudo e, tocando no nome, para qual
            // saída o som vai. Tudo ao vivo pelo módulo de áudio do Plasma. Filtros do Redrix não
            // aparecem (o EQ vale como "Alto-falantes", o microfone cru some atrás do com ganho).
            // O mesmo mixer, com entradas e apps gravando, fica na ilha (app Som).
            Column {
                id: som
                width: parent ? parent.width : 0
                Vol.SinkModel { id: mSaidas }
                Vol.SourceModel { id: mEntradas }
                Vol.SinkInputModel { id: mTocando }
                Vol.SourceOutputModel { id: mGravando }
                function objetos(m, n) {
                    const r = []
                    for (let i = 0; i < n; i++) r.push(m.data(m.index(i, 0), m.role("PulseObject")))
                    return r
                }
                function indisponivel(o) { return o.ports.length === 1 && o.ports[0].availability === Vol.Port.Unavailable }
                readonly property var todasSaidas: objetos(mSaidas, mSaidas.count)
                readonly property var todosTocando: objetos(mTocando, mTocando.count)
                readonly property var saidas: todasSaidas.filter(o => !o.virtualDevice && o.name !== "auto_null" && !indisponivel(o))
                readonly property var padrao: saidas.find(o => o.default) ?? null
                readonly property var entradas: {
                    const crus = objetos(mGravando, mGravando.count).filter(f => f.virtualStream).map(f => f.deviceIndex)
                    return objetos(mEntradas, mEntradas.count).filter(o => !o.name.endsWith(".monitor") && !crus.includes(o.index) && !indisponivel(o))
                }
                readonly property var apps: todosTocando.filter(f => !f.virtualStream && f.properties["media.role"] !== "event"
                                                                 && !String(f.properties["application.name"] ?? "").startsWith("speech-dispatcher"))
                // EQ (sink virtual) -> aparelho onde ele toca
                function saidaReal(i) {
                    const s = todasSaidas.find(o => o.index === i)
                    if (!s || !s.virtualDevice) return i
                    const f = todosTocando.find(f => f.virtualStream && f.properties["node.link-group"] === s.properties["node.link-group"])
                    return f ? f.deviceIndex : i
                }
                property var movendo: null

                Cabecalho { titulo: "Som" }
                // volume da saída padrão, ao vivo (não espera o estado.sh)
                Regulador {
                    width: parent.width; titulo: ""; color: "transparent"; border.width: 0; height: 40
                    valor: som.padrao ? Math.round(som.padrao.volume / Vol.PulseAudio.NormalVolume * 100) : win.e.volume
                    iconeMenor: som.padrao && som.padrao.muted ? "speaker-x" : "speaker-low"; iconeMaior: "speaker-high"
                    onMudou: (v) => { if (som.padrao) { som.padrao.volume = Math.round(v / 100 * Vol.PulseAudio.NormalVolume); if (som.padrao.muted) som.padrao.muted = false } else win.acao("volume", v) }
                }
                Secao { text: "Saída" }
                Repeater {
                    model: som.saidas
                    LinhaMenu { required property var modelData; icone: Aparelhos.simbolo(modelData, false); ativo: modelData.default; texto: Aparelhos.nome(modelData); onClicado: modelData.default = true }
                }
                Secao { visible: som.entradas.length > 1; text: "Entrada" }
                Repeater {
                    model: som.entradas.length > 1 ? som.entradas : []
                    LinhaMenu { required property var modelData; icone: Aparelhos.simbolo(modelData, true); ativo: modelData.default; texto: Aparelhos.nome(modelData); onClicado: modelData.default = true }
                }
                Secao { visible: som.apps.length > 0; text: "Apps" }
                Repeater {
                    model: som.apps
                    Column {
                        id: app
                        required property var modelData
                        width: som.width
                        Item {
                            id: linhaApp
                            width: parent.width; height: 44
                            readonly property int vol: Math.round(app.modelData.volume / Vol.PulseAudio.NormalVolume * 100)
                            property int local: vol
                            readonly property int mostrado: trilhoApp.mexendo ? local : vol
                            readonly property bool podeMover: som.saidas.length > 1
                            readonly property var destino: som.saidas.find(o => o.index === som.saidaReal(app.modelData.deviceIndex))
                            Kirigami.Icon {
                                x: 6; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
                                source: app.modelData.properties["application.icon_name"] || String(app.modelData.properties["application.process.binary"] ?? "").toLowerCase() || "audio-x-generic"
                                fallback: "audio-x-generic"
                                opacity: app.modelData.muted ? 0.4 : 1
                            }
                            Item {   // nome e, com mais de uma saída, para onde o som vai (toque troca)
                                x: 40; y: 4; height: 18; width: pctApp.x - x - 6
                                Texto {
                                    id: tnApp
                                    width: Math.min(implicitWidth, parent.width); elide: Text.ElideRight; font.pixelSize: Tema.chamada
                                    text: (app.modelData.properties["application.name"] || app.modelData.name)
                                          + (linhaApp.podeMover && linhaApp.destino ? "  ·  " + Aparelhos.nome(linhaApp.destino) : "")
                                    color: app.modelData.muted ? win.rotulo2 : win.rotulo
                                }
                                TapHandler { enabled: linhaApp.podeMover; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: som.movendo = som.movendo === app.modelData ? null : app.modelData }
                            }
                            Texto {
                                id: pctApp
                                anchors.right: mudoApp.left; anchors.rightMargin: 8; y: 5
                                text: linhaApp.mostrado + "%"; font.pixelSize: Tema.subtitulo; font.features: { "tnum": 1 }
                                color: linhaApp.mostrado > 100 ? Tema.laranja : win.rotulo2
                            }
                            Item {   // trilho 0–150%; acima de 100% fica laranja (reforço)
                                id: trilhoApp
                                x: 40; y: 22; width: mudoApp.x - x - 8; height: 18
                                readonly property bool mexendo: arrApp.active || tqApp.pressed
                                readonly property real p: linhaApp.mostrado / 150
                                opacity: app.modelData.muted ? 0.4 : 1
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Tema.realceForte }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; height: 4; radius: 2
                                    width: Math.max(4, parent.width * parent.p)
                                    color: linhaApp.mostrado > 100 ? Tema.laranja : win.rotulo
                                }
                                Rectangle { x: parent.width * 100 / 150 - 0.5; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 8; color: Qt.rgba(1, 1, 1, 0.35) }
                                function em(x) {
                                    let v = Math.round(Math.max(0, Math.min(1, x / width)) * 150)
                                    if (Math.abs(v - 100) <= 4) v = 100   // encaixa nos 100%
                                    linhaApp.local = v
                                    app.modelData.volume = Math.round(v / 100 * Vol.PulseAudio.NormalVolume)
                                    if (app.modelData.muted && v > 0) app.modelData.muted = false
                                }
                                DragHandler { id: arrApp; target: null; yAxis.enabled: false; onCentroidChanged: if (active) trilhoApp.em(centroid.position.x) }
                                TapHandler { id: tqApp; onTapped: (ev) => trilhoApp.em(ev.position.x) }
                            }
                            Rectangle {
                                id: mudoApp
                                anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                                width: 26; height: 26; radius: 13
                                color: app.modelData.muted ? "white" : Qt.rgba(1, 1, 1, hmuApp.hovered ? 0.18 : 0.10)
                                Simbolo { anchors.centerIn: parent; width: 13; height: 13; nome: app.modelData.muted ? "speaker-x" : "speaker-high"; cor: app.modelData.muted ? "black" : win.rotulo }
                                HoverHandler { id: hmuApp }
                                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: app.modelData.muted = !app.modelData.muted }
                            }
                        }
                        Flow {   // para qual saída mandar o som deste app
                            visible: som.movendo === app.modelData
                            x: 40; width: parent.width - 40; spacing: 6; bottomPadding: 6
                            Repeater {
                                model: parent.visible ? som.saidas : []
                                Rectangle {
                                    required property var modelData
                                    readonly property bool atual: linhaApp.destino === modelData
                                    height: 24; radius: 12; width: tdApp.implicitWidth + 20
                                    color: atual ? win.azul : Qt.rgba(1, 1, 1, hdApp.hovered ? 0.18 : 0.10)
                                    Texto { id: tdApp; anchors.centerIn: parent; font.pixelSize: Tema.subtitulo; text: Aparelhos.nome(modelData) }
                                    HoverHandler { id: hdApp }
                                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { app.modelData.deviceIndex = modelData.index; som.movendo = null } }
                                }
                            }
                        }
                    }
                }
                Divisor { }
                Rodape { texto: "Ajustes de Som…"; onClicado: win.rodar("systemsettings kcm_pulseaudio") }
            }
        }
        Component {
            id: cTeclado
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Brilho do Teclado" }
                Regulador { width: parent.width; titulo: ""; valor: win.brilhoTeclado; iconeMenor: "keyboard"; iconeMaior: "keyboard"; color: "transparent"; border.width: 0; height: 40; onMudou: (v) => { win.cc("teclado " + v); win.brilhoTeclado = v } }
                Divisor { }
                Rodape { texto: "Ajustes de Teclado…"; onClicado: win.rodar("systemsettings kcm_keyboard") }
            }
        }
        // menu da bateria (Mac 27: Bateria, Fonte de Energia, Modo de Energia › Pouca Energia, Ajustes da Bateria…)
        Component {
            id: cBateria
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Bateria"; Texto { anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; text: win.bat.pct + "%"; color: win.rotulo2 } }
                Texto { x: 4; height: 20; text: "Fonte de Energia: " + (win.bat.tomada ? "Adaptador de Energia" : "Bateria"); color: win.rotulo2 }
                Texto {
                    visible: win.bat.tempo !== "" && win.bat.estado !== "fully-charged"
                    x: 4; height: 20; color: win.rotulo2
                    text: (win.bat.estado === "charging" ? "Carregada em " : "Restam ") + win.bat.tempo
                }
                Divisor { }
                Secao { text: "Modo de Energia" }
                LinhaMenu {
                    icone: "battery-low"; ativo: win.bat.pouca; texto: "Pouca Energia"
                    onClicado: { win.acao("energia"); win.bat = Object.assign({}, win.bat, { pouca: !win.bat.pouca }) }
                }
                Divisor { }
                Rodape { texto: "Ajustes da Bateria…"; onClicado: win.rodar("systemsettings kcm_powerdevilprofilesconfig") }
            }
        }
        Component {
            id: cEditar
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Controles" }
                Secao { text: "Toque para pôr ou tirar da Central (até " + win.maxAtalhos + ")" }
                Repeater {
                    model: win.ordemCatalogo
                    LinhaMenu {
                        required property string modelData
                        readonly property bool presente: ajustes.atalhos.includes(modelData)
                        readonly property bool cabe: presente || ajustes.atalhos.length < win.maxAtalhos
                        icone: win.catalogo[modelData].icone; ativo: presente
                        texto: win.catalogo[modelData].nome
                        extra: presente ? "check" : cabe ? "plus" : ""
                        opacity: cabe ? 1 : 0.4
                        onClicado: if (cabe) win.alternarAtalho(modelData)
                    }
                }
            }
        }
        Component {
            id: cTelas
            Column {
                width: parent ? parent.width : 0
                Cabecalho { titulo: "Espelhamento de Tela" }
                Secao { text: "Espelhar ou Estender para:" }
                Repeater {
                    model: win.telas.filter(t => !t.interna)
                    LinhaMenu { required property var modelData; icone: "monitor"; ativo: modelData.ligada; texto: modelData.nome; onClicado: win.rodar("systemsettings kcm_kscreen") }
                }
                Texto { visible: !win.telas.some(t => !t.interna); x: 6; height: 28; verticalAlignment: Text.AlignVCenter; text: "Nenhuma tela externa conectada"; color: win.rotulo2 }
                LinhaMenu { icone: "device-mobile"; texto: "Celular ou tablet (KDE Connect)"; onClicado: win.rodar("kdeconnect-app") }
                Divisor { }
                Rodape { texto: "Ajustes de Tela…"; onClicado: win.rodar("systemsettings kcm_kscreen") }
            }
        }

        // vídeo 30-central-controle.mov: o fundo desfocado aparece de uma vez; ~65 ms depois os blocos
        // entram deslizando ~56 pt da esquerda com fade, desacelerando, em ~250 ms. Sem escala.
        SequentialAnimation {
            id: entrada
            NumberAnimation { target: raiz; property: "opacity"; to: 1; duration: 60 }
            ParallelAnimation {
                NumberAnimation { target: grade; property: "entrou"; to: 1; duration: 220; easing.type: Easing.OutQuad }
                NumberAnimation { target: grade; property: "deslize"; to: 0; duration: 260; easing.type: Easing.OutQuint }
            }
        }
        SequentialAnimation {
            id: saida
            ParallelAnimation {
                NumberAnimation { target: grade; property: "entrou"; to: 0; duration: 110; easing.type: Easing.InQuad }
                NumberAnimation { target: grade; property: "deslize"; to: -24; duration: 110; easing.type: Easing.InQuad }
            }
            NumberAnimation { target: raiz; property: "opacity"; to: 0; duration: 60 }
            ScriptAction { script: win.residente ? win.esconder() : Qt.quit() }
        }
    }
}
