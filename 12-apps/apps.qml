// Apps: a janela "Aplicativos" do macOS 27 (a que substituiu o Launchpad), recriada para o KDE.
// Medidas tiradas do print do macOS 27.2 (referencia-mac/01-apps.png, Retina 2x), em pt:
//   janela 844×577, cantos 26; botão voltar 32×32 (raio 9) a 17/12 da borda; título 26 pt
//   a 61 da borda; linha a 56; pílulas de 25 de altura (raio 8, texto 15, espaço 8) a 67;
//   grade de 7 colunas com passo de 115, ícones de 60 a 46 da borda, rótulo 14 a 10 do ícone.
// Superfície escura (preferência do Victor) com o desfoque do KWin na forma exata (14-vidro).
// Digitar filtra, Enter abre o primeiro, Esc limpa a busca e depois fecha, clique fora fecha.
// Botão direito (ou segurar o dedo, ou a tecla Menu) num app: menu com Dock, Mesa, início da sessão e
// desinstalar (#59). Quem descobre o tipo do app e desinstala é o acoes.py.
// Residente (apps.service, --residente): o processo fica carregado e só mostra/esconde a janela,
// então abre na hora e com a lista pronta; ao esconder, solta a parte gráfica (releaseResources).
// apps-mac alterna pelo DBus (org.redrix.Apps); sem o serviço, abre um processo avulso como antes.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC
import org.kde.plasma.plasma5support as P5S
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.redrix.vidro

Window {
    id: win
    // --perf: registra o intervalo entre quadros (ms) para medir a fluidez (20-testes/fluidez.py)
    readonly property bool perf: Qt.application.arguments.indexOf("--perf") >= 0
    property real ultimoQuadro: 0
    onFrameSwapped: if (perf) { const t = Date.now(); if (ultimoQuadro) console.warn("quadro", (t - ultimoQuadro).toFixed(1)); ultimoQuadro = t }
    readonly property bool residente: Qt.application.arguments.indexOf("--residente") >= 0
    visible: !residente
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Apps"
    width: 844; height: 577

    LayerShell.Window.scope: "apps-mac"
    // desinstalando com senha ou com o app aberto, vai para trás das janelas e solta o teclado: senão
    // cobriria o pedido da senha (ou a pergunta do app se quer salvar)
    LayerShell.Window.layer: desinstalar.darLugar ? LayerShell.Window.LayerBottom : LayerShell.Window.LayerTop
    // #35: abre na tela ativa (a do mouse ou do clique), não sempre na principal
    LayerShell.Window.wantsToBeOnActiveScreen: true
    LayerShell.Window.anchors: LayerShell.Window.AnchorNone
    LayerShell.Window.keyboardInteractivity: desinstalar.darLugar ? LayerShell.Window.KeyboardInteractivityNone
                                                                      : LayerShell.Window.KeyboardInteractivityExclusive

    readonly property color rotulo: Tema.texto
    readonly property color rotulo2: Tema.textoSecundario
    readonly property color separador: Tema.separador
    readonly property string fonte: "Inter"

    property var todos: []
    property var recentes: []
    property bool carregado: false
    property string categoria: ""         // "" = todos
    property string busca: ""
    readonly property var categorias: {
        const ordem = ["Produtividade e Finanças", "Entretenimento", "Utilitários", "Redes Sociais", "Criatividade", "Informação e Leitura", "Desenvolvimento", "Outros"]
        return ordem.filter(c => todos.some(a => a.categoria === c))
    }
    readonly property var filtrados: {
        const b = busca.toLowerCase()
        return todos.filter(a => (categoria === "" || a.categoria === categoria) && (b === "" || a.nome.toLowerCase().includes(b)))
    }
    readonly property var maisUsados: recentes.map(id => todos.find(a => a.id === id)).filter(a => a)

    // ---- seleção pelo teclado (#31) ----
    // índice único na ordem da tela: os mais usados (uma linha de 7) e depois a lista; -1 = nada
    // selecionado. Ao buscar, o primeiro resultado já vem selecionado (o Enter segue abrindo ele).
    property int sel: -1
    readonly property int nTopo: !busca && !categoria && maisUsados.length > 0 ? Math.min(7, maisUsados.length) : 0
    readonly property int nItens: nTopo + filtrados.length
    function itemSel() { return sel < 0 ? null : sel < nTopo ? maisUsados[sel] : filtrados[sel - nTopo] }
    onBuscaChanged: sel = busca && filtrados.length ? 0 : -1
    onCategoriaChanged: sel = -1
    // setas: esquerda/direita andam um; cima/baixo mudam de linha mantendo a coluna, inclusive entre
    // os mais usados e a lista; nas bordas a seleção para (não dá a volta)
    function mover(tecla) {
        if (nItens === 0) return
        if (sel < 0) { sel = 0; return }
        const c = 7
        if (tecla === Qt.Key_Left) sel = Math.max(0, sel - 1)
        else if (tecla === Qt.Key_Right) sel = Math.min(nItens - 1, sel + 1)
        else if (tecla === Qt.Key_Down) {
            if (sel < nTopo) sel = Math.min(nItens - 1, nTopo + sel)
            else { const j = sel - nTopo; if (Math.floor(j / c) < Math.floor((filtrados.length - 1) / c)) sel = nTopo + Math.min(filtrados.length - 1, j + c) }
        } else if (tecla === Qt.Key_Up) {
            if (sel >= nTopo) { const j = sel - nTopo; if (j >= c) sel = sel - c; else if (nTopo > 0) sel = Math.min(nTopo - 1, j) }
        }
    }

    function celula(i) { return i < nTopo ? gradeTopo.children[i] : gradeTodos.children[i - nTopo] }

    readonly property string script: Qt.resolvedUrl("apps.py").toString().replace("file://", "")
    P5S.DataSource {
        id: exec
        engine: "executable"
        connectedSources: ["python3 '" + win.script + "'"]   // ao iniciar; residente, de novo a cada vez que abre
        onNewData: (fonte, dados) => {
            if (fonte.startsWith("python3 '")) {
                const y = rolagem.contentY   // a lista nova não volta ao começo
                try { const d = JSON.parse(dados["stdout"]); win.todos = d.apps; win.recentes = d.recentes; win.carregado = true } catch (e) {}
                rolagem.contentY = Math.max(0, Math.min(y, rolagem.contentHeight - rolagem.height))
            }
            disconnectSource(fonte)
            if (fonte.startsWith("setsid")) win.sair()   // o app já saiu deste processo: pode fechar
        }
    }
    // setsid -f: o app abre fora deste processo; sem isso, o Apps fechava logo em seguida e levava
    // junto o kioclient antes de o app abrir (só abria quando dava tempo)
    function abrirApp(a) {
        exec.connectSource("setsid -f kioclient exec '" + a.arquivo.replace(/'/g, "'\\''") + "' >/dev/null 2>&1 #" + Date.now())
        garantia.start()
    }
    Timer { id: garantia; interval: 1500; onTriggered: win.sair() }
    function sair() { if (!saida.running && win.visible && !desinstalar.trabalhando) { menu.fechar(); desinstalar.fechar(); saida.start() } }

    // ---- menu do botão direito: pedidos ao acoes.py ----
    readonly property string ajudante: Qt.resolvedUrl("acoes.py").toString().replace("file://", "")
    function citar(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    property var esperando: ({})
    P5S.DataSource {
        id: execAcoes
        engine: "executable"
        onNewData: (fonte, dados) => {
            disconnectSource(fonte)
            const f = win.esperando[fonte]; delete win.esperando[fonte]
            let r
            try { r = JSON.parse(dados["stdout"]) } catch (e) { r = { ok: false, erro: "Algo deu errado." } }
            if (f) f(r)
        }
    }
    property int pedidos: 0
    function pedir(cmd, arquivo, extra, f) {
        const fonte = "python3 " + citar(ajudante) + " " + cmd + " " + citar(arquivo) + " " + extra + " #" + (++pedidos)
        if (f) esperando[fonte] = f
        execAcoes.connectSource(fonte)
    }
    function atualizar() { exec.connectSource("python3 '" + win.script + "' #" + Date.now()) }
    function mostrar() {
        garantia.stop(); saida.stop()
        menu.fechar(); desinstalar.fechar()
        busca = ""; categoria = ""; sel = -1; podeFechar = false; atrasoFechar.restart()
        raiz.opacity = 0; raiz.scale = 0.96
        visible = true; requestActivate(); raiz.forceActiveFocus(); entrada.restart()
        // a lista mostrada é a da memória; atualiza em segundo plano (app instalado/removido)
        atualizar()
    }
    ServicoDBus {
        nome: "org.redrix.Apps"
        // aberta|seleção|nome do app selecionado|menu e confirmação (os testes leem)
        estado: win.visible ? "aberta|" + win.sel + "|" + (win.itemSel() ? win.itemSel().nome : "") + "|"
                              + (desinstalar.aberta ? "confirmar:" + desinstalar.passo : menu.aberto ? "menu:" + menu.app.nome : "") : "fechada"
        onChamada: (tipo) => { if (tipo === "alternar") win.visible && !saida.running ? win.sair() : win.mostrar() }
    }

    // clique fora tira o foco: fecha (ignora a troca de foco logo ao abrir)
    property bool podeFechar: false
    Timer { id: atrasoFechar; interval: 500; running: true; onTriggered: win.podeFechar = true }
    onActiveChanged: if (!active && podeFechar) sair()   // desinstalando, sair() não fecha
    Component.onCompleted: if (!residente) requestActivate()

    component Texto: Text { font.family: win.fonte; color: win.rotulo }

    FocusScope {
        id: raiz
        anchors.fill: parent
        focus: true
        opacity: 0
        scale: 0.96
        Component.onCompleted: if (!win.residente) { entrada.start(); forceActiveFocus() }

        // superfície escura com desfoque do KWin na mesma forma
        AreaDeVidro { anchors.fill: parent; raio: 26; contraste: true }
        Squircle {
            anchors.fill: parent; radius: 26
            color: Qt.rgba(0.10, 0.10, 0.12, 0.66)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
        }

        // abre com fade e leve aproximação; fecha rápido
        ParallelAnimation {
            id: entrada
            NumberAnimation { target: raiz; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: raiz; property: "scale"; to: 1; duration: 240; easing.type: Easing.OutQuint }
        }
        ParallelAnimation {
            id: saida
            NumberAnimation { target: raiz; property: "opacity"; to: 0; duration: 130; easing.type: Easing.InCubic }
            NumberAnimation { target: raiz; property: "scale"; to: 0.97; duration: 130; easing.type: Easing.InCubic }
            onFinished: { if (win.residente) { win.visible = false; win.releaseResources() } else Qt.quit() }
        }

        Keys.onPressed: (ev) => {
            ev.accepted = true
            if (desinstalar.aberta) { desinstalar.tecla(ev.key); return }
            if (menu.aberto) { menu.tecla(ev.key); return }
            if (ev.key === Qt.Key_Menu || (ev.key === Qt.Key_F10 && ev.modifiers & Qt.ShiftModifier)) {
                const a = win.itemSel()
                if (a) { const c = win.celula(win.sel); if (c) { const p = c.mapToItem(raiz, c.width / 2, 60); menu.abrir(a, c.lugar, p.x, p.y) } }
            }
            else if (ev.key === Qt.Key_Escape) { if (win.busca || win.categoria) { win.busca = ""; win.categoria = "" } else win.sair() }
            else if (ev.key === Qt.Key_Backspace) win.busca = win.busca.slice(0, -1)
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { const a = win.itemSel() || win.filtrados[0]; if (a) win.abrirApp(a) }
            else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Right || ev.key === Qt.Key_Up || ev.key === Qt.Key_Down) win.mover(ev.key)
            else if (ev.text && ev.text.trim() !== "" || (ev.text === " " && win.busca)) win.busca += ev.text
            else ev.accepted = false
        }

        // ---- cabeçalho ----
        Rectangle {   // voltar (com filtro) ou lupa (sem filtro): 32×32, raio 9
            id: voltar
            x: 17; y: 12; width: 32; height: 32; radius: 9
            readonly property bool filtrando: win.categoria !== "" || win.busca !== ""
            color: Qt.rgba(1, 1, 1, hv.hovered ? 0.14 : 0.08)
            Behavior on color { ColorAnimation { duration: 120 } }
            Icone {
                anchors.centerIn: parent; width: 18; height: 18
                nome: voltar.filtrando ? "caret-left" : "magnifying-glass"; peso: "bold"; cor: win.rotulo
            }
            HoverHandler { id: hv }
            TapHandler { onTapped: { win.categoria = ""; win.busca = "" } }
        }
        Texto {
            x: 61; anchors.verticalCenter: voltar.verticalCenter
            width: parent.width - x - 160; elide: Text.ElideRight
            text: win.busca ? win.busca : (win.categoria || "Aplicativos")
            font.pixelSize: Tema.tituloGrande; font.weight: Font.Normal
            color: win.busca ? win.rotulo : Tema.rotulo
        }
        Texto {
            anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: voltar.verticalCenter
            visible: !win.busca
            text: "Digite para buscar"; font.pixelSize: Tema.chamada; color: win.rotulo2
        }
        Rectangle { id: linha1; x: 19; y: 56; width: parent.width - 38; height: 1; color: win.separador }

        // ---- pílulas de categoria ----
        ListView {
            id: pilulas
            x: 19; y: 67; width: parent.width - 38; height: 25
            orientation: ListView.Horizontal; spacing: 8; clip: true
            visible: !win.busca
            model: win.categorias
            delegate: Rectangle {
                required property string modelData
                height: 25; width: tp.implicitWidth + 16; radius: 8
                color: win.categoria === modelData ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, hp.hovered ? 0.14 : 0.08)
                Behavior on color { ColorAnimation { duration: 120 } }
                Texto { id: tp; anchors.centerIn: parent; text: modelData; font.pixelSize: Tema.titulo3; color: Qt.rgba(1, 1, 1, 0.80) }
                HoverHandler { id: hp }
                TapHandler { onTapped: win.categoria = (win.categoria === modelData ? "" : modelData) }
            }
        }

        // ---- grade: passo 115, ícones de 60 ----
        Flickable {
            id: rolagem
            x: 0; y: win.busca ? 64 : 112
            width: parent.width; height: parent.height - y - 6
            contentHeight: conteudo.height + 24
            clip: true
            boundsBehavior: Flickable.DragOverBounds
            QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }
            // a rolagem acompanha a seleção quando ela sai da área visível (linha de 108; divisória de 19)
            Connections {
                target: win
                function onSelChanged() {
                    if (win.sel < 0) return
                    const y = win.sel < win.nTopo ? 0 : (win.nTopo > 0 ? 108 + 19 : 0) + Math.floor((win.sel - win.nTopo) / 7) * 108
                    if (y < rolagem.contentY) rolagem.contentY = y
                    else if (y + 108 > rolagem.contentY + rolagem.height) rolagem.contentY = y + 108 - rolagem.height + 12
                }
            }

            Column {
                id: conteudo
                x: (parent.width - 7 * 115) / 2; width: 7 * 115
                spacing: 0
                Grid {
                    id: gradeTopo
                    objectName: "topo"   // o ícone sabe em que parte está (a seleção conta as duas)
                    visible: !win.busca && !win.categoria && win.maisUsados.length > 0
                    columns: 7
                    Repeater { model: win.maisUsados.slice(0, 7); delegate: icone }
                }
                Item {   // divisória entre os mais usados e a lista completa
                    visible: !win.busca && !win.categoria && win.maisUsados.length > 0
                    width: parent.width; height: 19
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; x: 4; width: parent.width - 8; height: 1; color: win.separador }
                }
                Grid {
                    id: gradeTodos
                    columns: 7
                    Repeater { model: win.filtrados; delegate: icone }
                }
                Texto {
                    visible: win.carregado && win.filtrados.length === 0
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; topPadding: 60
                    text: "Nenhum app encontrado"; font.pixelSize: Tema.titulo3; color: win.rotulo2
                }
            }
        }

        Component {
            id: icone
            Item {
                id: cel
                required property var modelData
                required property int index
                width: 115; height: 108
                readonly property bool selecionado: parent && (parent.objectName === "topo" ? win.sel === index : win.sel === win.nTopo + index)
                // qual dos dois ícones do mesmo app (mais usados ou lista) está com o menu aberto
                readonly property string lugar: (parent && parent.objectName === "topo" ? "topo:" : "lista:") + modelData.arquivo
                // destaque da seleção pelo teclado ou do menu aberto; Rectangle (não Squircle): o Apps é desenhado por software
                Rectangle {
                    anchors.fill: parent; anchors.margins: 4; radius: 14
                    color: Tema.realceForte; visible: cel.selecionado || (menu.aberto && menu.lugar === cel.lugar)
                }
                // ícones que não são "squircle" ganham a base cinza arredondada, como no macOS 26/27
                Item {
                    id: img
                    anchors.horizontalCenter: parent.horizontalCenter; y: 10
                    width: 60; height: 60
                    scale: tc.pressed ? 0.92 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    // squircle pré-desenhado: o Apps é desenhado por software, em que o Shape do
                    // Squircle ignora o recorte da lista e as linhas roladas vazam por cima da janela
                    Image {
                        anchors.fill: parent; anchors.margins: 3
                        visible: base.precisa
                        source: "base-icone.svg"; sourceSize: Qt.size(108, 108); cache: true
                    }
                    Kirigami.Icon {
                        id: base
                        readonly property bool precisa: cel.modelData.base === true
                        anchors.centerIn: parent
                        width: precisa ? 38 : 60; height: width
                        roundToIconSize: false
                        source: cel.modelData.icone
                        fallback: "application-x-executable"   // ex.: o caminho do ícone está num disco desmontado
                    }
                }
                Texto {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.top: img.bottom; anchors.topMargin: 10
                    width: parent.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: cel.modelData.nome; font.pixelSize: 14
                }
                function menuEm(p) { const q = cel.mapToItem(raiz, p.x, p.y); menu.abrir(cel.modelData, cel.lugar, q.x, q.y) }
                TapHandler { id: tc; onTapped: win.abrirApp(cel.modelData) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: (p) => cel.menuEm(p.position) }
                TapHandler { acceptedDevices: PointerDevice.TouchScreen; onLongPressed: cel.menuEm(point.position) }
            }
        }

        // ---- menu do botão direito ----
        MouseArea {   // clique fora do menu fecha; o botão direito em outro app já abre o dele
            anchors.fill: parent
            visible: menu.aberto
            acceptedButtons: Qt.AllButtons
            // o esquerdo fecha ao soltar: escondendo a área no aperto, o clique caía no ícone de baixo
            onPressed: (m) => { if (m.button === Qt.RightButton) { menu.fechar(); m.accepted = false } }
            onClicked: menu.fechar()
            onWheel: (w) => w.accepted = true
        }
        MenuDoApp {
            id: menu
            limite: raiz
            onEscolhida: (acao, app, valor) => {
                if (acao === "abrir") win.abrirApp(app)
                else if (acao === "acao") { win.pedir("rodar", app.arquivo, win.citar(valor)); win.sair() }
                else if (acao === "mostrar") { win.pedir("mostrar", app.arquivo, ""); win.sair() }
                else if (acao === "desinstalar") desinstalar.abrir(app)
                else win.pedir(acao, app.arquivo, valor ? "1" : "0")
            }
            onPrecisaInfo: (app) => {
                win.pedir("info", app.arquivo, "", r => { if (menu.aberto && menu.app.arquivo === app.arquivo) menu.info = r })
                desinstalar.preparar(app)
            }
        }

        // ---- confirmação de desinstalar ----
        Desinstalar {
            id: desinstalar
            anchors.fill: parent
            pedir: win.pedir
            onSaiu: win.atualizar()
            onDarLugarChanged: if (!darLugar && win.visible) { win.podeFechar = false; atrasoFechar.restart(); win.requestActivate(); raiz.forceActiveFocus() }
            onFecharApps: win.sair()
        }
    }
}
