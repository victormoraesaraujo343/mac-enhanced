// Dock no estilo do macOS, feito a partir das fichas (FICHAS-MAC.md, estudo no macOS 27.2):
// - casas de 60 pt (ícone 56), divisória de 27, ponto embaixo dos apps abertos, fundo escuro com desfoque;
// - ampliação ao passar o mouse (curva cossenoide, até 1,45×, entra e sai com suavidade);
// - nome do app numa cápsula acima do ícone; o ícone pula enquanto o app abre;
// - clique direito com os menus do Mac (ações do app, Opções ›, Mostrar Todas as Janelas, Ocultar,
//   Encerrar; Lixo: Abrir, Esvaziar Lixo com confirmação; Downloads: Leque/Grade, Abrir);
// - Lixo vazio/cheio, arrastar arquivo para o Lixo, pilha de Downloads em leque ou grade;
// - publica a posição de cada ícone para o efeito gênio do KWin ao minimizar.
// Rodar: qml6 dock.qml (o dock.service faz isso no login)
import QtQuick
import QtQuick.Window
import QtCore
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import org.kde.pipewire as PipeWire
import QtQml.Models
import Qt.labs.folderlistmodel

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Dock"

    // ---- medidas (pt) -----------------------------------------------------------------------------
    // modo tablet (#41, aparelho dobrado): ícones do tamanho dos do Dock do iPad e sem ampliação; a troca
    // é animada (o tamanho cresce junto com o fundo)
    readonly property bool tablet: ModoTablet.ativo
    property real casa: tablet ? 76 : 60     // largura de cada ícone no Dock
    property real icone: tablet ? 68 : 54
    property real divisoria: tablet ? 32 : 27
    property real fundoAltura: tablet ? 88 : 70
    property real fundoRaio: tablet ? 28 : 22
    property real margemBaixo: tablet ? 8 : 6
    Behavior on casa { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on icone { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on divisoria { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on fundoAltura { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on fundoRaio { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on margemBaixo { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    readonly property real ampliacao: 1.45   // escala máxima sob o mouse
    readonly property real alcance: 3 * casa // até onde a ampliação chega nos vizinhos

    readonly property color texto: Tema.texto
    readonly property color texto2: Tema.textoSecundario
    readonly property color cartao: Qt.rgba(0.11, 0.11, 0.13, 0.82)
    readonly property string fonte: "Inter"

    // ---- itens: apps (TasksModel) | divisória | Downloads | Lixo ---------------------------------
    readonly property int nApps: tarefas.count
    readonly property real larguraBase: nApps * casa + divisoria + 2 * casa
    readonly property real larguraFundo: larguraBase + 12

    // Tamanho FIXO: redimensionar a superfície a cada hover fazia o Dock aparecer gigante por um
    // quadro ao entrar e sair rápido com o mouse. Quem decide onde o mouse "pega" são as
    // AreaDeEntrada (região de entrada); no resto, o clique passa para as janelas de trás.
    readonly property bool expandido: testeExpandido || hover.hovered || menu.aberto || pilha.aberta || confirmar.aberta || chamadoPeloToque
    width: Screen.width
    height: 730       // o nome girado do item mais alto do leque sobe além dele

    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom
    // sem reservar espaço: as janelas maximizadas vão até a borda de baixo e o Dock desvia delas
    // (ver "desviar das janelas" abaixo), como o Dock do PC do Victor ("Desviar das janelas")
    LayerShell.Window.exclusionZone: 0
    // como o Dock do Mac, não pega o foco ao clicar (senão o app da frente deixaria de ser o da
    // frente); teclado só com um menu/pilha/confirmação aberto (Esc, setas)
    LayerShell.Window.keyboardInteractivity: menu.aberto || pilha.aberta || confirmar.aberta
                                             ? LayerShell.Window.KeyboardInteractivityOnDemand
                                             : LayerShell.Window.KeyboardInteractivityNone

    // ---- apps fixos ----------------------------------------------------------------------------------
    Settings {
        id: ajustes
        category: "Dock"
        property var fixos: [
            "applications:org.kde.dolphin.desktop", "applications:apps-mac.desktop", "applications:firefox.desktop",
            "applications:com.anthropic.Claude.desktop", "applications:chatgpt.desktop", "applications:org.kde.konsole.desktop",
            "applications:org.localsend.localsend_app.desktop", "applications:vlc.desktop", "applications:systemsettings.desktop"]
        property string downloadsComo: "leque"     // leque | grade
    }
    TaskManager.TasksModel {
        id: tarefas
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        filterByVirtualDesktop: false
        filterByActivity: false
        filterNotMinimized: false
        launcherList: ajustes.fixos
        onLauncherListChanged: if (JSON.stringify(launcherList) !== JSON.stringify(ajustes.fixos)) ajustes.fixos = launcherList
    }
    TaskManager.VirtualDesktopInfo { id: areas }
    TaskManager.ActivityInfo { id: atividades }
    Component.onCompleted: {
        tarefas.virtualDesktop = Qt.binding(() => areas.currentDesktop); tarefas.activity = Qt.binding(() => atividades.currentActivity)
        // teste: --mx=N simula o mouse; --menu=k abre o menu do item k (99 = Lixo, 98 = Downloads)
        for (const a of Qt.application.arguments) {
            if (a.startsWith("--mx=")) { teste.mx = parseFloat(a.slice(5)); teste.start() }
            if (a.startsWith("--menu=")) { teste.qual = parseInt(a.slice(7)); teste.start() }
        }
    }
    Timer {
        id: teste
        property real mx: -1
        property int qual: -1
        interval: 1500
        onTriggered: {
            if (mx >= 0) { win.testeExpandido = true; win.mx = mx; win.fator = 1; nome.mostrar(linha.children[Math.min(Math.floor(mx / win.casa), win.nApps - 1)], (linha.children[Math.min(Math.floor(mx / win.casa), win.nApps - 1)].model.AppName || "")) }
            if (qual === 99) menu.abrirLixo(lixo)
            else if (qual === 98) menu.abrirDownloads(downloads)
            else if (qual >= 0) menu.abrirApp(linha.children[qual])
        }
    }
    property bool testeExpandido: false

    // ---- arrastar para reordenar / tirar do Dock (como no Mac) ----------------------------------
    property int arrastando: -1          // índice do app sendo arrastado (-1 = nenhum)
    property int alvoArrasto: -1         // onde ele vai cair
    property bool removendo: false       // arrastado para fora do Dock: soltar tira o ícone
    property point pontoArrasto: Qt.point(0, 0)   // na cena
    property var iconeArrasto: null
    // nova ordem: move na tela e grava a ordem dos fixados (o move do TasksModel não mexe na lista)
    function reordenar(de, para) {
        const urls = []
        for (let i = 0; i < linha.children.length; i++) {
            const c = linha.children[i]
            if (c.model && c.index !== undefined) urls[c.index] = String(c.model.LauncherUrlWithoutIcon || "")
        }
        const [movido] = urls.splice(de, 1); urls.splice(para, 0, movido)
        const fixos = urls.filter(u => u && tarefas.launcherPosition(u) >= 0)
        tarefas.move(de, para)
        tarefas.launcherList = fixos
        ajustes.fixos = fixos
    }
    function janelaDoApp(acao, item) {
        const ids = item.model.WinIdList || []
        if (ids.length) rodar("python3 '" + ajudante + "' janela " + acao + " " + ids.map(i => citar(i)).join(" "))
    }
    function deslocamento(k) {           // os outros abrem espaço para o ícone arrastado
        if (arrastando < 0 || k === arrastando || removendo) return 0
        if (arrastando < alvoArrasto && k > arrastando && k <= alvoArrasto) return -casa
        if (arrastando > alvoArrasto && k < arrastando && k >= alvoArrasto) return casa
        return 0
    }

    // --perf: registra o intervalo entre quadros (ms) para medir a fluidez das animações
    readonly property bool perf: Qt.application.arguments.indexOf("--perf") >= 0
    property real ultimoQuadro: 0
    onFrameSwapped: if (perf) { const t = Date.now(); if (ultimoQuadro) console.warn("quadro", (t - ultimoQuadro).toFixed(1), desce.toFixed(1)); ultimoQuadro = t }

    // ---- selos (número vermelho e progresso) vindos de selos.py --------------------------------------
    property var selos: ({})          // "app.desktop" -> { n, p }
    ServicoDBus {
        nome: "org.redrix.Dock"
        // para os testes: selos e onde fica cada ícone (centro, em px lógicos da tela)
        estado: JSON.stringify({ selos: win.selos, icones: win.posicoes, coberto: win.coberto, recolhido: win.recolhido, lixoCheio: win.lixoCheio, ampliando: win.fator > 0 && !win.tablet, tablet: win.tablet, icone: win.icone, menu: menu.aberto, pilha: pilha.aberta,
                                 fixos: tarefas.launcherList.map(u => String(u)) })
        onChamada: (tipo, valor, texto) => {
            if (tipo === "tela") { win.irParaTela(texto); return }
            if (tipo === "toque" || tipo === "toqueFim" || tipo === "toqueFora") { win.toque(tipo, valor); return }
            if (tipo === "fixar") {   // menu do Apps (#59): põe (1) ou tira (0) um app dos fixos
                const fixo = tarefas.launcherPosition(texto) >= 0
                if (valor && !fixo) tarefas.requestAddLauncher(texto)
                else if (!valor && fixo) tarefas.requestRemoveLauncher(texto)
                return
            }
            if (tipo !== "selo") return
            const [app, prog] = texto.split("|")
            const s = Object.assign({}, win.selos); s[app] = { n: valor, p: parseFloat(prog) }
            win.selos = s
        }
    }
    property var posicoes: ({})
    // #35: o Dock fica numa tela só, a que está em foco; o script do KWin (27-janelas) avisa a troca.
    // Uma superfície de camada não muda de tela aberta: esconde, troca e mostra de novo.
    function irParaTela(nome) {
        const s = Qt.application.screens.find(t => t.name === nome)
        if (!s || (win.screen && win.screen.name === nome)) return
        win.visible = false
        win.screen = s
        win.visible = true
    }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            const p = {}
            for (let i = 0; i < linha.children.length; i++) {
                const c = linha.children[i]
                if (!c.model || c.index === undefined) continue
                const u = String(c.model.LauncherUrlWithoutIcon || c.model.AppId || "")
                const g = c.mapToGlobal(c.width / 2, c.height / 2)
                p[u.slice(u.lastIndexOf(":") + 1).split("/").pop() || String(c.model.AppId)] = Math.round(g.x)
            }
            p["Downloads"] = Math.round(downloads.mapToGlobal(downloads.width / 2, 0).x)
            p["Lixo"] = Math.round(lixo.mapToGlobal(lixo.width / 2, 0).x)
            if (JSON.stringify(p) !== JSON.stringify(win.posicoes)) win.posicoes = p
        }
    }
    function seloDe(url) { const u = String(url || ""), id = u.slice(u.lastIndexOf(":") + 1).split("/").pop(); return selos[id] }

    // ---- comandos ------------------------------------------------------------------------------------
    readonly property string ajudante: Qt.resolvedUrl("dock.py").toString().replace("file://", "")
    // Lixo cheio/vazio: a pasta do Lixo vigiada pelo próprio Qt (sem rodar nada de 2 em 2 s)
    FolderListModel {
        id: pastaLixo
        folder: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/Trash/files"
        showDirs: true; showHidden: true; showDotAndDotDot: false
    }
    readonly property bool lixoCheio: pastaLixo.count > 0
    property var downloadsItens: []
    P5S.DataSource {
        id: exec
        engine: "executable"
        onNewData: (fonte, dados) => {
            const s = dados["stdout"].trim()
            if (fonte.includes("' downloads")) { try { win.downloadsItens = JSON.parse(s) } catch (e) {} }
            if (fonte.includes("' acoes ")) { try { menu.acoesDoApp = JSON.parse(s) } catch (e) {} }
            disconnectSource(fonte)
        }
    }
    // setsid -f: o programa aberto pelo Dock não fica preso ao Dock (sobrevive a um reinício dele)
    function rodar(cmd) { exec.connectSource("setsid -f sh -c " + citar(cmd) + " >/dev/null 2>&1 #" + Date.now()) }
    function citar(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function arquivoDesktop(url) {
        // "applications:x.desktop" ou "file:///…/x.desktop" -> caminho do .desktop
        const u = String(url)
        if (u.startsWith("file://")) return u.slice(7)
        if (u.startsWith("applications:")) return u.slice(13)
        return u
    }

    // ---- desviar das janelas ------------------------------------------------------------------------
    // Uma janela (não minimizada, nesta área de trabalho) que encoste na faixa do Dock o faz descer
    // para fora da tela; encostar o mouse na borda de baixo o traz de volta por cima da janela, e ele
    // desce de novo quando o mouse sai. Sem janela por perto, fica sempre à vista.
    TaskManager.TasksModel {
        id: janelasVisiveis
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        filterByActivity: true
        filterMinimized: true
        virtualDesktop: areas.currentDesktop
        activity: atividades.currentActivity
    }
    // as janelas vêm em coordenadas da área de trabalho inteira; com duas telas, a do Dock pode não começar
    // em 0,0 (notebook embaixo do monitor), então a zona soma a origem da tela (#35)
    readonly property rect zonaDock: Qt.rect(Screen.virtualX + (Screen.width - larguraFundo) / 2,
                                             Screen.virtualY + Screen.height - fundoAltura - margemBaixo,
                                             larguraFundo, fundoAltura + margemBaixo)
    Instantiator {
        id: geometrias
        model: janelasVisiveis
        delegate: QtObject {
            required property var model
            readonly property rect g: model.Geometry ?? Qt.rect(0, 0, 0, 0)
            readonly property bool cobre: !model.IsMinimized && g.width > 0
                && g.x < win.zonaDock.x + win.zonaDock.width && g.x + g.width > win.zonaDock.x
                && g.y < win.zonaDock.y + win.zonaDock.height && g.y + g.height > win.zonaDock.y
            onCobreChanged: win.recontarCobertura()
        }
        onObjectAdded: win.recontarCobertura()
        onObjectRemoved: Qt.callLater(win.recontarCobertura)
    }
    property bool coberto: false
    function recontarCobertura() {
        let c = false
        for (let i = 0; i < geometrias.count; i++) { const o = geometrias.objectAt(i); if (o && o.cobre) { c = true; break } }
        coberto = c
    }
    // desce depois de um instante (o mouse pode estar só passando); sobe na hora
    readonly property bool deveRecolher: coberto && !expandido && arrastando < 0
    property bool recolhido: false
    onDeveRecolherChanged: deveRecolher ? recolher.restart() : (recolher.stop(), recolhido = false)
    Timer { id: recolher; interval: 400; onTriggered: win.recolhido = win.deveRecolher }
    // quanto o Dock desce para sair da tela; desce = onde está agora (0 = à vista, caminho = escondido)
    readonly property real caminho: fundoAltura + margemBaixo + 8
    readonly property real desceAlvo: puxando ? caminho * (1 - elastico(puxado)) : (recolhido ? caminho : 0)
    property real desce: 0
    property real desceVel: 0               // px/s, para a mola continuar com o embalo do dedo
    // com o dedo, o Dock segue o dedo sem atraso; solto (ou pelo mouse), uma mola leva ao lugar
    onDesceAlvoChanged: if (puxando) { desce = desceAlvo; mola.running = false } else mola.running = true
    // mola (resposta 0,36 s, amortecimento 0,88: como as do iOS, quase sem quicar); passos de até
    // 4 ms para ficar estável mesmo num quadro atrasado
    FrameAnimation {
        id: mola
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), resp = 0.36, amort = 0.88
            const k = Math.pow(2 * Math.PI / resp, 2), c = 4 * Math.PI * amort / resp, alvo = win.desceAlvo
            let x = win.desce, v = win.desceVel
            const n = Math.max(1, Math.ceil(dt / 0.004)), h = dt / n
            for (let i = 0; i < n; i++) { v += (-k * (x - alvo) - c * v) * h; x += v * h }
            if (Math.abs(x - alvo) < 0.25 && Math.abs(v) < 8) { x = alvo; v = 0; running = false }
            win.desceVel = v; win.desce = x
        }
    }

    // ---- chamar pelo toque (#27, #37) -------------------------------------------------------------------
    // o 24-gestos/gestos.py lê o touchscreen sem capturar e avisa a cada evento do dedo: "toque" enquanto o
    // dedo sobe da borda de baixo (valor = quanto subiu, em décimos de milésimo da altura da tela),
    // "toqueFim" ao soltar (valor = velocidade para cima, na mesma unidade por segundo) e "toqueFora" num
    // toque longe da borda (valor = altura do toque). O Dock segue o dedo; passando do fim, resiste como
    // elástico. Ao soltar, conta também o embalo: um peteleco para cima abre mesmo antes da metade.
    property real puxado: 0                 // 0..1 do caminho de volta, enquanto o dedo sobe (passa de 1)
    property bool puxando: false
    property bool chamadoPeloToque: false
    // o dedo e a tela não batem no mesmo ritmo (o touchscreen manda ~80–120 eventos por segundo, a tela
    // desenha 60): usar sempre o último evento dava passos desiguais (1,5 px, 3 px, 1,5 px...). A cada
    // quadro o Dock desenha onde o dedo estava um intervalo de eventos atrás, interpolado: passos iguais.
    property var amostras: []               // [ms, puxado] dos últimos eventos do dedo
    FrameAnimation {
        running: win.puxando
        onTriggered: {
            const a = win.amostras, n = a.length
            if (n < 2) return
            const intervalo = Math.max(8, Math.min(25, (a[n - 1][0] - a[0][0]) / (n - 1)))
            const t = Date.now() - intervalo
            let p = a[n - 1][1]
            if (t <= a[0][0]) p = a[0][1]
            else for (let i = n - 1; i > 0; i--)
                if (a[i - 1][0] <= t) { const f = Math.min(1, (t - a[i - 1][0]) / Math.max(1, a[i][0] - a[i - 1][0])); p = a[i - 1][1] + (a[i][1] - a[i - 1][1]) * f; break }
            win.puxado = p
        }
    }
    function elastico(p) { return p <= 1 ? Math.max(0, p) : 1 + 0.15 * (1 - 1 / (1 + (p - 1) / 0.3)) }
    function toque(tipo, valor) {
        const altura = valor / 10000 * Screen.height
        if (tipo === "toque") {
            if (!recolhido && !puxando) return          // só puxa o Dock que está recolhido
            amostras = amostras.slice(-7).concat([[Date.now(), altura / caminho]])
            if (!puxando) { puxado = altura / caminho; puxando = true }
        } else if (tipo === "toqueFim") {
            if (!puxando) return
            const vel = Math.max(-4000, Math.min(4000, altura))   // px/s, para cima
            const ultimo = amostras.length ? amostras[amostras.length - 1][1] : puxado
            // onde o dedo pararia com o embalo (como o iOS projeta o gesto)
            if (ultimo + vel * 0.15 / caminho >= 0.5) chamadoPeloToque = true   // fica aberto
            desceVel = -vel
            puxando = false; puxado = 0; amostras = []
        } else if (tipo === "toqueFora") {
            // toque acima do Dock fecha o que o toque abriu (como tocar fora no iPad)
            if (chamadoPeloToque && altura < Screen.height - caminho - 12) chamadoPeloToque = false
        }
    }
    // tocar num ícone do Dock aberto pelo toque abre o app e o Dock recolhe; com o menu (dedo segurado)
    // aberto, o próprio menu o mantém de pé
    Timer { id: soltarToque; interval: 700; onTriggered: win.chamadoPeloToque = false }
    // chamado pelo dedo e depois esquecido (a pessoa seguiu no mouse ou no teclado, e nenhum outro toque
    // vem soltar): recolhe sozinho; com algo aberto, um ícone no arrasto ou o dedo/mouse no Dock, espera
    Timer {
        interval: 6000
        running: win.chamadoPeloToque && !dedoNoDock.active && !hover.hovered && !menu.aberto && !pilha.aberta
                 && !confirmar.aberta && win.arrastando < 0
        onTriggered: win.chamadoPeloToque = false
    }

    // ---- ampliação -----------------------------------------------------------------------------------
    property real mx: -9999                 // mouse, na coordenada do Dock sem ampliação
    property real fator: 0                  // 0 = parado, 1 = ampliando (entra e sai suave)
    Behavior on fator { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    function centroBase(k) {                // centro do item k (0..nApps+2) sem ampliação
        if (k < nApps) return k * casa + casa / 2
        if (k === nApps) return nApps * casa + divisoria / 2
        return nApps * casa + divisoria + (k - nApps - 1) * casa + casa / 2
    }
    function escala(k) {
        if (fator <= 0 || tablet) return 1
        const d = Math.abs(mx - centroBase(k))
        if (d >= alcance) return 1
        return 1 + (ampliacao - 1) * fator * (Math.cos(Math.PI * d / alcance) + 1) / 2
    }

    // ---- palco ---------------------------------------------------------------------------------------
    Item {
        id: palco
        anchors.fill: parent

        PointHandler {   // só observa (não pega o toque): um toque dentro do Dock aberto pelo dedo
            id: dedoNoDock
            acceptedDevices: PointerDevice.TouchScreen
            onActiveChanged: if (!active && win.chamadoPeloToque) soltarToque.restart()
        }
        // ampliação e nomes só com mouse, touchpad ou caneta no ar: o dedo não tem "passar por cima" (#37)
        HoverHandler {
            id: hover
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
            onHoveredChanged: {
                win.fator = hovered && !menu.aberto && !pilha.aberta ? 1 : 0
                if (!hovered) win.chamadoPeloToque = false      // o mouse assumiu: sair com ele recolhe
            }
            onPointChanged: {
                const esq = (win.width - win.larguraBase) / 2
                win.mx = point.position.x - esq
            }
        }

        // onde o Dock recebe o mouse: o fundo até a borda da tela; com o mouse em cima, também a
        // faixa dos ícones ampliados (senão subir o mouse sobre o ícone grande tiraria o hover)
        AreaDeEntrada {
            x: fundo.x; width: fundo.width
            readonly property real extra: hover.hovered ? win.icone * (win.ampliacao - 1) + 34 : 0
            y: fundo.y - extra; height: Math.max(0, palco.height - y)
        }
        // Dock recolhido: a borda de baixo da tela (na largura do Dock) o chama de volta
        AreaDeEntrada { visible: win.desce > 0; x: fundo.x; width: fundo.width; y: palco.height - 2; height: 2 }

        // fundo: cartão escuro com desfoque, acompanha a largura ampliada
        Item {
            id: fundo
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: win.margemBaixo - win.desce
            width: linha.width + 12
            height: win.fundoAltura
            AreaDeVidro { anchors.fill: parent; raio: win.fundoRaio; contraste: true }
            Squircle {
                anchors.fill: parent; radius: win.fundoRaio
                color: Qt.rgba(0.10, 0.10, 0.12, 0.55)
                border.width: 1; border.color: Tema.contorno
            }
        }

        Row {
            id: linha
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: fundo.bottom; anchors.bottomMargin: (win.fundoAltura - win.icone) / 2
            height: win.icone

            Repeater {
                model: tarefas
                delegate: Item {
                    id: app
                    required property int index
                    required property var model
                    readonly property real s: win.escala(index)
                    readonly property bool aberto: model.IsWindow === true || model.IsGroupParent === true
                    property real pulo: 0
                    width: win.casa * s
                    height: win.icone
                    // abre espaço durante o arrasto de outro ícone
                    transform: Translate { x: win.deslocamento(app.index); Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                    opacity: win.arrastando === app.index ? 0 : 1
                    Kirigami.Icon {
                        id: figura
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom; anchors.bottomMargin: app.pulo
                        // desenhado uma vez no tamanho máximo e reduzido com scale (GPU): mudar width
                        // fazia o Kirigami.Icon redesenhar o SVG a cada quadro da ampliação (engasgava)
                        width: win.icone * win.ampliacao; height: width
                        scale: app.s / win.ampliacao; transformOrigin: Item.Bottom
                        smooth: true
                        source: app.model.decoration
                        roundToIconSize: false
                        opacity: toque.pressed ? 0.75 : 1
                    }
                    // selo vermelho com o número (canto de cima à direita, como no Mac) e progresso
                    readonly property var selo: win.seloDe(app.model.LauncherUrlWithoutIcon)
                    Rectangle {
                        visible: (app.selo?.n ?? 0) > 0
                        anchors.right: figura.right; anchors.rightMargin: -2 * app.s
                        anchors.top: figura.top; anchors.topMargin: win.icone * win.ampliacao * (1 - app.s / win.ampliacao) - 3
                        height: 20; width: Math.max(20, tsel.implicitWidth + 10); radius: 10
                        color: "#ff3b30"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.15)
                        Text { id: tsel; anchors.centerIn: parent; text: (app.selo?.n ?? 0) > 99 ? "99+" : String(app.selo?.n ?? 0)
                               color: "white"; font.family: win.fonte; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
                    }
                    Rectangle {
                        visible: (app.selo?.p ?? -1) >= 0
                        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                        width: win.icone * app.s * 0.8; height: 6; radius: 3; color: Qt.rgba(0, 0, 0, 0.5)
                        Rectangle { height: parent.height; radius: 3; color: Tema.azul; width: parent.width * Math.max(0, Math.min(1, app.selo?.p ?? 0)) }
                    }
                    Rectangle {   // ponto de app aberto
                        visible: app.aberto
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom; anchors.topMargin: 3
                        width: 4; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.75)
                    }
                    // pulo enquanto abre (como o Dock do Mac): sobe 1/3 do ícone, cai, repete
                    SequentialAnimation {
                        id: pulando
                        loops: 3
                        NumberAnimation { target: app; property: "pulo"; to: win.icone * 0.33; duration: 260; easing.type: Easing.OutQuad }
                        NumberAnimation { target: app; property: "pulo"; to: 0; duration: 260; easing.type: Easing.InQuad }
                    }
                    readonly property bool iniciando: app.model.IsStartup === true
                    onIniciandoChanged: if (iniciando && !pulando.running) pulando.start()

                    HoverHandler { id: hoverApp; acceptedDevices: hover.acceptedDevices }
                    DragHandler {
                        id: arrasto
                        target: null
                        dragThreshold: 10
                        onActiveChanged: {
                            if (active) {
                                menu.fechar(); win.fator = 0
                                win.iconeArrasto = app.model.decoration
                                win.arrastando = app.index; win.alvoArrasto = app.index; win.removendo = false
                            } else if (win.arrastando === app.index) {
                                // estado limpo ANTES de mexer no modelo: remover destrói este ícone
                                const url = String(app.model.LauncherUrlWithoutIcon || "")
                                const de = app.index, para = win.alvoArrasto, tirar = win.removendo
                                win.arrastando = -1; win.alvoArrasto = -1; win.removendo = false
                                if (tirar && url) Qt.callLater(() => tarefas.requestRemoveLauncher(url))
                                else if (para !== de) Qt.callLater(() => win.reordenar(de, para))
                            }
                        }
                        onCentroidChanged: {
                            if (!active) return
                            win.pontoArrasto = centroid.scenePosition
                            const p = linha.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y)
                            win.alvoArrasto = Math.max(0, Math.min(win.nApps - 1, Math.floor(p.x / win.casa)))
                            win.removendo = p.y < -90      // bem acima do Dock: "Remover"
                        }
                    }
                    TapHandler {
                        id: toque
                        acceptedButtons: Qt.LeftButton
                        // segurar (mouse ou dedo) abre o menu, como no Dock do Mac; essencial na tela touch
                        longPressThreshold: 0.5
                        onLongPressed: menu.abrirApp(app)
                        onTapped: {
                            menu.fechar()
                            if (!app.aberto) pulando.start()
                            // app já na frente (Vorssaint "Dock clicks"): uma janela → minimiza;
                            // várias → passa para a próxima janela do app
                            if (app.model.IsActive === true) {
                                const n = (app.model.WinIdList || []).length
                                if (n > 1) win.rodar("qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut 'Walk Through Windows of Current Application'")
                                else win.janelaDoApp("minimizar", app)
                                return
                            }
                            tarefas.requestActivate(tarefas.makeModelIndex(app.index))
                        }
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: menu.abrirApp(app)
                    }
                    // posição do ícone para o efeito gênio ao minimizar
                    function publicar() {
                        const p = app.mapToGlobal(0, 0)
                        tarefas.requestPublishDelegateGeometry(tarefas.makeModelIndex(app.index), Qt.rect(p.x, p.y, app.width, app.height), app)
                    }
                    Timer { interval: 400; running: !win.expandido && app.aberto; repeat: false; onTriggered: app.publicar() }
                    readonly property bool emFoco: hoverApp.hovered
                    onEmFocoChanged: {
                        if (emFoco) { nome.mostrar(app, app.model.AppName || app.model.display); previa.pedir(app) }
                        else previa.sair()
                    }
                }
            }

            Item {   // divisória
                width: win.divisoria * win.escala(win.nApps); height: win.icone
                Rectangle { anchors.centerIn: parent; width: 1; height: win.icone * 0.72; color: Qt.rgba(1, 1, 1, 0.22) }
            }

            Item {   // pilha de Downloads
                id: downloads
                readonly property real s: win.escala(win.nApps + 1)
                width: win.casa * s; height: win.icone
                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                    width: win.icone * win.ampliacao; height: width; roundToIconSize: false
                    scale: downloads.s / win.ampliacao; transformOrigin: Item.Bottom; smooth: true
                    source: "folder-downloads"
                }
                HoverHandler { id: hoverDl; acceptedDevices: hover.acceptedDevices; onHoveredChanged: if (hovered) nome.mostrar(downloads, "Downloads") }
                TapHandler { longPressThreshold: 0.5; onLongPressed: menu.abrirDownloads(downloads); onTapped: { menu.fechar(); pilha.alternar(downloads) } }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: menu.abrirDownloads(downloads) }
            }

            Item {   // Lixo
                id: lixo
                readonly property real s: win.escala(win.nApps + 2)
                width: win.casa * s; height: win.icone
                Kirigami.Icon {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                    width: win.icone * win.ampliacao; height: width; roundToIconSize: false
                    scale: lixo.s / win.ampliacao * (soltar.containsDrag ? 1.12 : 1); transformOrigin: Item.Bottom; smooth: true
                    source: win.lixoCheio ? "user-trash-full" : "user-trash"
                }
                HoverHandler { id: hoverLx; acceptedDevices: hover.acceptedDevices; onHoveredChanged: if (hovered) nome.mostrar(lixo, "Lixo") }
                TapHandler { longPressThreshold: 0.5; onLongPressed: menu.abrirLixo(lixo); onTapped: { menu.fechar(); win.rodar("dolphin trash:/") } }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: menu.abrirLixo(lixo) }
                DropArea {   // arrastar arquivos para o Lixo
                    id: soltar
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onDropped: (drop) => {
                        for (const u of drop.urls) win.rodar("kioclient move " + win.citar(u.toString()) + " trash:/")
                        drop.accept(Qt.MoveAction)
                    }
                }
            }
        }

        // ícone arrastado (segue o dedo/mouse) e o aviso "Remover" quando sai do Dock
        Item {
            visible: win.arrastando >= 0
            x: win.pontoArrasto.x - win.icone / 2; y: win.pontoArrasto.y - win.icone / 2
            width: win.icone; height: win.icone
            Kirigami.Icon { anchors.fill: parent; source: win.iconeArrasto; roundToIconSize: false; opacity: win.removendo ? 0.6 : 1 }
            Rectangle {
                visible: win.removendo
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.top; anchors.bottomMargin: 6
                width: tr.implicitWidth + 20; height: 24; radius: 12; color: Qt.rgba(0.14, 0.14, 0.16, 0.92)
                Text { id: tr; anchors.centerIn: parent; text: "Remover"; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo }
            }
        }
        // durante o arrasto a janela inteira recebe o ponteiro (o ícone pode sair do Dock)
        AreaDeEntrada { anchors.fill: parent; visible: win.arrastando >= 0 }

        // ---- prévia das janelas (Vorssaint "Dock Preview"): miniaturas ao vivo do app sob o mouse ----
        Item {
            id: previa
            property Item alvo: null
            property bool aberta: false
            readonly property var ids: alvo && alvo.model ? (alvo.model.WinIdList || []) : []
            function pedir(item) { alvo = item; fechar.stop(); if (!aberta) abrir.restart() }
            function sair() { abrir.stop(); fechar.restart() }
            // o menu de clique direito substitui a prévia: aberta, ela aparecia por trás dele
            Connections { target: menu; function onAbertoChanged() { if (menu.aberto) { abrir.stop(); fechar.stop(); previa.aberta = false; previa.alvo = null } } }
            Timer { id: abrir; interval: 800; onTriggered: if (previa.ids.length && !menu.aberto && win.arrastando < 0) previa.aberta = true }
            Timer { id: fechar; interval: 350; onTriggered: if (!hprev.hovered) { previa.aberta = false; previa.alvo = null } }
            visible: aberta && ids.length > 0
            width: linhaPrev.width + 20; height: linhaPrev.height + 20
            x: alvo ? Math.max(8, Math.min(palco.width - width - 8, alvo.mapToItem(palco, alvo.width / 2, 0).x - width / 2)) : 0
            y: palco.height - win.fundoAltura - win.margemBaixo - height - 14
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            HoverHandler { id: hprev; onHoveredChanged: if (!hovered) previa.sair(); else fechar.stop() }
            AreaDeEntrada { anchors.fill: parent; visible: previa.visible }
            AreaDeVidro { anchors.fill: parent; raio: 16; contraste: true }
            Squircle { anchors.fill: parent; radius: 16; color: win.cartao; border.width: 1; border.color: Tema.contorno }
            Column {   // uma janela por linha
                id: linhaPrev
                x: 10; y: 10; spacing: 6
                // títulos das janelas do grupo (DelegateModel no nível dos filhos do app)
                DelegateModel {
                    id: filhos
                    model: tarefas
                    rootIndex: previa.alvo && previa.ids.length > 1 ? tarefas.makeModelIndex(previa.alvo.index) : tarefas.makeModelIndex(-1)
                    delegate: QtObject { required property var model; readonly property string titulo: model.display || "" }
                }
                Repeater {
                    model: previa.visible ? previa.ids : []
                    Item {
                        id: miniatura
                        required property string modelData
                        required property int index
                        // miniatura ao vivo só se o KWin autorizar a captura (zkde_screencast); senão, o título
                        readonly property bool aoVivo: pedido.nodeId > 0
                        readonly property string titulo: previa.ids.length > 1 ? (filhos.items.count > index ? filhos.items.get(index).model.display : "")
                                                                               : (previa.alvo ? previa.alvo.model.display : "")
                        width: aoVivo ? 200 : 260; height: aoVivo ? 130 : 44
                        // concêntrica: prévia de 16 com 10 de margem
                        Squircle { anchors.fill: parent; radius: 6; color: Qt.rgba(1, 1, 1, hmin.hovered ? 0.14 : 0.06) }
                        PipeWire.PipeWireSourceItem {
                            visible: miniatura.aoVivo
                            anchors.fill: parent; anchors.margins: 6
                            nodeId: pedido.nodeId
                            TaskManager.ScreencastingRequest { id: pedido; uuid: miniatura.modelData }
                        }
                        Kirigami.Icon {
                            visible: !miniatura.aoVivo
                            x: 10; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
                            source: previa.alvo ? previa.alvo.model.decoration : ""
                        }
                        Text {
                            visible: !miniatura.aoVivo
                            x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 42 - 34; elide: Text.ElideRight
                            text: miniatura.titulo; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo
                        }
                        HoverHandler { id: hmin }
                        TapHandler {
                            onTapped: {
                                const k = previa.alvo.index
                                tarefas.requestActivate(previa.ids.length > 1 ? tarefas.makeModelIndex(k, miniatura.index) : tarefas.makeModelIndex(k))
                                previa.aberta = false
                            }
                        }
                        Rectangle {   // fechar esta janela
                            visible: hmin.hovered
                            anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4
                            width: 22; height: 22; radius: 11; color: Qt.rgba(0.2, 0.2, 0.23, 0.95)
                            Icone { anchors.centerIn: parent; width: 10; height: 10; nome: "x"; peso: "bold"; cor: "white" }
                            TapHandler {
                                onTapped: {
                                    const k = previa.alvo.index
                                    tarefas.requestClose(previa.ids.length > 1 ? tarefas.makeModelIndex(k, miniatura.index) : tarefas.makeModelIndex(k))
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- nome em cápsula acima do ícone --------------------------------------------------------
        Rectangle {
            id: nome
            property Item alvo: null
            property string rotulo: ""
            function mostrar(item, texto) { alvo = item; rotulo = texto }
            readonly property bool visivel: alvo !== null && win.arrastando < 0 && !previa.visible && win.fator > 0.5 && (hover.hovered || win.testeExpandido) && !menu.aberto && !pilha.aberta
                                            && (hoverAlgum())
            function hoverAlgum() { return true }
            visible: opacity > 0
            opacity: visivel ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            height: 24; radius: 12; width: tn.implicitWidth + 22
            color: Qt.rgba(0.14, 0.14, 0.16, 0.92)
            border.width: 1; border.color: Tema.separador
            x: alvo ? alvo.mapToItem(palco, alvo.width / 2, 0).x - width / 2 : 0
            y: alvo ? alvo.mapToItem(palco, 0, 0).y + win.icone - win.icone * (alvo.s ?? 1) - height - 12 : 0
            Text { id: tn; anchors.centerIn: parent; text: nome.rotulo; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo }
        }

        // ---- menu de contexto (cartão escuro com seta para o ícone) ----------------------------------
        Item {
            id: menu
            property bool aberto: false
            property Item alvo: null
            property var linhas: []          // [{t, acao, sep, sub, marcado, desativado}]
            property var sublinhas: []
            property int subIndice: -1
            // cresce até caber o item mais longo, com limite; depois corta com reticências, como no Mac
            property real larguraMenu: 250
            property real larguraSub: 230
            TextMetrics { id: medidorTexto; font.family: win.fonte; font.pixelSize: Tema.corpo }
            TextMetrics { id: medidorRotulo; font.family: win.fonte; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold }
            function medir(ls, minimo, maximo) {
                let m = 0
                for (const l of ls) {
                    if (l.sep) continue
                    if (l.rotulo) { medidorRotulo.text = l.rotulo; m = Math.max(m, medidorRotulo.advanceWidth + 30) }
                    else { medidorTexto.text = l.t; m = Math.max(m, medidorTexto.advanceWidth + (l.sub ? 60 : 46)) }
                }
                return Math.max(minimo, Math.min(maximo, Math.ceil(m)))
            }
            onLinhasChanged: larguraMenu = medir(linhas, 250, 380)
            onSublinhasChanged: larguraSub = medir(sublinhas, 230, 340)
            property var acoesDoApp: []
            property var app: null
            onAcoesDoAppChanged: if (aberto && app) montarApp()

            function fechar() { aberto = false; subIndice = -1; win.fator = hover.hovered ? 1 : 0 }
            function abrirEm(item, ls) {
                pilha.aberta = false
                alvo = item; linhas = ls; subIndice = -1; aberto = true; win.fator = 0
                win.requestActivate(); foco.forceActiveFocus()
            }
            function abrirApp(appItem) {
                app = appItem; acoesDoApp = []
                const url = String(appItem.model.LauncherUrlWithoutIcon || "")
                if (url) exec.connectSource("python3 '" + win.ajudante + "' acoes " + win.citar(win.arquivoDesktop(url)) + " #" + Date.now())
                montarApp(); abrirEm(appItem, linhas)
            }
            // o índice do app pode mudar entre abrir o menu e clicar (o app acabou de abrir, outro fechou):
            // na hora da ação, procura de novo pelo endereço do lançador
            function indice(url, reserva) {
                for (let i = 0; i < linha.children.length; i++) {
                    const c = linha.children[i]
                    if (c.model && String(c.model.LauncherUrlWithoutIcon || "") === url) return tarefas.makeModelIndex(c.index)
                }
                return tarefas.makeModelIndex(reserva)
            }
            // fechar/ocultar todas as janelas do app pelo KWin (dock.py janela)
            function janelas(acao, url, k) {
                const c = linha.children.find(c => c.model && String(c.model.LauncherUrlWithoutIcon || "") === url)
                const ids = (c ? c.model.WinIdList : null) || []
                if (ids.length) win.rodar("python3 '" + win.ajudante + "' janela " + acao + " " + ids.map(i => win.citar(i)).join(" "))
            }
            function montarApp() {
                const m = app.model, url = String(m.LauncherUrlWithoutIcon || ""), arq = win.arquivoDesktop(url)
                const k = app.index
                const fixo = tarefas.launcherPosition(url) >= 0
                const aberto = app.aberto
                const ls = []
                if (String(m.AppId) === "org.kde.dolphin") {
                    // como o Finder: nova janela, pastas favoritas
                    ls.push({ t: "Nova Janela do Dolphin", acao: () => win.rodar("dolphin --new-window") })
                    ls.push({ t: "Buscar…", acao: () => win.rodar("dolphin --new-window --split ~") })
                    ls.push({ sep: true })
                    for (const p of [["Pasta Pessoal", "~"], ["Mesa", "~/Desktop"], ["Documentos", "~/Documents"], ["Downloads", "~/Downloads"], ["Imagens", "~/Pictures"], ["Projetos", "~/Documents/Projetos"]])
                        ls.push({ t: p[0], acao: () => win.rodar("dolphin --new-window " + p[1]) })
                    ls.push({ sep: true })
                } else {
                    for (const a of acoesDoApp) ls.push({ t: a.nome, acao: () => win.rodar("python3 '" + win.ajudante + "' rodar " + win.citar(arq) + " " + win.citar(a.id)) })
                    if (acoesDoApp.length) ls.push({ sep: true })
                }
                ls.push({ t: "Opções", sub: [
                    { t: "Manter no Dock", marcado: fixo, acao: () => fixo ? tarefas.requestRemoveLauncher(url) : tarefas.requestAddLauncher(url) },
                    { t: "Abrir ao Iniciar Sessão", marcado: false, acao: () => win.rodar("python3 '" + win.ajudante + "' autostart " + win.citar(arq)) },
                    { sep: true },
                    { t: "Mostrar no Dolphin", acao: () => win.rodar("python3 '" + win.ajudante + "' mostrar " + win.citar(arq)) } ] })
                ls.push({ sep: true })
                if (aberto) {
                    ls.push({ t: "Mostrar Todas as Janelas", acao: () => win.rodar("qdbus6 org.kde.KWin /org/kde/KWin/Effect/WindowView1 org.kde.KWin.Effect.WindowView1.activate " + win.citar((m.WinIdList || []).join(","))) })
                    ls.push({ t: "Ocultar", acao: () => janelas("minimizar", url, k) })
                    ls.push({ t: "Encerrar", acao: () => janelas("fechar", url, k) })
                } else {
                    ls.push({ t: "Abrir", acao: () => tarefas.requestActivate(indice(url, k)) })
                }
                linhas = ls
            }
            function abrirLixo(item) {
                app = null
                abrirEm(item, [
                    { t: "Abrir", acao: () => win.rodar("dolphin trash:/") },
                    { sep: true },
                    { t: "Esvaziar Lixo", desativado: !win.lixoCheio, acao: () => confirmar.abrir() } ])
            }
            function abrirDownloads(item) {
                app = null
                abrirEm(item, [
                    { rotulo: "Visualizar conteúdo como" },
                    { t: "Leque", marcado: ajustes.downloadsComo === "leque", acao: () => ajustes.downloadsComo = "leque" },
                    { t: "Grade", marcado: ajustes.downloadsComo === "grade", acao: () => ajustes.downloadsComo = "grade" },
                    { sep: true },
                    { t: "Abrir “Downloads”", acao: () => win.rodar("dolphin --new-window ~/Downloads") } ])
            }

            visible: opacity > 0
            opacity: aberto ? 1 : 0
            scale: aberto ? 1 : 0.94
            transformOrigin: Item.Bottom
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            width: larguraMenu
            height: cartaoMenu.height + fundoMenu.alturaSeta
            x: alvo ? Math.max(8, Math.min(palco.width - width - 8, alvo.mapToItem(palco, alvo.width / 2, 0).x - width / 2)) : 0
            // a ponta da seta para 5 px acima do fundo do Dock
            y: alvo ? alvo.mapToItem(palco, 0, 0).y - height - 12 : 0
            // centro da seta: o do ícone, sem invadir os cantos (menu empurrado pela beirada da tela)
            readonly property real seta: alvo ? Math.max(34, Math.min(width - 34, alvo.mapToItem(palco, alvo.width / 2, 0).x - x)) : width / 2

            AreaDeEntrada { anchors.fill: parent; visible: menu.aberto }
            FocusScope {
                id: foco
                anchors.fill: parent
                Keys.onEscapePressed: menu.fechar()
            }
            Item {
                id: cartaoMenu
                width: parent.width
                height: colMenu.height + 10
                AreaDeVidro { anchors.fill: parent; raio: 12; seta: menu.seta; contraste: true }
                Squircle { id: fundoMenu; anchors.fill: parent; radius: 12; seta: menu.seta; color: win.cartao; border.width: 1; border.color: Tema.contorno }
                Column {
                    id: colMenu
                    x: 5; y: 5; width: parent.width - 10
                    Repeater {
                        model: menu.linhas
                        delegate: Loader {
                            required property var modelData
                            required property int index
                            width: colMenu.width
                            height: modelData.sep ? 11 : modelData.rotulo ? 22 : 24
                            sourceComponent: modelData.sep ? cSep : modelData.rotulo ? cRotulo : cLinha
                            property var dados: modelData
                            property int indice: index
                        }
                    }
                }
            }

            // submenu (Opções ›) abre do lado
            Item {
                id: sub
                visible: menu.subIndice >= 0
                width: menu.larguraSub
                height: colSub.height + 10
                x: menu.x + menu.width + 4 + width > palco.width ? -width - 4 : menu.width + 4
                y: Math.max(0, (menu.subY ?? 0) - 5)
                AreaDeEntrada { anchors.fill: parent }
                AreaDeVidro { anchors.fill: parent; raio: 12; contraste: true }
                Squircle { anchors.fill: parent; radius: 12; color: win.cartao; border.width: 1; border.color: Tema.contorno }
                Column {
                    id: colSub
                    x: 5; y: 5; width: parent.width - 10
                    Repeater {
                        model: menu.sublinhas
                        delegate: Loader {
                            required property var modelData
                            width: colSub.width
                            height: modelData.sep ? 11 : 24
                            sourceComponent: modelData.sep ? cSep : cLinha
                            property var dados: modelData
                            property int indice: -1
                        }
                    }
                }
            }
            property real subY: 0
        }
        Component {
            id: cSep
            Item { Rectangle { anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Tema.realceMedio } }
        }
        Component {
            id: cRotulo
            Item { Text { x: 10; width: parent.width - 20; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: dados.rotulo; color: win.texto2; font.family: win.fonte; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold } }
        }
        Component {
            id: cLinha
            Squircle {
                id: ln
                radius: 7   // concêntrica: menu de 12 com 5 de margem
                readonly property bool ativa: !dados.desativado
                color: (hl.hovered && ativa) || (dados.sub && menu.subIndice === indice) ? Tema.azulSelecao : "transparent"
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: dados.marcado === true; text: "✓"; color: win.texto; font.pixelSize: Tema.chamada }
                Text {
                    x: 24; width: ln.width - 24 - (dados.sub ? 26 : 12); elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: dados.t; color: ln.ativa ? win.texto : win.texto2
                    font.family: win.fonte; font.pixelSize: Tema.corpo
                }
                Icone { visible: !!dados.sub; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; nome: "caret-right"; peso: "bold"; cor: win.texto2 }
                HoverHandler {
                    id: hl
                    onHoveredChanged: if (hovered && indice >= 0) {
                        if (dados.sub) { menu.sublinhas = dados.sub; menu.subY = ln.mapToItem(menu, 0, 0).y; menu.subIndice = indice }
                        else menu.subIndice = -1
                    }
                }
                TapHandler {
                    enabled: ln.ativa
                    onTapped: {
                        if (dados.sub) { menu.sublinhas = dados.sub; menu.subY = ln.mapToItem(menu, 0, 0).y; menu.subIndice = indice; return }
                        const f = dados.acao; menu.fechar(); if (f) f()
                    }
                }
            }
        }

        // ---- confirmação de Esvaziar Lixo (como o Mac) --------------------------------------------------
        Item {
            id: confirmar
            property bool aberta: false
            function abrir() { aberta = true; win.requestActivate() }
            visible: aberta
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - win.fundoAltura - win.margemBaixo - height - 24
            width: 300; height: colConf.height + 32
            AreaDeEntrada { anchors.fill: parent }
            AreaDeVidro { anchors.fill: parent; raio: 20; contraste: true }
            Squircle { anchors.fill: parent; radius: 20; color: win.cartao; border.width: 1; border.color: Tema.contorno }
            Column {
                id: colConf
                x: 16; y: 16; width: parent.width - 32; spacing: 10
                Icone { anchors.horizontalCenter: parent.horizontalCenter; width: 40; height: 40; nome: "trash"; cor: win.texto }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: "Tem certeza de que deseja apagar permanentemente os itens do Lixo?"; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: "Não é possível desfazer esta ação."; color: win.texto2; font.family: win.fonte; font.pixelSize: Tema.subtitulo }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                    Repeater {
                        model: [{ t: "Cancelar", ok: false }, { t: "Esvaziar Lixo", ok: true }]
                        Rectangle {
                            required property var modelData
                            width: 128; height: 30; radius: 15
                            color: modelData.ok ? Tema.azulSelecao : Qt.rgba(1, 1, 1, hb.hovered ? 0.18 : 0.12)
                            Text { anchors.centerIn: parent; text: modelData.t; color: "white"; font.family: win.fonte; font.pixelSize: Tema.corpo }
                            HoverHandler { id: hb }
                            TapHandler { onTapped: { confirmar.aberta = false; if (modelData.ok) win.rodar("ktrash6 --empty") } }
                        }
                    }
                }
            }
        }

        // ---- pilha de Downloads: leque ou grade -------------------------------------------------------------
        Item {
            id: pilha
            property bool aberta: false
            property Item alvo: null
            // leque só com itens; pasta vazia (ou modo grade) abre o cartão, com "Nenhum item"
            readonly property bool comoLeque: ajustes.downloadsComo === "leque" && win.downloadsItens.length > 0
            function alternar(item) {
                if (aberta) { aberta = false; return }
                alvo = item; aberta = true; win.fator = 0
                exec.connectSource("python3 '" + win.ajudante + "' downloads #" + Date.now())
            }
            anchors.fill: parent
            visible: aberta
            TapHandler { onTapped: pilha.aberta = false }
            AreaDeEntrada { anchors.fill: parent }   // aberta, tocar em qualquer lugar da faixa fecha

            // leque (provisório: medidas de um print antigo, falta conferir no macOS 27): sobe em curva suave a partir do
            // ícone clicado, o item mais novo perto do Dock, o nome à esquerda girando junto; no topo, abrir a pasta
            Repeater {
                model: pilha.comoLeque ? win.downloadsItens.slice(0, 8).concat([{ abrirPasta: true, nome: "Abrir no Dolphin" }]) : []
                delegate: Item {
                    id: folha
                    required property var modelData
                    required property int index
                    readonly property real base: pilha.alvo ? pilha.alvo.mapToItem(pilha, pilha.alvo.width / 2, 0).x : 0
                    readonly property bool sobre: hfolha.hovered
                    function abrir() {
                        pilha.aberta = false
                        win.rodar(modelData.abrirPasta ? "dolphin --new-window ~/Downloads" : "xdg-open " + win.citar(modelData.url))
                    }
                    width: 60; height: 60
                    x: Math.round(base - 30 + 0.94 * index * index * (pilha.aberta ? 1 : 0))
                    y: pilha.height - win.fundoAltura - win.margemBaixo - 20 - 60 - index * 65 * (pilha.aberta ? 1 : 0)
                    rotation: 1.5 + index * 1.2
                    Behavior on y { NumberAnimation { duration: 260 + index * 18; easing.type: Easing.OutCubic } }
                    Image { anchors.fill: parent; visible: !!modelData.imagem; source: modelData.imagem ? modelData.url : ""; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(120, 120); asynchronous: true }
                    Kirigami.Icon { anchors.fill: parent; visible: !modelData.imagem && !modelData.abrirPasta; source: modelData.icone ?? ""; fallback: "text-x-generic" }
                    Rectangle {   // abrir a pasta: círculo escuro com a seta
                        visible: !!modelData.abrirPasta
                        anchors.fill: parent; anchors.margins: 1; radius: width / 2; antialiasing: true
                        color: folha.sobre ? Tema.azulSelecao : Qt.rgba(0.13, 0.15, 0.18, 0.92); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
                        Icone { anchors.centerIn: parent; width: 30; height: 30; nome: "arrow-bend-up-right"; peso: "bold"; cor: Tema.rotulo }
                    }
                    Rectangle {
                        anchors.right: parent.left; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter
                        height: 30; radius: 7; width: Math.min(280, tl.implicitWidth + 26)
                        color: folha.sobre ? Tema.azulSelecao : Qt.rgba(0.13, 0.15, 0.18, 0.9)
                        border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.6)
                        // gira com o leque: desenhado em dobro para o texto continuar legível
                        antialiasing: true
                        layer.enabled: true; layer.smooth: true; layer.mipmap: true
                        layer.textureSize: Qt.size(width * 2, height * 2)
                        Text { id: tl; anchors.centerIn: parent; width: Math.min(254, implicitWidth); elide: Text.ElideMiddle; text: folha.modelData.nome; color: Tema.texto; font.family: win.fonte; font.pixelSize: 14 }
                    }
                    HoverHandler { id: hfolha }
                    TapHandler { onTapped: folha.abrir() }
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
                    Drag.proposedAction: Qt.CopyAction
                    DragHandler { target: null; dragThreshold: 8; onActiveChanged: if (active && !folha.modelData.abrirPasta) win.arrastarArquivo(folha, folha.modelData.uri) }
                }
            }
            // grade
            Item {
                visible: !pilha.comoLeque
                width: 4 * 96 + 24
                height: (win.downloadsItens.length ? Math.min(3, Math.ceil(win.downloadsItens.length / 4)) * 104 : 60) + 54 + 34
                AreaDeEntrada { anchors.fill: parent }
                x: pilha.alvo ? Math.max(8, Math.min(pilha.width - width - 8, pilha.alvo.mapToItem(pilha, pilha.alvo.width / 2, 0).x - width / 2)) : 0
                y: pilha.height - win.fundoAltura - win.margemBaixo - height - 12
                AreaDeVidro { anchors.fill: parent; raio: 20; contraste: true }
                Squircle { anchors.fill: parent; radius: 20; color: win.cartao; border.width: 1; border.color: Tema.contorno }
                Text { x: 16; y: 14; text: "Downloads"; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold }
                Text {
                    visible: win.downloadsItens.length === 0
                    x: 0; y: 40; width: parent.width; height: 60
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: "Nenhum item"; color: win.texto2; font.family: win.fonte; font.pixelSize: Tema.corpo
                }
                // rodapé como o do Mac ("Abrir no Finder")
                Squircle {
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 8; x: 8; width: parent.width - 16; height: 26; radius: 12   // concêntrico: pilha de 20 com 8 de margem
                    color: habrir.hovered ? Tema.realce : "transparent"
                    Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "Abrir no Dolphin"; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.corpo }
                    HoverHandler { id: habrir }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { pilha.aberta = false; win.rodar("dolphin --new-window ~/Downloads") } }
                }
                Grid {
                    x: 12; y: 40; columns: 4
                    Repeater {
                        model: win.downloadsItens.slice(0, 12)
                        delegate: Item {
                            id: itemGrade
                            required property var modelData
                            width: 96; height: 104
                            Drag.dragType: Drag.Automatic
                            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
                            Drag.proposedAction: Qt.CopyAction
                            DragHandler { target: null; dragThreshold: 8; onActiveChanged: if (active) win.arrastarArquivo(itemGrade, itemGrade.modelData.uri) }
                            Image { x: 24; y: 6; width: 48; height: 48; visible: modelData.imagem; source: modelData.imagem ? modelData.url : ""; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(96, 96) }
                            Kirigami.Icon { x: 24; y: 6; width: 48; height: 48; visible: !modelData.imagem; source: modelData.icone; fallback: "text-x-generic" }
                            Text { x: 4; y: 60; width: 88; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; maximumLineCount: 2; wrapMode: Text.Wrap; text: modelData.nome; color: win.texto; font.family: win.fonte; font.pixelSize: Tema.subtitulo }
                            TapHandler { onTapped: { pilha.aberta = false; win.rodar("xdg-open " + win.citar(modelData.url)) } }
                        }
                    }
                }
            }
        }
    }

    // ---- arrastar um arquivo da pilha para outro app (#1) --------------------------------------------
    // como no Mac, o item da pilha é um arquivo de verdade: arrastar leva para o navegador, o Dolphin, a
    // Mesa... A pilha fecha ao começar (senão a faixa dela, por cima das janelas, seria o destino) e o
    // arrasto segue com a imagem do item.
    function arrastarArquivo(item, uri) {
        if (!uri) return
        item.grabToImage(r => {
            pilha.aberta = false
            item.Drag.imageSource = r.url
            item.Drag.hotSpot = Qt.point(item.width / 2, item.height / 2)
            item.Drag.mimeData = { "text/uri-list": uri + "\r\n", "text/plain": decodeURIComponent(uri.replace("file://", "")) }
            item.Drag.active = true          // o Qt segura aqui até soltar (e volta a false sozinho)
        })
    }

    // clique fora (a janela perde o foco) fecha menus e pilha
    onActiveChanged: if (!active) { menu.fechar(); pilha.aberta = false; confirmar.aberta = false }
}
