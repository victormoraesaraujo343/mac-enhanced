// Ilha: a "Dynamic Island" do Vorssaint (app de Mac, GPL) recriada do zero em QML para o KDE Plasma
// (Wayland). Medidas, estados e tempos seguem o código do Vorssaint (Services/Notch/NotchSupport.swift,
// NotchService.swift, UI/Notch/*). O notebook não tem notch: é o notch "simulado" do Vorssaint,
// pendurado no centro da barra de cima, com as orelhas côncavas que se fundem na barra.
//
// Rodar: qml6 ilha.qml   (o serviço ilha.service faz isso no login)
// Testar: qml6 ilha.qml -- --secao=musica|prateleira|timer|agentes|secoes
import QtQuick
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Effects
import QtCore
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Window {
    id: win
    // --perf: registra o intervalo entre quadros (ms) para medir a fluidez (20-testes/fluidez.py)
    readonly property bool perf: Qt.application.arguments.indexOf("--perf") >= 0
    property real ultimoQuadro: 0
    onFrameSwapped: if (perf) { const t = Date.now(); if (ultimoQuadro) console.warn("quadro", (t - ultimoQuadro).toFixed(1)); ultimoQuadro = t }

    // ---- geometria (NotchSupport.swift) --------------------------------------------------------
    readonly property real barra: 28                                   // altura da barra de menus
    readonly property real camera: Math.round(180 * barra / 32)        // notch simulado: 180·h/32
    function ombro(h) { return Math.min(14, h * 0.19) }                // orelha côncava
    function raio(h) { return Math.min(28, h * 0.34) }                 // canto de baixo
    readonly property real asa: 56                                     // asas da música (notch simulado)
    readonly property real gutter: 72                                  // espaço dos botões redondos

    // ---- estado --------------------------------------------------------------------------------
    readonly property var player: mpris.currentPlayer
    readonly property bool tocando: player !== null && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool temMusica: player !== null && (player.track ?? "") !== ""
    readonly property bool timerAtivo: timer.restante > 0

    property bool aberta: false
    property bool porHover: false          // aberta pelo mouse: fecha quando ele sai
    property bool arrastando: false
    property string secao: "musica"
    readonly property string secaoMostrada: arrastando ? "prateleira" : secao

    // aviso temporário (NotchEvent): { texto, cor, ate }
    property var aviso: null
    function avisar(texto, cor, ms, prioridade) {
        if (aviso && aviso.prioridade > prioridade && Date.now() < aviso.ate) return
        aviso = { texto: texto, cor: cor, prioridade: prioridade, ate: Date.now() + ms }
        fimAviso.interval = ms; fimAviso.restart()
    }
    Timer { id: fimAviso; onTriggered: win.aviso = null }

    // atividade compacta que está aparecendo (fechada)
    readonly property string atividade: aviso ? "aviso" : timerAtivo ? "timer" : baixando ? "download" : tocando ? "musica"
                                      : agenteTrabalhando ? "agente" : ""

    // ---- tamanhos --------------------------------------------------------------------------------
    readonly property real largCompacta: atividade === "" ? camera
                                       : atividade === "aviso" ? Math.min(camera + 2 * Math.max(56, textoAviso.implicitWidth / 2 + 24), camera + 2 * 120)
                                       : camera + 2 * asa
    // páginas: largura natural (música/timer 344) ou 560; altura = 36 + 12 + conteúdo + 16
    readonly property var paginas: ({
        musica:     { w: 344, h: verLetras ? 146 + 126 : 146 },
        timer:      { w: 344, h: 170 },
        prateleira: { w: 504, h: 150 },
        agentes:    { w: 504, h: 170 },
        secoes:     { w: 504, h: 186 },
        notas:      { w: 504, h: 186 },
        downloads:  { w: 504, h: 150 },
        sistema:    { w: 504, h: 150 } })
    readonly property real largAberta: paginas[secaoMostrada].w + 56
    readonly property real altAberta: 36 + 12 + paginas[secaoMostrada].h + 16
    readonly property real alvoW: (aberta || arrastando) ? largAberta + 2 * ombro(altAberta) : largCompacta + 2 * ombro(barra)
    readonly property real alvoH: (aberta || arrastando) ? altAberta : barra

    // largura/altura animadas em molas separadas (crescer com um pouco de rebote, encolher seco)
    property real ilhaW: alvoW
    property real ilhaH: alvoH
    onAlvoWChanged: { animW.stop(); const cresce = alvoW > ilhaW
        animW.duration = cresce ? 440 : 300; animW.easing.type = cresce ? Easing.OutBack : Easing.OutCubic
        animW.easing.overshoot = 0.9; animW.to = alvoW; animW.start() }
    onAlvoHChanged: { animH.stop(); const cresce = alvoH > ilhaH
        animH.duration = cresce ? 380 : 260; animH.easing.type = cresce ? Easing.OutBack : Easing.OutCubic
        animH.easing.overshoot = 0.8; animH.to = alvoH; animH.start() }
    NumberAnimation { id: animW; target: win; property: "ilhaW" }
    NumberAnimation { id: animH; target: win; property: "ilhaH" }

    // Janela de tamanho FIXO (a maior página + a calha dos botões). Antes ela acompanhava a ilha e
    // era redimensionada a cada quadro do fechamento: engasgava (14% de quadros perdidos). Quem
    // define onde o clique pega são as AreaDeEntrada (a forma da ilha e os botões redondos).
    readonly property bool comBotoes: aberta && !arrastando
    readonly property real altMax: 36 + 12 + (146 + 126) + 16   // a maior página: música com letra
    readonly property real largMax: 504 + 56 + 2 * ombro(altMax)
    width: Math.ceil(largMax) + 2 * gutter
    height: Math.ceil(altMax) + gutter
    color: "transparent"
    flags: Qt.FramelessWindowHint
    visible: true
    title: "Ilha"

    LayerShell.Window.scope: "ilha"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    LayerShell.Window.activateOnShow: false

    // aberta por clique: fecha ao clicar fora (a janela perde o foco) ou com Esc
    onActiveChanged: if (!active && aberta && !porHover) fechar()
    Shortcut { sequence: "Escape"; onActivated: win.fechar() }

    Mpris.Mpris2Model { id: mpris }

    // tom da capa: média da imagem; descartado se escuro/sem cor, senão esticado (NotchMusicSupport)
    Kirigami.ImageColors { id: cores; source: win.player?.artUrl ?? "" }
    readonly property color tom: {
        const c = cores.average
        if (!c || c.a === 0) return "white"
        const mx = Math.max(c.r, c.g, c.b), mn = Math.min(c.r, c.g, c.b)
        if (mx <= 0.05 || (mx - mn) / mx < 0.12) return "white"
        const f = v => (v - mn) / (mx - mn) * 0.86 + 0.06
        return Qt.rgba(f(c.r), f(c.g), f(c.b), 1)
    }

    Settings {
        id: ajustes; category: "Ilha"; property string prateleiraJson: "[]"
        property bool mostrarLetras: false
        property bool letrasOnline: false      // consentimento: as letras vêm do LRCLIB (internet)
    }

    // ---- letras (NotchLyricsService do Vorssaint): LRCLIB, sincronizadas com a posição ----------
    readonly property bool verLetras: ajustes.mostrarLetras && temMusica
    readonly property string chaveMusica: temMusica ? (player.artist + "\n" + player.track) : ""
    property var letra: ({ estado: "", linhas: [] })      // "", carregando, ok, nada
    property string letraDe: ""
    readonly property string scriptLetras: Qt.resolvedUrl("letras.py").toString().replace("file://", "")
    function citar(s) { return "'" + String(s ?? "").replace(/'/g, "'\\''") + "'" }
    // --teste-letras: letra de exemplo local, sem internet e sem gravar o consentimento
    readonly property bool testeLetras: Qt.application.arguments.indexOf("--teste-letras") >= 0
    readonly property bool letrasLiberadas: ajustes.letrasOnline || testeLetras
    function buscarLetra() {
        if (testeLetras) { letra = { estado: "ok", sincronizada: true, linhas: Array.from({ length: 40 }, (_, i) => ({ t: i * 3, x: "Linha de teste número " + (i + 1) })) }; return }
        if (!verLetras || !ajustes.letrasOnline || letraDe === chaveMusica) return
        letraDe = chaveMusica; letra = { estado: "carregando", linhas: [] }
        execLetras.connectSource("python3 '" + scriptLetras + "' " + citar(player.artist) + " " + citar(player.track) + " "
                                 + citar(player.album) + " " + Math.round((player.length ?? 0) / 1e6) + " #" + Date.now())
    }
    onChaveMusicaChanged: buscarLetra()
    onVerLetrasChanged: { buscarLetra(); sincronizarPosicao() }
    onAbertaChanged: sincronizarPosicao()
    function sincronizarPosicao() { if (player) { player.updatePosition(); posBase = player.position / 1e6; tBase = Date.now(); agora = tBase } }
    P5S.DataSource {
        id: execLetras
        engine: "executable"
        onNewData: (fonte, dados) => {
            try { const d = JSON.parse(dados["stdout"]); if (win.letraDe === win.chaveMusica) win.letra = d } catch (e) { win.letra = { estado: "nada", linhas: [] } }
            disconnectSource(fonte)
        }
    }
    // posição contínua entre as leituras do MPRIS (a cada 1 s): relógio local, 5 vezes por segundo
    property real posBase: 0
    property real tBase: 0
    property real agora: 0
    Connections { target: win.player; ignoreUnknownSignals: true; function onPositionChanged() { win.posBase = win.player.position / 1e6; win.tBase = Date.now() } }
    Timer { interval: 200; repeat: true; running: win.verLetras && win.aberta; onTriggered: { win.agora = Date.now(); if (win.tocando && Date.now() - win.tBase > 1000) win.player.updatePosition() } }
    readonly property real posLetra: posBase + (tocando ? Math.max(0, agora - tBase) / 1000 : 0)
    ListModel { id: prateleira }
    Component.onCompleted: {
        for (const arg of Qt.application.arguments)
            if (arg.startsWith("--secao=")) { const s = arg.slice(8); abrir(false); secao = s }
        try { JSON.parse(ajustes.prateleiraJson).forEach(u => prateleira.append({ url: u })) } catch (e) {}
    }
    function salvarPrateleira() {
        const l = []
        for (let i = 0; i < prateleira.count; ++i) l.push(prateleira.get(i).url)
        ajustes.prateleiraJson = JSON.stringify(l)
    }

    // ---- abrir / fechar (NotchService.swift) ----------------------------------------------------
    function abrir(hover) {
        if (!aberta) {
            // abre na página da atividade que está aparecendo; senão, na última usada
            if (atividade === "musica" || (atividade === "aviso" && aviso.secao === "musica")) secao = "musica"
            else if (atividade === "timer") secao = "timer"
            else if (atividade === "download" || (atividade === "aviso" && aviso.secao === "downloads")) secao = "downloads"
            else if (atividade === "agente" || (atividade === "aviso" && aviso.secao === "agentes")) secao = "agentes"
            else if (secao === "secoes") secao = temMusica ? "musica" : "secoes"
            porHover = hover
            revelar.restart()
        } else if (!hover) porHover = false
        aberta = true
        if (!hover) win.requestActivate()
    }
    function fechar() { aberta = false; porHover = false }
    Timer { id: atrasoHover; interval: 250; onTriggered: win.abrir(true) }            // notchHoverDelay
    Timer { id: atrasoFechar; interval: 180; onTriggered: if (win.porHover) win.fechar() }  // notchCloseDelay

    // ---- agentes (Claude Code e Codex), lidos dos logs locais por agentes.py ---------------------
    property var agentes: ({})
    readonly property bool agenteTrabalhando: (agentes.claude?.estado === "trabalhando") || (agentes.codex?.estado === "trabalhando")
    property var inicioTrabalho: ({})
    readonly property string scriptAgentes: Qt.resolvedUrl("agentes.py").toString().replace("file://", "")
    P5S.DataSource {
        engine: "executable"
        interval: 5000
        connectedSources: ["python3 '" + win.scriptAgentes + "'"]
        onNewData: (fonte, dados) => { try { win.atualizarAgentes(JSON.parse(dados["stdout"])) } catch (e) {} }
    }
    // limites do Claude (sessão de 5 h e semana) pelo próprio Claude Code (limites.py), a cada 5 min
    // --teste-limites: valores de exemplo (o notebook ainda não tem login no Claude Code)
    property var limitesClaude: Qt.application.arguments.indexOf("--teste-limites") >= 0
                                ? [{ rotulo: "5 h", usado: 37, reset: "03:40" }, { rotulo: "semana", usado: 82, reset: "qua" }] : []
    readonly property string scriptLimites: Qt.resolvedUrl("limites.py").toString().replace("file://", "")
    P5S.DataSource {
        engine: "executable"
        interval: 300000
        connectedSources: ["python3 '" + win.scriptLimites + "'"]
        onNewData: (fonte, dados) => {
            try {
                const d = JSON.parse(dados["stdout"])
                if (!d.ok) { if (Qt.application.arguments.indexOf("--teste-limites") < 0) win.limitesClaude = []; return }
                win.limitesClaude = d.janelas.filter(j => j.id === "five_hour" || j.id === "seven_day").map(j => {
                    const r = j.reinicia ? new Date(j.reinicia) : null
                    const volta = !r ? "" : j.id === "five_hour" ? Qt.locale().toString(r, "HH:mm")
                                : Qt.locale().toString(r, "ddd").replace(/\.$/, "")
                    return { rotulo: j.id === "five_hour" ? "5 h" : "semana", usado: j.uso, reset: volta }
                })
            } catch (e) {}
        }
    }
    readonly property var tintas: ({ claude: Qt.rgba(0.85, 0.47, 0.34, 1), codex: Qt.rgba(0.49, 0.60, 1.0, 1) })
    function atualizarAgentes(novo) {
        for (const nome of ["claude", "codex"]) {
            const antes = agentes[nome]?.estado, agora = novo[nome]?.estado
            if (agora === "trabalhando" && antes !== "trabalhando") inicioTrabalho[nome] = Date.now()
            if (antes === "trabalhando" && agora === "parado" && Date.now() - (inicioTrabalho[nome] ?? Date.now()) > 60000) {
                avisar((nome === "claude" ? "Claude" : "Codex") + " terminou" + (novo[nome].projeto ? " · " + novo[nome].projeto : ""),
                       tintas[nome], 5000, 1)
                aviso.secao = "agentes"
            }
        }
        agentes = novo
    }
    function milhares(n) { return n >= 1e6 ? (n / 1e6).toFixed(1) + " mi" : n >= 1e3 ? Math.round(n / 1e3) + " mil" : String(n ?? 0) }

    // troca de música: mostra o título por 3 s
    Connections {
        target: win.player
        ignoreUnknownSignals: true
        function onTrackChanged() {
            if (win.tocando && !win.aberta && win.player.track) {
                win.avisar(win.player.track, win.tom, 3000, 0); win.aviso.secao = "musica"
            }
        }
    }

    // ---- sistema (monitor do Vorssaint): lê a cada 1,5 s só com a página aberta ------------------
    property var sis: ({})
    property var sisAnterior: null
    property var sisTaxas: ({ cpu: 0, rx: 0, tx: 0 })
    readonly property string scriptSistema: Qt.resolvedUrl("sistema.py").toString().replace("file://", "")
    P5S.DataSource {
        engine: "executable"
        interval: 1500
        connectedSources: win.aberta && win.secao === "sistema" ? ["python3 '" + win.scriptSistema + "'"] : []
        onNewData: (fonte, dados) => {
            try {
                const d = JSON.parse(dados["stdout"]), a = win.sisAnterior
                if (a) {
                    const dt = 1.5, total = d.cpu_total - a.cpu_total
                    win.sisTaxas = { cpu: total > 0 ? Math.round(100 * (1 - (d.cpu_ocioso - a.cpu_ocioso) / total)) : 0,
                                     rx: Math.max(0, (d.rx - a.rx) / dt), tx: Math.max(0, (d.tx - a.tx) / dt) }
                }
                win.sisAnterior = d; win.sis = d
            } catch (e) {}
        }
    }
    function bytes(n, porSeg) {
        const u = ["B", "KB", "MB", "GB"]; let i = 0
        while (n >= 1000 && i < u.length - 1) { n /= 1000; i++ }
        return (i ? n.toFixed(n < 10 ? 1 : 0).replace(".", ",") : Math.round(n)) + " " + u[i] + (porSeg ? "/s" : "")
    }

    // ---- downloads (Vorssaint): andamento e prontos; avisa quando um termina -------------------
    property var dl: ({ andamento: [], recentes: [] })
    property var dlBytes: ({})           // nome -> bytes na leitura anterior (velocidade)
    property var dlTaxa: ({})
    readonly property bool baixando: dl.andamento.length > 0
    readonly property string scriptDownloads: Qt.resolvedUrl("downloads.py").toString().replace("file://", "")
    P5S.DataSource {
        engine: "executable"
        interval: 2000
        connectedSources: ["python3 '" + win.scriptDownloads + "'"]
        onNewData: (fonte, dados) => {
            try {
                const d = JSON.parse(dados["stdout"]), antes = win.dl
                const taxa = {}
                for (const a of d.andamento) taxa[a.nome] = Math.max(0, (a.bytes - (win.dlBytes[a.nome] ?? a.bytes)) / 2)
                const b = {}; for (const a of d.andamento) b[a.nome] = a.bytes
                // terminou: estava em andamento e agora aparece entre os prontos
                for (const a of antes.andamento)
                    if (!d.andamento.some(x => x.nome === a.nome) && d.recentes.some(x => x.nome === a.nome)) {
                        win.avisar("Download concluído · " + a.nome, "#0a84ff", 4000, 1); win.aviso.secao = "downloads"
                    }
                win.dlBytes = b; win.dlTaxa = taxa; win.dl = d
            } catch (e) {}
        }
    }

    // ---- notas (Scratchpad do Vorssaint): abas salvas sozinhas ----------------------------------
    property var notas: [{ n: 1, texto: "" }]
    property int notaAtual: 0
    property bool notaPrevia: false
    readonly property string scriptNotas: Qt.resolvedUrl("notas.py").toString().replace("file://", "")
    P5S.DataSource {
        id: execNotas
        engine: "executable"
        connectedSources: ["python3 '" + win.scriptNotas + "' ler"]
        onNewData: (fonte, dados) => {
            if (fonte.endsWith("' ler")) { try { win.notas = JSON.parse(dados["stdout"]) } catch (e) {} }
            disconnectSource(fonte)
        }
    }
    function salvarNota(i, texto) {
        const l = notas.slice(); l[i] = { n: l[i].n, texto: texto }; notas = l
        execNotas.connectSource("python3 '" + scriptNotas + "' salvar " + l[i].n + " '" + encodeURIComponent(texto).replace(/'/g, "%27") + "' #" + Date.now())
    }
    function novaNota() { const n = Math.max(...notas.map(x => x.n)) + 1; notas = notas.concat([{ n: n, texto: "" }]); notaAtual = notas.length - 1 }
    function apagarNota(i) {
        if (notas.length <= 1) { salvarNota(0, ""); return }
        execNotas.connectSource("python3 '" + scriptNotas + "' apagar " + notas[i].n + " #" + Date.now())
        const l = notas.slice(); l.splice(i, 1); notas = l; notaAtual = Math.min(notaAtual, l.length - 1)
    }

    // ---- timer -----------------------------------------------------------------------------------
    QtObject {
        id: timer
        property int restante: 0
        property int total: 0
        function iniciar(min) { total = min * 60; restante = total; tic.start() }
        function parar() { restante = 0; tic.stop() }
    }
    Timer {
        id: tic; interval: 1000; repeat: true
        onTriggered: {
            timer.restante = Math.max(0, timer.restante - 1)
            if (timer.restante === 0) { stop(); win.avisar("Timer terminou", "#ff9f0a", 6000, 2); win.aviso.secao = "timer" }
        }
    }
    function mmss(s) { s = Math.max(0, Math.round(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    readonly property color laranja: "#ff9f0a"
    readonly property color secundario: Qt.rgba(1, 1, 1, 0.6)

    // ---- componentes ------------------------------------------------------------------------------
    // botão de ícone do topo: 28×28, glifo 12, branco 0,55 (selecionado: branco com placa 0,12)
    component BotaoTopo: Rectangle {
        id: bt
        property string glifo
        property bool ligado: false
        signal clicado()
        width: 28; height: 28; radius: 9
        color: ligado ? Qt.rgba(1, 1, 1, 0.12) : hbt.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent"
        scale: tbt.pressed ? 0.965 : hbt.hovered ? 1.022 : 1
        Behavior on scale { SpringAnimation { spring: 4; damping: 0.7 } }
        Icone { anchors.centerIn: parent; width: 14; height: 14; nome: bt.glifo; peso: "bold"; cor: bt.ligado ? "white" : Qt.rgba(1, 1, 1, 0.55) }
        HoverHandler { id: hbt }
        TapHandler { id: tbt; onTapped: bt.clicado() }
    }
    // círculo flutuante ao lado da ilha: 44, preto, contorno 0,75 branco 0,16 (0,6 selecionado)
    component Redondo: Rectangle {
        id: rd
        property string glifo
        property bool selecionado: false
        property real p: 0          // 0..1 (entrada)
        signal clicado()
        width: 44; height: 44; radius: 22
        color: "black"
        border.width: 0.75; border.color: Qt.rgba(1, 1, 1, selecionado ? 0.6 : 0.16)
        // a mola para perto de 0 mas não em 0: abaixo de 3% some de vez (sobravam círculos apagados)
        opacity: p
        visible: p > 0.03
        scale: (0.4 + 0.6 * p) * (trd.pressed ? 0.965 : hrd.hovered ? 1.022 : 1)
        Rectangle { anchors.fill: parent; radius: 22; color: Qt.rgba(1, 1, 1, hrd.hovered ? 0.09 : 0) }
        Icone { anchors.centerIn: parent; width: 18; height: 18; nome: rd.glifo; cor: "white" }
        HoverHandler { id: hrd }
        TapHandler { id: trd; onTapped: rd.clicado() }
    }
    // equalizador (NotchEqualizerBars.swift): barras com envelope no centro, onda cossenoide
    // níveis reais (eq.py); vazio ou velho (> 0,4 s) = animação sintética
    property var eqNiveis: []
    property real eqHora: 0
    readonly property bool eqReal: eqNiveis.length === 7 && eqAgora - eqHora < 400
    property real eqAgora: 0
    Timer { interval: 200; repeat: true; running: win.tocando; onTriggered: win.eqAgora = Date.now() }
    ServicoDBus {
        nome: "org.redrix.Ilha"
        estado: win.aberta + "|" + win.atividade + "|" + win.secao + "|eq=" + win.eqReal
        onChamada: (tipo, valor, texto) => { if (tipo === "eq") { win.eqNiveis = texto.split(",").map(Number); win.eqHora = Date.now() } }
    }
    // liga o eq.py só com música tocando
    P5S.DataSource { id: execEq; engine: "executable"; onNewData: (f) => disconnectSource(f) }
    onTocandoChanged: execEq.connectSource("systemctl --user " + (tocando ? "start" : "stop") + " redrix-eq.service #" + Date.now())

    component Equalizador: Item {
        id: eq
        property int barras: 7
        property real larg: 1.8
        property color cor: "white"
        property bool ativo: true
        property real t: 0
        width: barras * larg + (barras - 1) * larg * 0.85
        Timer { interval: 33; repeat: true; running: eq.ativo && eq.visible; onTriggered: eq.t += 0.033 }
        Repeater {
            model: eq.barras
            Rectangle {
                required property int index
                readonly property real centro: (eq.barras - 1) / 2
                readonly property real env: Math.pow(1 - Math.abs(index - centro) / Math.max(1, centro), 1.5)
                readonly property real baixo: eq.height * (0.12 + 0.25 * env)
                readonly property real alto: eq.height * (0.12 + 0.88 * env)
                readonly property real fase: (1 - Math.cos((5.2 + 0.61 * index) * eq.t + 0.17 * index)) / 2
                x: index * eq.larg * 1.85
                width: eq.larg; radius: eq.larg / 2; color: eq.cor
                // nível real da faixa correspondente (7 faixas espalhadas nas barras), suavizado
                readonly property real real: win.eqReal ? win.eqNiveis[Math.round(index * 6 / Math.max(1, eq.barras - 1))] : 0
                height: !eq.ativo ? eq.larg : win.eqReal ? eq.larg + (alto - eq.larg) * real : baixo + (alto - baixo) * fase
                Behavior on height { enabled: win.eqReal; NumberAnimation { duration: 60 } }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    // controles de transporte desenhados
    component Transporte: Item {
        id: tr
        property string tipo
        property real glifo: 19
        property bool tocando
        signal clicado()
        width: 44; height: 44
        opacity: ttr.pressed ? 0.8 : 1
        scale: ttr.pressed ? 0.965 : htr.hovered ? 1.022 : 1
        Behavior on scale { SpringAnimation { spring: 4; damping: 0.7 } }
        Icone {
            anchors.centerIn: parent
            width: tr.glifo; height: tr.glifo
            nome: tr.tipo === "play" ? (tr.tocando ? "pause" : "play") : tr.tipo === "next" ? "fast-forward" : "rewind"
            cor: "white"
        }
        HoverHandler { id: htr }
        TapHandler { id: ttr; onTapped: tr.clicado() }
    }
    component Pilula: Rectangle {
        id: pl
        property string texto
        property color corTexto: "white"
        property color fundo: Qt.rgba(1, 1, 1, 0.14)
        signal clicado()
        height: 28; width: tpl.implicitWidth + 24; radius: 14
        color: hpl.hovered ? Qt.lighter(fundo, 1.4) : fundo
        Text { id: tpl; anchors.centerIn: parent; text: pl.texto; color: pl.corTexto; font.pixelSize: 12; font.weight: Font.Medium }
        HoverHandler { id: hpl }
        TapHandler { onTapped: pl.clicado() }
    }

    // ---- palco -------------------------------------------------------------------------------------
    Item {
        id: palco
        anchors.fill: parent

        // a ilha: notch pendurado com orelhas côncavas (NotchShape, NotchView.swift)
        Item {
            id: ilha
            width: win.ilhaW; height: win.ilhaH
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            AreaDeEntrada { anchors.fill: parent }
            readonly property real s: win.ombro(height)
            readonly property real r: Math.min(win.raio(height), height / 2, (width - 2 * s) / 2)

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "black"; strokeWidth: -1
                    startX: 0; startY: 0
                    PathLine { x: ilha.width; y: 0 }
                    PathCubic { control1X: ilha.width - ilha.s * 0.55228475; control1Y: 0; control2X: ilha.width - ilha.s; control2Y: ilha.s - ilha.s * 0.55228475; x: ilha.width - ilha.s; y: ilha.s }
                    PathLine { x: ilha.width - ilha.s; y: ilha.height - ilha.r }
                    PathCubic { control1X: ilha.width - ilha.s; control1Y: ilha.height - ilha.r + ilha.r * 0.55228475; control2X: ilha.width - ilha.s - ilha.r + ilha.r * 0.55228475; control2Y: ilha.height; x: ilha.width - ilha.s - ilha.r; y: ilha.height }
                    PathLine { x: ilha.s + ilha.r; y: ilha.height }
                    PathCubic { control1X: ilha.s + ilha.r - ilha.r * 0.55228475; control1Y: ilha.height; control2X: ilha.s; control2Y: ilha.height - ilha.r + ilha.r * 0.55228475; x: ilha.s; y: ilha.height - ilha.r }
                    PathLine { x: ilha.s; y: ilha.s }
                    PathCubic { control1X: ilha.s; control1Y: ilha.s - ilha.s * 0.55228475; control2X: ilha.s * 0.55228475; control2Y: 0; x: 0; y: 0 }
                }
            }

            // ---- compacta: [asa esquerda | câmera | asa direita] ----
            Item {
                id: compacta
                x: ilha.s; width: ilha.width - 2 * ilha.s; height: win.barra
                opacity: !win.aberta && !win.arrastando && ilha.height < win.barra + 8 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                readonly property real recuo: 9

                // música: capa à esquerda, equalizador na cor da capa à direita
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "musica"
                    Item {
                        x: compacta.recuo; anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(26, win.barra - 10); height: width
                        Image { id: capaMini; anchors.fill: parent; source: win.player?.artUrl ?? ""; fillMode: Image.PreserveAspectCrop; visible: false; sourceSize: Qt.size(64, 64) }
                        Kirigami.ShadowedTexture {
                            anchors.fill: parent; radius: Math.max(width * 0.2, win.raio(win.barra) - (win.barra - width) / 2)
                            source: capaMini; color: "#1c1c1e"
                            border.width: 0.5; border.color: Qt.rgba(1, 1, 1, 0.14)
                        }
                    }
                    Equalizador {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.min(16, Math.max(6, win.barra - 10))
                        cor: win.tom; ativo: win.tocando
                    }
                }
                // timer: símbolo e contagem em laranja
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "timer"
                    Icone { x: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; nome: "timer"; cor: win.laranja }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: win.mmss(timer.restante); color: win.laranja
                        font.pixelSize: Math.min(16, win.barra - 12); font.weight: Font.Medium; font.features: { "tnum": 1 }
                    }
                }
                // baixando: seta azul à esquerda, velocidade à direita (Vorssaint)
                Item {
                    id: dlCompacto
                    anchors.fill: parent
                    visible: win.atividade === "download"
                    Icone {
                        x: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14; nome: "download-simple"; cor: "#0a84ff"
                        SequentialAnimation on y { loops: Animation.Infinite; running: dlCompacto.visible
                            NumberAnimation { from: -2; to: 2; duration: 600; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 2; to: -2; duration: 600; easing.type: Easing.InOutSine } }
                    }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: { let t = 0; for (const k in win.dlTaxa) t += win.dlTaxa[k]; return win.bytes(t, true) }
                        color: "#0a84ff"; font.pixelSize: 11; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                    }
                }
                // agente trabalhando: marca pulsando + tempo
                Item {
                    id: agenteCompacto
                    anchors.fill: parent
                    visible: win.atividade === "agente"
                    readonly property string quem: win.agentes.claude?.estado === "trabalhando" ? "claude" : "codex"
                    Rectangle {
                        x: compacta.recuo + 4; anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 5; color: win.tintas[agenteCompacto.quem]
                        SequentialAnimation on opacity { loops: Animation.Infinite; running: agenteCompacto.visible
                            NumberAnimation { to: 0.35; duration: 650; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine } }
                    }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: agenteCompacto.quem === "claude" ? "Claude" : "Codex"; color: win.tintas[agenteCompacto.quem]
                        font.pixelSize: 11; font.weight: Font.DemiBold
                    }
                }
                // aviso: texto atravessando o notch
                Row {
                    anchors.centerIn: parent
                    visible: win.atividade === "aviso"
                    spacing: 7
                    Rectangle { width: 7; height: 7; radius: 3.5; color: win.aviso?.cor ?? "white"; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        id: textoAviso
                        text: win.aviso?.texto ?? ""; color: "white"
                        font.pixelSize: 11; font.weight: Font.DemiBold
                        width: Math.min(implicitWidth, compacta.width - 40); elide: Text.ElideRight
                    }
                }
            }

            // ---- aberta ----
            Item {
                id: painel
                x: ilha.s + 28; width: ilha.width - 2 * ilha.s - 56
                y: 0; height: ilha.height - 16
                visible: opacity > 0
                opacity: 0
                transformOrigin: Item.Top
                layer.enabled: desfoque.blur > 0.01
                layer.effect: MultiEffect { blurEnabled: true; blur: desfoque.blur; blurMax: 12 }
                QtObject { id: desfoque; property real blur: 0 }

                // revelar: opacidade [0,0,1] em [0; 0,35; 1] de 0,45 s + desfoque 12→0 + escala 0,86→1
                ParallelAnimation {
                    id: revelar
                    SequentialAnimation {
                        PropertyAction { target: painel; property: "opacity"; value: 0 }
                        PauseAnimation { duration: 157 }
                        NumberAnimation { target: painel; property: "opacity"; to: 1; duration: 293; easing.type: Easing.OutCubic }
                    }
                    NumberAnimation { target: desfoque; property: "blur"; from: 1; to: 0; duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1] }
                    NumberAnimation { target: painel; property: "scale"; from: 0.86; to: 1; duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1] }
                }
                Connections {
                    target: win
                    function onAbertaChanged() { if (!win.aberta && !win.arrastando) { revelar.stop(); sumir.restart() } }
                    function onArrastandoChanged() { if (win.arrastando && !win.aberta) revelar.restart() }
                    function onSecaoChanged() { if (win.aberta) trocar.restart() }
                }
                NumberAnimation { id: sumir; target: painel; property: "opacity"; to: 0; duration: 140; easing.type: Easing.InCubic }
                SequentialAnimation {
                    id: trocar
                    NumberAnimation { target: corpo; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: corpo; property: "opacity"; to: 1; duration: 90; easing.type: Easing.InOutQuad }
                }

                // faixa de cima (36): sem título; botões de página
                Row {
                    id: topo
                    y: 4; height: 28; spacing: 6
                    BotaoTopo { glifo: "squares-four"; ligado: win.secao === "secoes"; onClicado: win.secao = (win.secao === "secoes" ? (win.temMusica ? "musica" : "timer") : "secoes") }
                }
                Row {
                    anchors.right: parent.right; y: 4; spacing: 6
                    BotaoTopo { visible: win.secaoMostrada === "prateleira" && prateleira.count > 0; glifo: "trash"; onClicado: { prateleira.clear(); win.salvarPrateleira() } }
                    BotaoTopo { visible: win.secaoMostrada === "musica" && win.temMusica; glifo: "quotes"; ligado: ajustes.mostrarLetras; onClicado: ajustes.mostrarLetras = !ajustes.mostrarLetras }
                    BotaoTopo { glifo: "caret-up"; onClicado: win.fechar() }
                }

                Item {
                    id: corpo
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 36 + 12 }

                    height: win.paginas[win.secaoMostrada].h
                    // ---------------- música ----------------
                    Column {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "musica"
                        spacing: 14
                        Row {
                            width: parent.width; height: 56; spacing: 14
                            Item {
                                width: 56; height: 56
                                scale: win.tocando ? 1 : 0.94
                                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                Image { id: capa; anchors.fill: parent; source: win.player?.artUrl ?? ""; fillMode: Image.PreserveAspectCrop; visible: false; sourceSize: Qt.size(168, 168) }
                                Kirigami.ShadowedTexture {
                                    anchors.fill: parent; radius: 56 * 0.19
                                    source: capa.status === Image.Ready ? capa : null; color: "#1c1c1e"
                                    border.width: 0.5; border.color: Qt.rgba(1, 1, 1, 0.12)
                                }
                                Icone { anchors.centerIn: parent; visible: capa.status !== Image.Ready; width: 24; height: 24; nome: "music-note-simple"; cor: Qt.rgba(1, 1, 1, 0.4) }
                            }
                            Column {
                                width: parent.width - 56 - 14 - 40; anchors.bottom: parent.bottom; spacing: 1
                                Text { width: parent.width; elide: Text.ElideRight; text: win.temMusica ? win.player.track : "Nada tocando"; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text { width: parent.width; elide: Text.ElideRight; text: win.player?.artist || win.player?.identity || ""; color: win.secundario; font.pixelSize: 13 }
                            }
                            Equalizador { barras: 4; larg: 2.5; height: 15; cor: Qt.rgba(1, 1, 1, 0.5); ativo: win.tocando; anchors.bottom: parent.bottom; anchors.bottomMargin: 4 }
                        }
                        // linha do tempo: decorrido | barra | −restante
                        Item {
                            id: tempo
                            width: parent.width; height: 14
                            readonly property real dur: (win.player?.length ?? 0) / 1e6
                            readonly property real pos: (win.player?.position ?? 0) / 1e6
                            Timer { interval: 1000; repeat: true; running: win.aberta && win.tocando; onTriggered: win.player.updatePosition() }
                            Text { id: tDec; anchors.verticalCenter: parent.verticalCenter; width: 34; text: win.mmss(tempo.pos); color: win.secundario; font.pixelSize: 10; font.weight: Font.Medium; font.features: { "tnum": 1 } }
                            Text { id: tRes; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 38; horizontalAlignment: Text.AlignRight; text: "−" + win.mmss(tempo.dur - tempo.pos); color: win.secundario; font.pixelSize: 10; font.weight: Font.Medium; font.features: { "tnum": 1 } }
                            Rectangle {
                                id: trilho
                                anchors { left: tDec.right; right: tRes.left; leftMargin: 6; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                height: 7.8; radius: 3.9; color: Qt.rgba(1, 1, 1, 0.14)
                                Rectangle { height: parent.height; radius: 3.9; color: Qt.alpha(win.tom, 0.92); width: parent.width * Math.min(1, tempo.pos / Math.max(1, tempo.dur)) }
                                TapHandler {
                                    enabled: win.player?.canSeek ?? false
                                    onTapped: (ev) => { const alvo = ev.position.x / trilho.width * tempo.dur; win.player.Seek((alvo - tempo.pos) * 1e6); win.player.updatePosition() }
                                }
                            }
                        }
                        // transporte: 5 vagas iguais (aleatório · anterior · tocar · próxima · volume)
                        Row {
                            width: parent.width; height: 44
                            Item {
                                width: parent.width / 5; height: 44
                                Rectangle {
                                    anchors.centerIn: parent; width: 32; height: 32; radius: 16
                                    color: (win.player?.shuffle ?? 0) === Mpris.ShuffleStatus.On ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                    Icone { anchors.centerIn: parent; width: 16; height: 16; nome: "shuffle"
                                            cor: (win.player?.shuffle ?? 0) === Mpris.ShuffleStatus.On ? win.tom : Qt.rgba(1, 1, 1, 0.55) }
                                }
                                TapHandler { onTapped: if (win.player) win.player.shuffle = (win.player.shuffle === Mpris.ShuffleStatus.On ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On) }
                            }
                            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "prev"; glifo: 20; onClicado: win.player?.Previous() } }
                            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "play"; glifo: 28; tocando: win.tocando; onClicado: win.player?.PlayPause() } }
                            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "next"; glifo: 20; onClicado: win.player?.Next() } }
                            Item {
                                width: parent.width / 5; height: 44
                                Icone { anchors.centerIn: parent; width: 16; height: 16; nome: "speaker-high"; cor: Qt.rgba(1, 1, 1, 0.55) }
                                WheelHandler { onWheel: (ev) => { if (win.player) win.player.volume = Math.max(0, Math.min(1, win.player.volume + (ev.angleDelta.y > 0 ? 0.05 : -0.05))) } }
                            }
                        }
                        // letra: linha atual em destaque, vizinhas apagadas, rolando suave
                        Item {
                            id: areaLetra
                            visible: win.verLetras
                            width: parent.width; height: 112
                            clip: true
                            readonly property var linhas: win.letra.linhas ?? []
                            readonly property int atual: {
                                if (!win.letra.sincronizada) return -1
                                let k = -1
                                for (let i = 0; i < linhas.length; i++) { if (linhas[i].t <= win.posLetra + 0.25) k = i; else break }
                                return k
                            }
                            Column {   // pedido de permissão (o Vorssaint também pergunta antes de ir à internet)
                                visible: !win.letrasLiberadas
                                anchors.centerIn: parent; width: parent.width - 20; spacing: 10
                                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: win.secundario; font.pixelSize: 12
                                       text: "As letras vêm do LRCLIB, na internet: o nome da música e do artista é enviado para lá." }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter; width: 150; height: 28; radius: 14
                                    color: Qt.rgba(1, 1, 1, hperm.hovered ? 0.2 : 0.12)
                                    Text { anchors.centerIn: parent; text: "Mostrar letras"; color: "white"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    HoverHandler { id: hperm }
                                    TapHandler { onTapped: { ajustes.letrasOnline = true; win.letraDe = ""; win.buscarLetra() } }
                                }
                            }
                            Text {
                                visible: win.letrasLiberadas && win.letra.estado !== "ok"
                                anchors.centerIn: parent; color: win.secundario; font.pixelSize: 12
                                text: win.letra.estado === "carregando" ? "Buscando a letra…" : "Letra não encontrada"
                            }
                            Column {   // sincronizada
                                id: colLetra
                                visible: win.letrasLiberadas && win.letra.estado === "ok"
                                width: parent.width; spacing: 6
                                property real alvoY: areaLetra.height / 2 - 12 - Math.max(0, areaLetra.atual) * 30
                                y: alvoY
                                Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                                Repeater {
                                    model: areaLetra.linhas
                                    Text {
                                        required property var modelData
                                        required property int index
                                        width: colLetra.width; height: 24; elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: modelData.x || "♪"
                                        readonly property bool eh: index === areaLetra.atual || !win.letra.sincronizada
                                        color: eh ? "white" : Qt.rgba(1, 1, 1, 0.32)
                                        font.pixelSize: eh ? 15 : 13; font.weight: eh ? Font.DemiBold : Font.Normal
                                        Behavior on color { ColorAnimation { duration: 300 } }
                                        // toque numa linha leva a música até ela
                                        TapHandler { enabled: win.letra.sincronizada && (win.player?.canSeek ?? false)
                                                     onTapped: { win.player.Seek((modelData.t - win.posLetra) * 1e6); win.player.updatePosition() } }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------- prateleira ----------------
                    Item {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "prateleira"
                        Shape {   // vazia: retângulo tracejado
                            anchors.fill: parent
                            visible: prateleira.count === 0 || win.arrastando
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                fillColor: win.arrastando ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                                strokeColor: Qt.rgba(1, 1, 1, win.arrastando ? 0.6 : 0.18); strokeWidth: 0.75
                                strokeStyle: ShapePath.DashLine; dashPattern: win.arrastando ? [5, 4] : [4, 5]
                                PathRectangle { x: 0.5; y: 0.5; width: corpo.width - 1; height: corpo.height - 1; radius: win.arrastando ? 16 : 20 }
                            }
                        }
                        Column {
                            anchors.centerIn: parent; spacing: 8
                            visible: prateleira.count === 0 || win.arrastando
                            Icone { anchors.horizontalCenter: parent.horizontalCenter; width: 26; height: 26; nome: "arrow-down"; peso: "regular"; cor: Qt.rgba(1, 1, 1, 0.5) }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.arrastando ? "Solte para guardar na prateleira" : "Arraste arquivos até o topo da tela"; color: win.secundario; font.pixelSize: 12 }
                        }
                        ListView {
                            anchors.fill: parent
                            visible: !win.arrastando && prateleira.count > 0
                            orientation: ListView.Horizontal
                            spacing: 10; clip: true
                            model: prateleira
                            delegate: Item {
                                id: arq
                                required property string url
                                required property int index
                                width: 84; height: 110
                                readonly property string nome: decodeURIComponent(url.split("/").pop())
                                readonly property bool imagem: /\.(png|jpe?g|gif|webp|svg|bmp)$/i.test(url)
                                Rectangle { anchors.fill: parent; radius: 14; color: Qt.rgba(1, 1, 1, ha.hovered ? 0.09 : 0.045) }
                                HoverHandler { id: ha }
                                Column {
                                    anchors.centerIn: parent; spacing: 6; width: parent.width - 12
                                    Item {
                                        anchors.horizontalCenter: parent.horizontalCenter; width: 56; height: 56
                                        Image { id: mini; anchors.fill: parent; source: arq.imagem ? arq.url : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(112, 112); visible: false }
                                        Kirigami.ShadowedTexture { anchors.fill: parent; radius: 10; source: arq.imagem ? mini : null; color: "transparent"; visible: arq.imagem }
                                        Kirigami.Icon { anchors.fill: parent; visible: !arq.imagem; source: "text-x-generic" }
                                    }
                                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: arq.nome; color: "white"; font.pixelSize: 11 }
                                }
                                Item {
                                    anchors.fill: parent
                                    Drag.active: dh.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction
                                    Drag.mimeData: { "text/uri-list": arq.url }
                                    DragHandler { id: dh; target: null }
                                }
                                Rectangle {
                                    visible: ha.hovered
                                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 4
                                    width: 18; height: 18; radius: 9; color: Qt.rgba(1, 1, 1, 0.2)
                                    Icone { anchors.centerIn: parent; width: 10; height: 10; nome: "x"; peso: "bold"; cor: "white" }
                                    TapHandler { onTapped: { prateleira.remove(arq.index); win.salvarPrateleira() } }
                                }
                            }
                        }
                    }

                    // ---------------- timer (laranja) ----------------
                    Column {
                        anchors.centerIn: parent
                        visible: win.secaoMostrada === "timer"
                        spacing: 12
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 16
                            Rectangle {
                                width: 52; height: 52; radius: 26; anchors.verticalCenter: parent.verticalCenter
                                color: Qt.alpha(win.laranja, 0.28)
                                Icone { anchors.centerIn: parent; width: 22; height: 22; nome: win.timerAtivo ? "stop" : "play"; cor: win.laranja }
                                TapHandler { onTapped: win.timerAtivo ? timer.parar() : timer.iniciar(timer.total > 0 ? timer.total / 60 : 5) }
                            }
                            Text {
                                text: win.mmss(win.timerAtivo ? timer.restante : (timer.total || 300))
                                color: win.laranja; font.pixelSize: 62; font.weight: Font.Thin; font.features: { "tnum": 1 }
                            }
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                            visible: !win.timerAtivo
                            Repeater {
                                model: [1, 5, 10, 25, 50]
                                Pilula {
                                    required property int modelData
                                    texto: modelData + " min"
                                    corTexto: (timer.total || 300) === modelData * 60 ? win.laranja : "white"
                                    fundo: (timer.total || 300) === modelData * 60 ? Qt.alpha(win.laranja, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                                    onClicado: timer.total = modelData * 60
                                }
                            }
                        }
                    }

                    // ---------------- agentes ----------------
                    Row {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "agentes"
                        spacing: 10
                        Repeater {
                            model: ["claude", "codex"]
                            Rectangle {
                                id: card
                                required property string modelData
                                readonly property var d: win.agentes[modelData]
                                readonly property bool ativo: d?.estado === "trabalhando"
                                readonly property color tinta: win.tintas[modelData]
                                width: (parent.width - 10) / 2; height: parent.height
                                radius: 18; color: Qt.rgba(1, 1, 1, 0.065)
                                Column {
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                                    spacing: 6
                                    Row {
                                        spacing: 6; width: parent.width
                                        Rectangle {
                                            width: 13; height: 13; radius: 6.5; color: card.tinta; anchors.verticalCenter: parent.verticalCenter
                                            SequentialAnimation on opacity { running: card.ativo; loops: Animation.Infinite
                                                NumberAnimation { to: 0.3; duration: 600 } NumberAnimation { to: 1; duration: 600 } }
                                        }
                                        Text { text: card.modelData === "claude" ? "Claude" : "Codex"; color: "white"; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        Rectangle {
                                            height: 16; width: chip.implicitWidth + 12; radius: 8; color: Qt.alpha(card.tinta, 0.14)
                                            anchors.verticalCenter: parent.verticalCenter
                                            Text { id: chip; anchors.centerIn: parent; text: card.d ? (card.ativo ? "trabalhando" : "parado") : "sem uso"; color: card.tinta; font.pixelSize: 9; font.weight: Font.DemiBold }
                                        }
                                    }
                                    Text { width: parent.width; elide: Text.ElideRight; text: card.d?.projeto || "—"; color: Qt.rgba(1, 1, 1, 0.85); font.pixelSize: 12 }
                                    // Claude: tokens de hoje
                                    Column {
                                        visible: card.modelData === "claude"; spacing: 0
                                        Text { text: win.milhares(card.d?.tokensHoje); color: "white"; font.pixelSize: win.limitesClaude.length ? 17 : 22; font.weight: Font.Medium }
                                        Text { text: "tokens de saída hoje"; color: win.secundario; font.pixelSize: 10 }
                                    }
                                    // limites (sessão de 5 h e semana): Codex pelos logs, Claude pelo /usage
                                    Repeater {
                                        model: card.modelData === "codex" ? (card.d?.limites ?? []) : win.limitesClaude
                                        Column {
                                            required property var modelData
                                            width: parent.width; spacing: 3
                                            Item {
                                                width: parent.width; height: 14
                                                Text { text: modelData.rotulo === "5 h" ? "Sessão" : "Semana"; color: Qt.rgba(1, 1, 1, 0.85); font.pixelSize: 10; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                                Text {
                                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                                    text: (modelData.reset ? "volta " + modelData.reset + "   " : "") + modelData.usado + "%"
                                                    color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                                                }
                                            }
                                            Rectangle {
                                                width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
                                                Rectangle { height: 4; radius: 2; width: parent.width * modelData.usado / 100
                                                            color: modelData.usado >= 95 ? "#ff453a" : modelData.usado >= 80 ? win.laranja : card.tinta }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------- downloads ----------------
                    Item {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "downloads"
                        Text {
                            visible: win.dl.andamento.length === 0 && win.dl.recentes.length === 0
                            anchors.centerIn: parent; text: "Nenhum download nas últimas 24 horas"; color: win.secundario; font.pixelSize: 13
                        }
                        Column {
                            anchors.fill: parent; spacing: 6
                            Repeater {   // em andamento
                                model: win.dl.andamento
                                Rectangle {
                                    required property var modelData
                                    width: parent.width; height: 40; radius: 12; color: Qt.rgba(1, 1, 1, 0.065)
                                    Icone { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; nome: "download-simple"; cor: "#0a84ff" }
                                    Text { x: 40; y: 5; width: parent.width - 52; elide: Text.ElideMiddle; text: modelData.nome; color: "white"; font.pixelSize: 12 }
                                    Text { x: 40; y: 21; text: win.bytes(modelData.bytes) + "  ·  " + win.bytes(win.dlTaxa[modelData.nome] || 0, true); color: win.secundario; font.pixelSize: 10 }
                                }
                            }
                            Repeater {   // prontos: tocar abre; arrastar leva o arquivo para outro app
                                model: win.dl.recentes.slice(0, Math.max(0, 3 - win.dl.andamento.length))
                                Rectangle {
                                    id: dlItem
                                    required property var modelData
                                    width: parent.width; height: 40; radius: 12
                                    color: Qt.rgba(1, 1, 1, hdl.hovered ? 0.10 : 0.045)
                                    Kirigami.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; source: "text-x-generic"; fallback: "text-x-generic" }
                                    Text { x: 40; y: 5; width: parent.width - 52; elide: Text.ElideMiddle; text: modelData.nome; color: "white"; font.pixelSize: 12 }
                                    Text { x: 40; y: 21; text: win.bytes(modelData.bytes) + "  ·  arraste para usar"; color: win.secundario; font.pixelSize: 10 }
                                    HoverHandler { id: hdl }
                                    TapHandler { onTapped: Qt.openUrlExternally(modelData.url) }
                                    Drag.active: arrastoDl.active
                                    Drag.dragType: Drag.Automatic
                                    Drag.supportedActions: Qt.CopyAction
                                    Drag.mimeData: { "text/uri-list": modelData.url }
                                    DragHandler { id: arrastoDl; target: null }
                                }
                            }
                        }
                    }

                    // ---------------- notas ----------------
                    Item {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "notas"
                        Row {   // abas
                            id: abasNotas
                            spacing: 6; height: 26
                            Repeater {
                                model: win.notas
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    height: 26; width: Math.min(130, ta.implicitWidth + 24); radius: 13
                                    color: win.notaAtual === index ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, hab.hovered ? 0.08 : 0.04)
                                    Text { id: ta; anchors.centerIn: parent; width: Math.min(110, implicitWidth); elide: Text.ElideRight
                                           text: (modelData.texto.split("\n")[0].replace(/^#+\s*/, "") || "Nota " + modelData.n); color: "white"; font.pixelSize: 11 }
                                    HoverHandler { id: hab }
                                    TapHandler { onTapped: win.notaAtual = index; onDoubleTapped: win.apagarNota(index) }
                                }
                            }
                            Rectangle {
                                width: 26; height: 26; radius: 13; color: Qt.rgba(1, 1, 1, hmaisn.hovered ? 0.14 : 0.06)
                                Icone { anchors.centerIn: parent; width: 12; height: 12; nome: "plus"; peso: "bold"; cor: "white" }
                                HoverHandler { id: hmaisn }
                                TapHandler { onTapped: win.novaNota() }
                            }
                        }
                        Rectangle {   // Markdown: editar | ver
                            anchors.right: parent.right; height: 26; width: tmd.implicitWidth + 20; radius: 13
                            color: win.notaPrevia ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                            Text { id: tmd; anchors.centerIn: parent; text: win.notaPrevia ? "Editar" : "Ver Markdown"; color: "white"; font.pixelSize: 11 }
                            TapHandler { onTapped: win.notaPrevia = !win.notaPrevia }
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: abasNotas.bottom; topMargin: 8 }
                            radius: 14; color: Qt.rgba(1, 1, 1, 0.045)
                            Flickable {
                                id: rolarNota
                                anchors.fill: parent; anchors.margins: 10; clip: true
                                contentHeight: win.notaPrevia ? previa.height : editor.height
                                TextEdit {
                                    id: editor
                                    visible: !win.notaPrevia
                                    width: rolarNota.width; height: Math.max(rolarNota.height, implicitHeight)
                                    wrapMode: TextEdit.Wrap; color: "white"; selectionColor: "#0a64d6"
                                    font.family: "Inter"; font.pixelSize: 13
                                    text: (win.notas[win.notaAtual] || {}).texto || ""
                                    onTextChanged: if (activeFocus) salvarAtraso.restart()
                                    Timer { id: salvarAtraso; interval: 700; onTriggered: win.salvarNota(win.notaAtual, editor.text) }
                                    Text { visible: editor.text === ""; text: "Escreva aqui… (salva sozinho)"; color: Qt.rgba(1, 1, 1, 0.35); font: editor.font }
                                }
                                Text {
                                    id: previa
                                    visible: win.notaPrevia
                                    width: rolarNota.width; wrapMode: Text.Wrap; textFormat: Text.MarkdownText
                                    text: (win.notas[win.notaAtual] || {}).texto || ""; color: "white"; font.pixelSize: 13
                                }
                            }
                            // a ilha precisa do teclado para escrever
                            TapHandler { onTapped: { win.requestActivate(); editor.forceActiveFocus() } }
                        }
                    }

                    // ---------------- sistema ----------------
                    Row {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "sistema"
                        spacing: 10
                        Repeater {
                            model: [
                                { t: "CPU", v: win.sisTaxas.cpu + "%", p: win.sisTaxas.cpu / 100, s: win.sis.temp ? win.sis.temp + " °C" : "", g: "cpu" },
                                { t: "Memória", v: win.sis.mem_total ? Math.round(100 * (1 - win.sis.mem_livre / win.sis.mem_total)) + "%" : "–",
                                  p: win.sis.mem_total ? 1 - win.sis.mem_livre / win.sis.mem_total : 0, s: win.sis.mem_total ? win.bytes(win.sis.mem_total - win.sis.mem_livre) + " em uso" : "", g: "circuitry" },
                                { t: "Rede", v: "↓ " + win.bytes(win.sisTaxas.rx, true), p: -1, s: "↑ " + win.bytes(win.sisTaxas.tx, true) + (win.sis.ip ? "  ·  " + win.sis.ip : ""), g: "wifi-high" },
                                { t: "Bateria", v: win.sis.bat_saude ? win.sis.bat_saude + "%" : "–", p: (win.sis.bat_saude || 0) / 100,
                                  s: "saúde · " + (win.sis.bat_ciclos || 0) + " ciclos" + (win.sis.potencia ? "  ·  " + String(win.sis.potencia).replace(".", ",") + " W" : ""), g: "battery-full" } ]
                            Rectangle {
                                required property var modelData
                                width: (parent.width - 30) / 4; height: parent.height; radius: 16; color: Qt.rgba(1, 1, 1, 0.065)
                                Column {
                                    anchors { fill: parent; margins: 12 } spacing: 6
                                    Row { spacing: 6
                                        Icone { width: 14; height: 14; nome: modelData.g; cor: Qt.rgba(1, 1, 1, 0.7); anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData.t; color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: 11; font.weight: Font.DemiBold } }
                                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.v; color: "white"; font.pixelSize: 17; font.weight: Font.Medium }
                                    Rectangle {
                                        visible: modelData.p >= 0
                                        width: parent.width; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.12)
                                        Rectangle { height: 4; radius: 2; width: parent.width * Math.min(1, modelData.p)
                                                    color: modelData.p > 0.85 ? "#ff453a" : modelData.p > 0.6 ? win.laranja : "#30d158"
                                                    Behavior on width { NumberAnimation { duration: 300 } } }
                                    }
                                    Text { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; text: modelData.s; color: Qt.rgba(1, 1, 1, 0.55); font.pixelSize: 10 }
                                }
                            }
                        }
                    }

                    // ---------------- seções (grade) ----------------
                    Flow {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "secoes"
                        spacing: 8
                        Repeater {
                            model: [ { id: "musica", t: "Música", g: "music-note-simple" }, { id: "prateleira", t: "Prateleira", g: "tray" },
                                     { id: "timer", t: "Timer", g: "timer" }, { id: "agentes", t: "Agentes", g: "sparkle" },
                                     { id: "notas", t: "Notas", g: "note-pencil" }, { id: "sistema", t: "Sistema", g: "cpu" },
                                     { id: "downloads", t: "Downloads", g: "download-simple" } ]
                            Rectangle {
                                required property var modelData
                                width: 92; height: 86; radius: 16
                                color: Qt.rgba(1, 1, 1, ht.hovered ? 0.12 : 0.045)
                                border.width: ht.hovered ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.55)
                                Column {
                                    anchors.centerIn: parent; spacing: 8
                                    Icone { anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: 22; nome: modelData.g; cor: "white" }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: "white"; font.pixelSize: 11; font.weight: Font.Medium }
                                }
                                HoverHandler { id: ht }
                                TapHandler { onTapped: win.secao = modelData.id }
                            }
                        }
                    }
                }
            }
        }

        // ---- círculos ao lado (NotchQuickAccessView): esquerda Seções + Timer, direita Agentes +
        //      Prateleira, embaixo Música; 12 de distância, passo de 54, centro na faixa de cima ----
        property real p: win.comBotoes && ilha.height > win.barra + 40 ? 1 : 0
        Behavior on p { SpringAnimation { spring: 3.5; damping: 0.42; epsilon: 0.01 } }
        readonly property real centroY: Math.max(18, 4 + 14)
        Column {
            id: colEsq
            x: ilha.x - 12 - 44 + (1 - palco.p) * 14; y: palco.centroY - 22 + 4; spacing: 10
            Redondo { glifo: "squares-four"; p: palco.p; selecionado: win.secao === "secoes"; onClicado: win.secao = "secoes" }
            Redondo { glifo: "timer"; p: palco.p; selecionado: win.secao === "timer"; onClicado: win.secao = "timer" }
        }
        Column {
            id: colDir
            x: ilha.x + ilha.width + 12 - (1 - palco.p) * 14; y: palco.centroY - 22 + 4; spacing: 10
            Redondo { glifo: "sparkle"; p: palco.p; selecionado: win.secao === "agentes"; onClicado: win.secao = "agentes" }
            Redondo { glifo: "tray"; p: palco.p; selecionado: win.secao === "prateleira"; onClicado: win.secao = "prateleira" }
        }
        Redondo {
            anchors.horizontalCenter: ilha.horizontalCenter; y: ilha.height + 12 - (1 - palco.p) * 14
            glifo: "music-note-simple"; p: palco.p; selecionado: win.secao === "musica"; onClicado: win.secao = "musica"
            AreaDeEntrada { anchors.fill: parent; visible: win.comBotoes }
        }
        // os botões redondos recebem clique só com a ilha aberta
        AreaDeEntrada { x: colEsq.x; y: colEsq.y; width: colEsq.width; height: colEsq.height; visible: win.comBotoes }
        AreaDeEntrada { x: colDir.x; y: colDir.y; width: colDir.width; height: colDir.height; visible: win.comBotoes }
    }

    // ---- interação --------------------------------------------------------------------------------
    // passar o mouse: abre depois de 250 ms; sair: fecha em 180 ms (só se abriu pelo mouse)
    HoverHandler {
        onHoveredChanged: {
            if (hovered) { atrasoFechar.stop(); if (!win.aberta) atrasoHover.restart() }
            else { atrasoHover.stop(); if (win.aberta && win.porHover) atrasoFechar.restart() }
        }
    }
    // clique na ilha fechada abre e fixa; na faixa de cima da aberta, alterna
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: (ev) => {
            if (!win.aberta) win.abrir(false)
            else if (win.porHover) { win.porHover = false; win.requestActivate() }
        }
    }
    // rolar: para baixo abre, para cima fecha; para o lado troca de música (touchpad)
    WheelHandler {
        property real acc: 0
        property real accX: 0
        onWheel: (ev) => {
            const dy = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : ev.angleDelta.y / 120 * 24
            const dx = ev.pixelDelta.x
            if (Math.abs(dx) > Math.abs(dy) * 1.5) {
                accX += dx
                if (Math.abs(accX) >= 40 && win.player) { accX > 0 ? win.player.Previous() : win.player.Next(); accX = 0 }
                return
            }
            acc += dy
            if (acc <= -16 && !win.aberta) { win.abrir(false); acc = 0 }
            else if (acc >= 16 && win.aberta) { win.fechar(); acc = 0 }
        }
    }
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onEntered: { win.arrastando = true; atrasoFechar.stop() }
        onExited: win.arrastando = false
        onDropped: (drop) => {
            win.arrastando = false
            for (const u of drop.urls) {
                const s = u.toString()
                let existe = false
                for (let i = 0; i < prateleira.count; ++i) if (prateleira.get(i).url === s) existe = true
                if (!existe) prateleira.append({ url: s })
            }
            win.salvarPrateleira()
            win.secao = "prateleira"; win.abrir(false)
            drop.accept(Qt.CopyAction)
        }
    }
}
