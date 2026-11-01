// Ilha: a "Dynamic Island" do Vorssaint (app de Mac, GPL) recriada do zero em QML para o KDE Plasma
// (Wayland). Estados e tempos seguem o código do Vorssaint (Services/Notch/NotchSupport.swift,
// NotchService.swift, UI/Notch/*). O notebook não tem câmera no meio da tela, então em vez do notch
// é uma PÍLULA dentro da barra de cima (como a ilha do iPhone), e o meio dela é usado:
// - parada: cartões que revezam (limite do Claude, sistema, clima); deslizar dois dedos para o lado
//   (ou Shift + roda) troca; o clique direito (ou Apps › Ajustes) abre os ajustes dentro da ilha;
// - com atividade: ícone · texto (música, download, agente…) · indicador;
// - aberta: um cartão arredondado logo abaixo da barra.
//
// Rodar: qml6 ilha.qml   (o serviço ilha.service faz isso no login)
// Testar: qml6 ilha.qml -- --secao=musica|prateleira|timer|agentes|secoes|ajustes   (--teste-parada: sem player)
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
import "apps/registro.js" as Registro

Window {
    id: win
    // --perf: registra o intervalo entre quadros (ms) para medir a fluidez (20-testes/fluidez.py)
    readonly property bool perf: Qt.application.arguments.indexOf("--perf") >= 0
    property real ultimoQuadro: 0
    onFrameSwapped: if (perf) { const t = Date.now(); if (ultimoQuadro) console.warn("quadro", (t - ultimoQuadro).toFixed(1)); ultimoQuadro = t }

    // ---- geometria (NotchSupport.swift) --------------------------------------------------------
    readonly property real respiro: 3                                  // respiro da pílula na barra de 32
    readonly property real barra: 26                                   // altura da pílula
    function ombro(h) { return 0 }                                     // sem as orelhas do notch
    function raio(h) { return Math.min(h / 2, 24) }                    // pílula; aberta, cartão de 24
    readonly property real gutter: 72                                  // espaço dos botões redondos

    // ---- estado --------------------------------------------------------------------------------
    // --teste-parada: ignora o player (testar os cartões da pílula sem pausar o que está tocando)
    readonly property var player: Qt.application.arguments.indexOf("--teste-parada") >= 0 ? null : mpris.currentPlayer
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
    readonly property real largCompacta: atividade === "" ? (cartaoMostrado ? Math.max(130, ocioso.larguraNatural + 30) : 104)
                                       : atividade === "aviso" ? Math.min(textoAviso.implicitWidth + 56, 440)
                                       : 344
    // páginas: largura natural (música/timer 344) ou 504, + 22 de cada lado; altura = 36 + 12 + conteúdo + 22
    readonly property real margem: 22   // mesma folga nas laterais e embaixo
    // tamanhos vêm do registro dos apps (apps/registro.js); a Música cresce com a letra e a tela
    // Apps com o número de linhas
    readonly property var paginas: {
        const o = {}
        for (const a of Registro.apps) o[a.id] = { w: a.largura, h: a.altura }
        o.musica.h = verLetras ? 146 + 126 : 146
        o.secoes.h = alturaGrade
        return o
    }
    readonly property var paginaAtual: paginas[secaoMostrada] ?? paginas.secoes
    readonly property real largAberta: paginaAtual.w + 2 * margem
    readonly property real altAberta: 36 + 12 + paginaAtual.h + margem

    // ---- tela Apps: a grade sai do registro, 10 por página (5 × 2), com bolinhas se passar ----
    readonly property var appsDaGrade: Registro.daGrade(ajustes.appsOcultos.split(","))
    readonly property int porPaginaGrade: 10
    readonly property int paginasGrade: Math.max(1, Math.ceil(appsDaGrade.length / porPaginaGrade))
    readonly property real alturaGrade: paginasGrade > 1 ? 86 * 2 + 8 + 18 : appsDaGrade.length > 5 ? 86 * 2 + 8 : 86
    // botões laterais: esquerda (2), direita (2), embaixo (1), escolhidos nos ajustes
    readonly property var atalhos: {
        const l = ajustes.atalhosLaterais.split(",").filter(id => Registro.app(id))
        return l.length === 5 ? l : Registro.atalhosPadrao
    }
    readonly property bool mostraPrevia: emPrevia && !aberta && !arrastando
    readonly property real largPrevia: atividade === "musica" ? 400
        : Math.min(560, Math.max(largCompacta + 40, previaConteudo.implicitWidth + 44))
    readonly property real altPrevia: atividade === "musica" ? 64 : atividade !== "" ? 64 : 44
    readonly property real alvoW: (aberta || arrastando) ? largAberta + 2 * ombro(altAberta) : mostraPrevia ? largPrevia : largCompacta + 2 * ombro(barra)
    readonly property real alvoH: (aberta || arrastando) ? altAberta : mostraPrevia ? altPrevia : barra

    // largura/altura animadas em molas separadas (crescer com um pouco de rebote, encolher seco)
    property real ilhaW: alvoW
    property real ilhaH: alvoH
    // largura e altura com o MESMO tempo e curva: o canto cresce na diagonal, sem a largura chegar
    // antes e a altura depois; rebote leve só ao crescer (da prévia para aberta, ainda menor)
    function molaTamanho(anim, alvo, atual) {
        anim.stop(); const cresce = alvo > atual
        anim.duration = cresce ? (aberta && deUmaPrevia ? 420 : 460) : 280
        anim.easing.type = cresce ? Easing.OutBack : Easing.OutCubic
        anim.easing.overshoot = aberta && deUmaPrevia ? 0.45 : 0.7
        anim.to = alvo; anim.start()
    }
    onAlvoWChanged: molaTamanho(animW, alvoW, ilhaW)
    onAlvoHChanged: molaTamanho(animH, alvoH, ilhaH)
    property bool deUmaPrevia: false     // a abertura veio da prévia (2ª etapa): transição mais curta
    NumberAnimation { id: animW; target: win; property: "ilhaW" }
    NumberAnimation { id: animH; target: win; property: "ilhaH" }

    // Janela de tamanho FIXO (a maior página + a calha dos botões). Antes ela acompanhava a ilha e
    // era redimensionada a cada quadro do fechamento: engasgava (14% de quadros perdidos). Quem
    // define onde o clique pega são as AreaDeEntrada (a forma da ilha e os botões redondos).
    readonly property bool comBotoes: aberta && !arrastando
    readonly property real altMax: 36 + 12 + (146 + 126) + margem   // a maior página: música com letra
    readonly property real largMax: 504 + 2 * margem + 2 * ombro(altMax)
    // + folga das dicas: o nome dos botões laterais aparece ao lado deles e era cortado na borda
    // da janela (a região de clique é das AreaDeEntrada, então a folga não pega clique)
    readonly property real folgaDica: 90
    width: Math.ceil(largMax) + 2 * gutter + 2 * folgaDica
    height: Math.ceil(altMax) + gutter + respiro + 40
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
        property string cartoes: "claude,sistema,clima"   // cartões ligados da pílula parada
        property string cartaoFixo: ""                    // "" = revezar
        property string cidade: ""                        // clima: vazio = nada vai para a internet
        property string appsOcultos: ""                   // ids fora da tela Apps
        property string atalhosLaterais: ""               // 5 ids; vazio = Registro.atalhosPadrao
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
    onAbertaChanged: { sincronizarPosicao(); if (aberta) emPrevia = false }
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
        cartaoMostrado = cartaoAtual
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
            deUmaPrevia = emPrevia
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
        connectedSources: (win.aberta && win.secao === "sistema") || (win.atividade === "" && win.cartaoMostrado === "sistema") || (win.emPrevia && win.cartoesProntos.indexOf("sistema") >= 0)
                          ? ["python3 '" + win.scriptSistema + "'"] : []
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

    // ---- pílula parada: cartões que revezam a cada 10 s ------------------------------------------
    // trocar na mão (deslizar/Shift+roda) segura o cartão por 30 s; com um fixo, ele não reveza
    property var clima: ({})
    readonly property string scriptClima: Qt.resolvedUrl("clima.py").toString().replace("file://", "")
    P5S.DataSource {
        engine: "executable"
        interval: 900000
        connectedSources: ajustes.cidade !== "" && ajustes.cartoes.split(",").indexOf("clima") >= 0
                          ? ["python3 '" + win.scriptClima + "' '" + ajustes.cidade.replace(/'/g, "") + "'"] : []
        onNewData: (fonte, dados) => { try { win.clima = JSON.parse(dados["stdout"]) } catch (e) {} }
    }
    readonly property var nomesCartoes: ({ claude: "Limite do Claude", sistema: "Sistema", clima: "Clima" })
    function cartaoPronto(c) {
        return c === "claude" ? limitesClaude.length > 0 : c === "sistema" ? true : clima.ok === true
    }
    readonly property var cartoesProntos: ["claude", "sistema", "clima"].filter(c => ajustes.cartoes.split(",").indexOf(c) >= 0 && cartaoPronto(c))
    property int indiceCartao: 0
    property real pausaCartoes: 0
    readonly property string cartaoAtual: {
        const l = cartoesProntos
        if (!l.length) return ""
        if (ajustes.cartaoFixo && l.indexOf(ajustes.cartaoFixo) >= 0) return ajustes.cartaoFixo
        return l[indiceCartao % l.length]
    }
    property string cartaoMostrado: ""
    onCartaoAtualChanged: { if (cartaoMostrado === "") cartaoMostrado = cartaoAtual; else trocaCartao.restart() }
    Timer {
        interval: 10000; repeat: true
        running: win.atividade === "" && !win.aberta && !ajustes.cartaoFixo && win.cartoesProntos.length > 1
        onTriggered: if (Date.now() > win.pausaCartoes) win.indiceCartao++
    }
    function passarCartao(d) {
        const l = cartoesProntos
        if (l.length < 2) return
        const atual = Math.max(0, l.indexOf(cartaoAtual)), novo = (atual + d + l.length) % l.length
        if (ajustes.cartaoFixo) ajustes.cartaoFixo = l[novo]
        else indiceCartao = novo
        pausaCartoes = Date.now() + 30000
    }
    function ligarCartao(c, ligado) {
        const l = ajustes.cartoes.split(",").filter(x => x && x !== c)
        if (ligado) l.push(c)
        ajustes.cartoes = ["claude", "sistema", "clima"].filter(x => l.indexOf(x) >= 0).join(",")
        if (!ligado && ajustes.cartaoFixo === c) ajustes.cartaoFixo = ""
    }
    // o que o cartão mostra: ícone (Phosphor) ou bolinha, texto
    readonly property var cartao: dadosCartao(cartaoMostrado)
    function dadosCartao(c) {
        if (c === "claude") {
            const l = limitesClaude
            return { ponto: tintas.claude, partes: l.map(j => ({ r: j.rotulo, v: j.usado + "%" })) }
        }
        if (c === "sistema") {
            const mem = sis.mem_total ? Math.round(100 * (1 - sis.mem_livre / sis.mem_total)) : 0
            return { icone: "cpu", cor: Qt.rgba(1, 1, 1, 0.7),
                     partes: [{ r: "CPU", v: sisTaxas.cpu + "%" }, { r: "RAM", v: mem + "%" }].concat(sis.temp ? [{ r: "", v: sis.temp + "°" }] : []) }
        }
        if (c === "clima") {
            const quente = clima.icone === "sun" || clima.icone === "cloud-sun"
            return { icone: clima.icone ?? "cloud", cor: quente ? "#ffd60a" : Qt.rgba(1, 1, 1, 0.85),
                     partes: [{ r: "", v: (clima.temp ?? "") + "°" }, { r: clima.cidade ?? "", v: "" }] }
        }
        return { partes: [] }
    }
    // prévia (1ª etapa): o mouse sobre a pílula a deixa um pouco maior, com mais informação;
    // o clique abre tudo (2ª etapa). Com o dedo não há "passar por cima": o toque abre direto.
    property bool emPrevia: false
    Timer { id: atrasoPrevia; interval: 120; onTriggered: if (!win.aberta) win.emPrevia = true }
    Timer { id: fimPrevia; interval: 220; onTriggered: win.emPrevia = false }
    readonly property string resumoAtividade: atividade === "timer" ? "Timer  ·  " + mmss(timer.restante)
        : atividade === "download" ? (dl.andamento[0]?.nome ?? "Baixando")
        : atividade === "agente" ? ((agentes.claude?.estado === "trabalhando" ? "Claude" : "Codex") + " trabalhando"
                                    + ((agentes.claude?.estado === "trabalhando" ? agentes.claude : agentes.codex)?.projeto ? "  ·  " + (agentes.claude?.estado === "trabalhando" ? agentes.claude : agentes.codex).projeto : ""))
        : atividade === "aviso" ? (aviso?.texto ?? "") : ""
    function abrirAjustes() { win.abrir(false); win.secao = "ajustes" }
    // mouse ou dedo: o último que tocou a ilha decide o comportamento (o dedo não tem "chegar perto")
    property bool modoToque: false
    property var mouseNoPalco: null
    property real dxToque: 0
    property real ultimoToque: 0        // o Qt também gera "mouse" a partir do toque: ignora logo depois

    readonly property color laranja: "#ff9f0a"
    readonly property color secundario: Qt.rgba(1, 1, 1, 0.6)

    // ---- componentes ------------------------------------------------------------------------------
    // um cartão em linha: bolinha ou ícone, e as partes (rótulo apagado, valor branco)
    component LinhaCartao: Row {
        property var dados: ({ partes: [] })
        spacing: 7
        Rectangle {
            visible: !!dados.ponto; anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 8; radius: 4; color: dados.ponto ?? "white"
        }
        Icone {
            visible: !!dados.icone; anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; nome: dados.icone ?? ""; cor: dados.cor ?? "white"
        }
        Repeater {
            model: dados.partes
            delegate: Row {
                required property var modelData
                required property int index
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                leftPadding: index > 0 ? 5 : 0
                Text { visible: text !== ""; text: modelData.r; color: Qt.rgba(1, 1, 1, 0.5); font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                Text { visible: text !== ""; text: modelData.v; color: Qt.rgba(1, 1, 1, 0.95); font.pixelSize: 13; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
    // imagem com cantos arredondados (capa de música, miniatura): a própria imagem desenhada com uma
    // máscara arredondada. Antes era ShadowedTexture lendo uma Image escondida, que com algumas
    // capas (KDE Connect) falhava ("No QSGTexture…") e travava a pintura da ilha.
    component Capa: Item {
        id: cp
        property url url
        property real raio: 8
        property bool borda: false
        property color fundo: "#1c1c1e"
        readonly property bool pronta: img.status === Image.Ready
        Rectangle { anchors.fill: parent; radius: cp.raio; color: cp.fundo; visible: !cp.pronta }
        Image {
            id: img
            anchors.fill: parent
            source: cp.url; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
            sourceSize: Qt.size(cp.width * 2, cp.height * 2)
            visible: false
        }
        MultiEffect {
            anchors.fill: parent; source: img; visible: cp.pronta
            maskEnabled: true; maskSource: mascara; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
        Item {
            id: mascara; anchors.fill: parent; visible: false; layer.enabled: true; layer.smooth: true
            Rectangle { anchors.fill: parent; radius: cp.raio; antialiasing: true }
        }
        Rectangle { anchors.fill: parent; radius: cp.raio; color: "transparent"; visible: cp.borda; border.width: 0.5; border.color: Qt.rgba(1, 1, 1, 0.14) }
    }
    // um app na tela Apps: ícone na cor do app sobre um quadrado suave, nome embaixo
    component BlocoApp: Rectangle {
        id: ba
        property var app
        width: 92; height: 86; radius: 16
        color: Qt.rgba(1, 1, 1, hba.hovered ? 0.11 : 0.045)
        border.width: hba.hovered ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.35)
        scale: tba.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Column {
            anchors.centerIn: parent; spacing: 8
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34; height: 34; radius: 10
                color: Qt.rgba(Qt.color(ba.app.cor).r, Qt.color(ba.app.cor).g, Qt.color(ba.app.cor).b, 0.18)
                Icone { anchors.centerIn: parent; width: 20; height: 20; nome: ba.app.icone; cor: ba.app.cor }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ba.app.nome; color: "white"; font.pixelSize: 11; font.weight: Font.Medium }
        }
        HoverHandler { id: hba }
        TapHandler { id: tba; onTapped: win.secao = ba.app.id }
    }
    component LinhaAjuste: Item {
        id: la
        property string rotulo
        property bool ligado: false
        signal alternado()
        width: parent ? parent.width : 0; height: 24
        Text { anchors.verticalCenter: parent.verticalCenter; text: la.rotulo; color: "white"; font.pixelSize: 12 }
        Rectangle {   // interruptor do Mac
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 18; radius: 9
            color: la.ligado ? "#30d158" : Qt.rgba(1, 1, 1, 0.18)
            Behavior on color { ColorAnimation { duration: 150 } }
            Rectangle {
                width: 14; height: 14; radius: 7; color: "white"; y: 2
                x: la.ligado ? parent.width - width - 2 : 2
                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }
        }
        TapHandler { onTapped: la.alternado() }
    }
    component ItemMenu: Rectangle {
        id: im
        property string rotulo
        property bool marcado: false
        signal clicado()
        width: parent ? parent.width : 0; height: 26; radius: 6
        color: him.hovered ? "#0a64d6" : "transparent"
        Icone { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 11; height: 11; nome: "check"; peso: "bold"; cor: "white"; visible: im.marcado }
        Text { x: 26; anchors.verticalCenter: parent.verticalCenter; text: im.rotulo; color: "white"; font.pixelSize: 13 }
        HoverHandler { id: him }
        TapHandler { onTapped: im.clicado() }
    }
    // texto do meio da pílula (onde no Mac fica a câmera): centralizado entre o ícone e o indicador
    component MeioCompacto: Text {
        property real esquerda: 0
        property real direita: 0
        property string texto
        property color cor: Qt.rgba(1, 1, 1, 0.88)
        x: esquerda; width: parent.width - esquerda - direita
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
        text: texto; color: cor
        font.pixelSize: 13; font.weight: Font.Medium
    }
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
    // botão redondo ao lado da ilha aberta. Mouse: reduzido, cresce conforme o cursor chega perto
    // (a curva do Dock) e mostra o nome ao parar em cima. Dedo: tamanho cheio, sem ampliação; segurar
    // mostra o nome. Fora o da página aberta, todos ficam esmaecidos.
    component Redondo: Item {
        id: rd
        property string glifo
        property string rotulo
        property string lado: "esq"     // onde aparece o nome: esq | dir | baixo
        property bool selecionado: false
        property real p: 0              // 0..1 (entrada)
        signal clicado()
        width: 44; height: 44
        // a mola para perto de 0 mas não em 0: abaixo de 3% some de vez (sobravam círculos apagados)
        opacity: p
        visible: p > 0.03
        readonly property real perto: {
            const m = win.mouseNoPalco
            if (win.modoToque || !m || !visible) return 0
            // centro na posição de descanso (o pai não sofre o deslocamento do botão)
            const c = rd.parent.mapToItem(palco, rd.x + width / 2, rd.y + height / 2), d = Math.hypot(m.x - c.x, m.y - c.y)
            return d >= 110 ? 0 : (Math.cos(Math.PI * d / 110) + 1) / 2
        }
        property real pertoSuave: perto
        Behavior on pertoSuave { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        readonly property real saida: win.modoToque ? 1 : pertoSuave     // 0 = encolhido junto da ilha
        readonly property real tamanho: 0.72 + 0.28 * saida
        // parado, o botão fica pequeno e apagado perto da ilha (sem encostar nela); com o mouse
        // chegando, desliza um pouco para fora, cresce e entra em foco
        transform: Translate {
            x: rd.lado === "esq" ? rd.recolhe : rd.lado === "dir" ? -rd.recolhe : 0
            y: rd.lado === "baixo" ? -rd.recolhe : 0
        }
        readonly property real recolhe: (1 - saida) * 8
        readonly property bool aceso: selecionado || hrd.hovered || trd.pressed
        Item {
            id: disco
            anchors.fill: parent
            scale: (0.4 + 0.6 * rd.p) * rd.tamanho * (trd.pressed ? 0.94 : 1)
            // recolhido fica mais apagado; saindo, acende
            opacity: 0.6 + 0.4 * rd.saida
            AreaDeVidro { anchors.fill: parent; raio: 22; contraste: true; visible: rd.visible }
            Rectangle {
                anchors.fill: parent; radius: 22
                color: Qt.rgba(0.06, 0.06, 0.07, 0.92)    // o mesmo vidro escuro da pílula
                border.width: 0.75; border.color: Qt.rgba(1, 1, 1, rd.selecionado ? 0.6 : 0.14)
            }
            Rectangle { anchors.fill: parent; radius: 22; color: Qt.rgba(1, 1, 1, hrd.hovered ? 0.10 : 0) }
            Icone {
                anchors.centerIn: parent; width: 18; height: 18; nome: rd.glifo
                cor: rd.aceso ? "white" : Qt.rgba(1, 1, 1, 0.42)
                Behavior on cor { ColorAnimation { duration: 150 } }
            }
        }
        HoverHandler { id: hrd; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onHoveredChanged: hovered ? atrasoDica.restart() : (atrasoDica.stop(), rd.dica = false) }
        TapHandler {
            id: trd
            onTapped: { rd.dica = false; rd.clicado() }
            onLongPressed: rd.dica = true          // dedo: segurar mostra o nome
            onPressedChanged: if (!pressed && win.modoToque) fimDica.restart()
        }
        property bool dica: false
        Timer { id: atrasoDica; interval: 550; onTriggered: rd.dica = true }
        Timer { id: fimDica; interval: 1200; onTriggered: rd.dica = false }
        Rectangle {   // o nome (tooltip)
            visible: rd.dica && rd.p > 0.9
            width: tdica.implicitWidth + 16; height: 24; radius: 7
            color: Qt.rgba(0.12, 0.12, 0.14, 0.96); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            x: rd.lado === "esq" ? -width - 6 : rd.lado === "dir" ? rd.width + 6 : (rd.width - width) / 2
            y: rd.lado === "baixo" ? rd.height + 6 : (rd.height - height) / 2
            Text { id: tdica; anchors.centerIn: parent; text: rd.rotulo; color: "white"; font.pixelSize: 12; font.weight: Font.Medium }
        }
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
        estado: win.aberta + "|" + win.atividade + "|" + win.secao + "|eq=" + win.eqReal + "|previa=" + win.emPrevia + "|toque=" + win.modoToque + "|mouse=" + (win.mouseNoPalco ? Math.round(win.mouseNoPalco.x) + "," + Math.round(win.mouseNoPalco.y) : "-") + "|cartao=" + win.cartaoMostrado + "|prontos=" + win.cartoesProntos.join(",")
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
            y: win.respiro
            AreaDeEntrada { anchors.fill: parent }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: (ev) => win.rolar(ev) }
            // dedo, na pílula fechada: segurar abre o menu dos cartões (o clique direito do dedo);
            // arrastar para o lado troca o cartão (parada) ou a música
            TapHandler {
                acceptedDevices: PointerDevice.TouchScreen
                enabled: !win.aberta
                onLongPressed: win.abrirAjustes()
            }
            DragHandler {
                target: null
                acceptedDevices: PointerDevice.TouchScreen
                enabled: !win.aberta
                yAxis.enabled: false
                onActiveTranslationChanged: win.dxToque = activeTranslation.x
                onActiveChanged: {
                    if (active || Math.abs(win.dxToque) < 36) { if (!active) win.dxToque = 0; return }
                    if (win.atividade === "") win.passarCartao(win.dxToque > 0 ? -1 : 1)
                    else if (win.player) win.dxToque > 0 ? win.player.Previous() : win.player.Next()
                    win.dxToque = 0
                }
            }
            readonly property real s: win.ombro(height)
            readonly property real r: Math.min(win.raio(height), height / 2, (width - 2 * s) / 2)

            // vidro escuro, o mesmo material do Dock e da Central (mais escuro que o Liquid Glass)
            AreaDeVidro { anchors.fill: parent; raio: win.raio(height); contraste: true }
            Rectangle {
                anchors.fill: parent
                radius: win.raio(height)
                color: Qt.rgba(0.06, 0.06, 0.07, win.aberta || win.arrastando ? 0.92 : 0.78)
                Behavior on color { ColorAnimation { duration: 200 } }
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            }

            // ---- compacta: [asa esquerda | câmera | asa direita] ----
            Item {
                id: compacta
                x: ilha.s; width: ilha.width - 2 * ilha.s; height: win.barra
                opacity: !win.aberta && !win.arrastando && ilha.height < win.barra + 8 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                readonly property real recuo: 5

                // parada: o cartão da vez, centralizado; troca subindo e esmaecendo
                Item {
                    id: ocioso
                    anchors.fill: parent
                    visible: win.atividade === ""
                    readonly property real larguraNatural: linhaOcioso.implicitWidth
                    Row {
                        id: linhaOcioso
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: deslizeCartao.y
                        opacity: deslizeCartao.o
                        spacing: 7
                        Rectangle {
                            visible: !!win.cartao.ponto; anchors.verticalCenter: parent.verticalCenter
                            width: 8; height: 8; radius: 4; color: win.cartao.ponto ?? "white"
                        }
                        Icone {
                            visible: !!win.cartao.icone; anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; nome: win.cartao.icone ?? ""; cor: win.cartao.cor ?? "white"
                        }
                        Repeater {
                            model: win.cartao.partes
                            delegate: Row {
                                required property var modelData
                                required property int index
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                leftPadding: index > 0 ? 5 : 0
                                Text {
                                    visible: text !== ""; text: modelData.r; color: Qt.rgba(1, 1, 1, 0.5)
                                    font.pixelSize: 12; font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: text !== ""; text: modelData.v; color: Qt.rgba(1, 1, 1, 0.95)
                                    font.pixelSize: 13; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                    QtObject { id: deslizeCartao; property real y: 0; property real o: 1 }
                    SequentialAnimation {
                        id: trocaCartao
                        ParallelAnimation {
                            NumberAnimation { target: deslizeCartao; property: "y"; to: -7; duration: 140; easing.type: Easing.InCubic }
                            NumberAnimation { target: deslizeCartao; property: "o"; to: 0; duration: 140 }
                        }
                        ScriptAction { script: { win.cartaoMostrado = win.cartaoAtual; deslizeCartao.y = 7 } }
                        ParallelAnimation {
                            NumberAnimation { target: deslizeCartao; property: "y"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                            NumberAnimation { target: deslizeCartao; property: "o"; to: 1; duration: 200 }
                        }
                    }
                }
                // música: capa à esquerda, equalizador na cor da capa à direita
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "musica"
                    Item {
                        id: capaCompacta
                        x: compacta.recuo; anchors.verticalCenter: parent.verticalCenter
                        width: win.barra - 6; height: width
                        Capa { anchors.fill: parent; raio: width / 2; url: win.player?.artUrl ?? ""; borda: true }
                    }
                    Equalizador {
                        id: eqCompacto
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 6
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.min(14, Math.max(6, win.barra - 10))
                        cor: win.tom; ativo: win.tocando
                    }
                    MeioCompacto {   // sem câmera no meio: o nome da música
                        esquerda: capaCompacta.x + capaCompacta.width + 8; direita: parent.width - eqCompacto.x + 8
                        texto: (win.player?.track ?? "") + (win.player?.artist ? "  ·  " + win.player.artist : "")
                    }
                }
                // timer: símbolo e contagem em laranja
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "timer"
                    Icone { x: compacta.recuo + 4; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; nome: "timer"; cor: win.laranja }
                    MeioCompacto { esquerda: 30; direita: 60; texto: "Timer"; cor: win.laranja }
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
                    MeioCompacto { esquerda: 30; direita: 78; texto: win.dl.andamento[0]?.nome ?? "" }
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
                    MeioCompacto { esquerda: 26; direita: 64; texto: "trabalhando" + (win.agentes[agenteCompacto.quem]?.projeto ? "  ·  " + win.agentes[agenteCompacto.quem].projeto : "") }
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

            // ---- prévia (mouse por cima da pílula) ----
            Item {
                id: previaVista
                anchors.fill: parent
                opacity: win.mostraPrevia && ilha.height > win.barra + 10 ? 1 : 0
                visible: opacity > 0
                // ao abrir, a prévia não fica esticada junto com a ilha: avança um pouco e some
                transformOrigin: Item.Top
                scale: win.aberta ? 1.06 : 1
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: win.aberta ? 110 : 160; easing.type: Easing.OutCubic } }
                // música: capa, título e artista, equalizador
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "musica"
                    Item {
                        id: capaPrevia
                        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44
                        Capa { anchors.fill: parent; raio: 10; url: win.player?.artUrl ?? "" }
                    }
                    Column {
                        x: capaPrevia.x + capaPrevia.width + 12; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 50; spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: win.player?.track ?? ""; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: win.player?.artist ?? ""; color: win.secundario; font.pixelSize: 12 }
                    }
                    Equalizador { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; height: 16; cor: win.tom; ativo: win.tocando }
                }
                // o resto: a atividade (se houver) e todos os cartões lado a lado
                Column {
                    id: previaConteudo
                    anchors.centerIn: parent
                    visible: win.atividade !== "musica"
                    spacing: 6
                    Text {
                        visible: win.atividade !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: win.resumoAtividade; color: "white"; font.pixelSize: 13; font.weight: Font.DemiBold
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16
                        Repeater {
                            model: win.cartoesProntos
                            delegate: LinhaCartao { required property string modelData; dados: win.dadosCartao(modelData) }
                        }
                        Text {
                            visible: !win.cartoesProntos.length
                            text: "Clique direito para escolher o que aparece aqui"; color: win.secundario; font.pixelSize: 12
                        }
                    }
                }
            }

            // ---- aberta ----
            Item {
                id: painel
                x: ilha.s + win.margem; width: ilha.width - 2 * ilha.s - 2 * win.margem
                y: 0; height: ilha.height - win.margem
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
                        // vindo da prévia a ilha já está grande: o conteúdo entra antes
                        PauseAnimation { duration: win.deUmaPrevia ? 90 : 157 }
                        NumberAnimation { target: painel; property: "opacity"; to: 1; duration: win.deUmaPrevia ? 260 : 293; easing.type: Easing.OutCubic }
                    }
                    NumberAnimation { target: desfoque; property: "blur"; from: win.deUmaPrevia ? 0.6 : 1; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1] }
                    NumberAnimation { target: painel; property: "scale"; from: win.deUmaPrevia ? 0.94 : 0.86; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1] }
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

                    height: win.paginaAtual.h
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
                                Capa { id: capa; anchors.fill: parent; raio: 56 * 0.19; url: win.player?.artUrl ?? ""; borda: true }
                                Icone { anchors.centerIn: parent; visible: !capa.pronta; width: 24; height: 24; nome: "music-note-simple"; cor: Qt.rgba(1, 1, 1, 0.4) }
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
                                MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: (ev) => { if (win.player) win.player.volume = Math.max(0, Math.min(1, win.player.volume + (ev.angleDelta.y > 0 ? 0.05 : -0.05))) } }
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
                                        Capa { anchors.fill: parent; raio: 10; url: arq.imagem ? arq.url : ""; visible: arq.imagem; fundo: "transparent" }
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

                    // ---------------- ajustes ----------------
                    Row {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "ajustes"
                        spacing: 16
                        Column {   // pílula e música
                            width: (parent.width - 16) / 2; spacing: 2
                            Text { text: "Na pílula"; color: win.secundario; font.pixelSize: 11; font.weight: Font.DemiBold; bottomPadding: 4 }
                            Repeater {
                                model: ["claude", "sistema", "clima"]
                                delegate: LinhaAjuste {
                                    required property string modelData
                                    rotulo: win.nomesCartoes[modelData] + (modelData === "claude" && !win.limitesClaude.length ? "  (sem login)" : "")
                                    ligado: ajustes.cartoes.split(",").indexOf(modelData) >= 0
                                    onAlternado: win.ligarCartao(modelData, !ligado)
                                }
                            }
                            LinhaAjuste {
                                rotulo: "Revezar a cada 10 s"
                                ligado: ajustes.cartaoFixo === ""
                                onAlternado: ajustes.cartaoFixo = ajustes.cartaoFixo ? "" : win.cartaoAtual
                            }
                            LinhaAjuste {
                                rotulo: "Letras das músicas"
                                ligado: ajustes.mostrarLetras
                                onAlternado: ajustes.mostrarLetras = !ajustes.mostrarLetras
                            }
                            Item { width: 1; height: 6 }
                            Text { text: "Cidade do clima"; color: win.secundario; font.pixelSize: 11; font.weight: Font.DemiBold; bottomPadding: 4 }
                            Rectangle {
                                width: parent.width; height: 26; radius: 7
                                color: Qt.rgba(1, 1, 1, 0.08); border.width: campoCidade.activeFocus ? 1 : 0; border.color: "#0a84ff"
                                TextInput {
                                    id: campoCidade
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter; clip: true
                                    color: "white"; font.pixelSize: 12; selectByMouse: true
                                    text: ajustes.cidade
                                    onAccepted: { ajustes.cidade = text.trim(); win.clima = ({}); if (text.trim()) win.ligarCartao("clima", true); focus = false }
                                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text && !parent.activeFocus; text: "ex.: São Paulo (Enter)"; color: Qt.rgba(1, 1, 1, 0.4); font.pixelSize: 12 }
                                }
                            }
                            Text {
                                width: parent.width; topPadding: 3; wrapMode: Text.WordWrap
                                text: win.clima.ok === false && ajustes.cidade ? "Não achei essa cidade ou estou sem internet."
                                      : "Clima do Open-Meteo: só a cidade sai daqui."
                                color: Qt.rgba(1, 1, 1, 0.4); font.pixelSize: 10
                            }
                        }
                        Column {   // atalhos e gestos
                            width: (parent.width - 16) / 2; spacing: 3
                            Text { text: "Atalhos e gestos"; color: win.secundario; font.pixelSize: 11; font.weight: Font.DemiBold; bottomPadding: 4 }
                            Repeater {
                                model: [
                                    ["Passar o mouse", "prévia"], ["Clique", "abre"], ["Rolar ↓ / ↑", "abre / fecha"],
                                    ["Dois dedos ↔", "troca cartão/música"], ["Shift + roda", "troca cartão/música"], ["Clique direito", "Ajustes"],
                                    ["Esc ou clicar fora", "fecha"], ["Arrastar arquivo ao topo", "Prateleira"],
                                    ["Dedo: tocar · segurar", "abre · Ajustes"], ["Dedo: arrastar ↔", "troca cartão/música"] ]
                                delegate: Item {
                                    required property var modelData
                                    width: parent.width; height: 18
                                    Text { text: modelData[0]; color: "white"; font.pixelSize: 11; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                    Text { anchors.right: parent.right; text: modelData[1]; color: win.secundario; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                                }
                            }
                        }
                    }

                    // ---------------- Apps (grade, a partir do registro) ----------------
                    Item {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "secoes"
                        ListView {
                            id: gradeApps
                            width: parent.width; height: 86 * 2 + 8
                            orientation: ListView.Horizontal
                            snapMode: ListView.SnapOneItem
                            highlightRangeMode: ListView.StrictlyEnforceRange
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: win.paginasGrade > 1
                            clip: true
                            model: win.paginasGrade
                            delegate: Grid {
                                required property int index
                                width: gradeApps.width; columns: 5; spacing: 8
                                Repeater {
                                    model: win.appsDaGrade.slice(index * win.porPaginaGrade, (index + 1) * win.porPaginaGrade)
                                    delegate: BlocoApp { required property var modelData; app: modelData }
                                }
                            }
                        }
                        // rolar troca de página: dois dedos para o lado ou a roda do mouse (a lista sozinha não
                        // recebe a rolagem aqui, como a pílula)
                        MouseArea {
                            anchors.fill: gradeApps; acceptedButtons: Qt.NoButton
                            property real acc: 0
                            onWheel: (ev) => {
                                const passo = v => v !== 0 && v % 120 === 0
                                // como no Mac: dedos para a esquerda (ou roda para baixo) vão para a próxima página
                                const lado = Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y)
                                const d = lado
                                          ? (passo(ev.angleDelta.x) || !ev.pixelDelta.x ? ev.angleDelta.x / 120 * 40 : ev.pixelDelta.x)
                                          : -(passo(ev.angleDelta.y) || !ev.pixelDelta.y ? ev.angleDelta.y / 120 * 40 : ev.pixelDelta.y)
                                acc += d
                                if (Math.abs(acc) >= 40) {
                                    gradeApps.currentIndex = Math.max(0, Math.min(win.paginasGrade - 1, gradeApps.currentIndex + (acc > 0 ? 1 : -1)))
                                    acc = 0
                                }
                            }
                        }
                        Row {   // bolinhas das páginas
                            visible: win.paginasGrade > 1
                            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                            spacing: 7
                            Repeater {
                                model: win.paginasGrade
                                delegate: Rectangle {
                                    required property int index
                                    width: 7; height: 7; radius: 3.5
                                    color: Qt.rgba(1, 1, 1, gradeApps.currentIndex === index ? 0.9 : 0.3)
                                    TapHandler { onTapped: gradeApps.currentIndex = index }
                                }
                            }
                        }
                    }

                    // ---------------- apps com arquivo próprio (apps/<id>/Pagina.qml) ----------------
                    // carregados só quando abertos; recebem a ilha em "ilha" para usar o que ela oferece
                    Repeater {
                        model: Registro.apps.filter(a => a.pagina !== "embutida")
                        delegate: Loader {
                            required property var modelData
                            anchors.fill: parent
                            active: win.secaoMostrada === modelData.id
                            source: Qt.resolvedUrl(modelData.pagina)
                            onLoaded: if (item.hasOwnProperty("ilha")) item.ilha = win
                        }
                    }
                }
            }
        }

        // a ilha aberta projeta uma sombra macia por cima dos botões recolhidos (eles ficam atrás
        // dela, com a borda da ilha "na frente" em vez de cortá-los)
        RectangularShadow {
            z: -0.5
            x: ilha.x; y: ilha.y; width: ilha.width; height: ilha.height
            radius: win.raio(ilha.height)
            blur: 18; spread: 0; offset.y: 3
            color: Qt.rgba(0, 0, 0, 0.4)
            opacity: palco.p
            visible: palco.p > 0.03
        }

        // ---- círculos ao lado (NotchQuickAccessView): os 5 atalhos (win.atalhos) — 2 à esquerda,
        //      2 à direita, 1 embaixo; 12 de distância, passo de 54 ----
        property real p: win.comBotoes && ilha.height > win.barra + 40 ? 1 : 0
        Behavior on p { SpringAnimation { spring: 3.5; damping: 0.42; epsilon: 0.01 } }
        readonly property real centroY: Math.max(18, 4 + 14)
        Column {
            id: colEsq
            z: -1     // atrás da ilha: recolhidos, ficam meio escondidos
            x: ilha.x - 12 - 44 + (1 - palco.p) * 14; y: 40; spacing: 10   // abaixo da barra (não tapa o menu)
            Repeater {
                model: win.atalhos.slice(0, 2)
                delegate: Redondo { required property string modelData; glifo: Registro.app(modelData).icone; rotulo: Registro.app(modelData).nome
                                    p: palco.p; selecionado: win.secao === modelData; onClicado: win.secao = modelData }
            }
        }
        Column {
            id: colDir
            z: -1
            x: ilha.x + ilha.width + 12 - (1 - palco.p) * 14; y: 40; spacing: 10
            Repeater {
                model: win.atalhos.slice(2, 4)
                delegate: Redondo { required property string modelData; glifo: Registro.app(modelData).icone; rotulo: Registro.app(modelData).nome; lado: "dir"
                                    p: palco.p; selecionado: win.secao === modelData; onClicado: win.secao = modelData }
            }
        }
        Redondo {
            anchors.horizontalCenter: ilha.horizontalCenter; y: ilha.y + ilha.height + 12 - (1 - palco.p) * 14
            id: botaoMusica
            z: -1
            glifo: Registro.app(win.atalhos[4]).icone; rotulo: Registro.app(win.atalhos[4]).nome; lado: "baixo"
            p: palco.p; selecionado: win.secao === win.atalhos[4]; onClicado: win.secao = win.atalhos[4]
            AreaDeEntrada { anchors.fill: parent; visible: win.comBotoes }
        }
        // os botões redondos recebem clique só com a ilha aberta; com mouse, a região passa um pouco
        // dos botões para eles sentirem o cursor chegando (clicar nessa folga fecha, como fora)
        readonly property real folga: win.modoToque ? 0 : 70
        AreaDeEntrada {
            x: colEsq.x - palco.folga; y: colEsq.y - palco.folga / 2; width: colEsq.width + palco.folga; height: colEsq.height + palco.folga
            visible: win.comBotoes
            z: -2     // atrás dos botões (z -1): só a folga em volta fecha
            TapHandler { onTapped: win.fechar() }
        }
        AreaDeEntrada {
            x: colDir.x; y: colDir.y - palco.folga / 2; width: colDir.width + palco.folga; height: colDir.height + palco.folga
            visible: win.comBotoes
            z: -2     // atrás dos botões (z -1): só a folga em volta fecha
            TapHandler { onTapped: win.fechar() }
        }
        AreaDeEntrada {
            x: botaoMusica.x - palco.folga; y: botaoMusica.y; width: botaoMusica.width + 2 * palco.folga; height: botaoMusica.height + palco.folga
            visible: win.comBotoes && !win.modoToque
            z: -2
            TapHandler { onTapped: win.fechar() }
        }
        // onde o mouse está (para a ampliação dos botões); só mouse e touchpad
        HoverHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onPointChanged: {
                if (Date.now() - win.ultimoToque < 1500) return
                win.mouseNoPalco = hovered ? point.position : null
                if (hovered) win.modoToque = false
            }
            onHoveredChanged: if (!hovered) win.mouseNoPalco = null
        }
    }

    // ---- interação --------------------------------------------------------------------------------
    // passar o mouse: abre depois de 250 ms; sair: fecha em 180 ms (só se abriu pelo mouse)
    HoverHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onHoveredChanged: {
            // parada (só cartões), passar o mouse não abre: o caminho até os menus passa por aqui
            if (hovered) { fimPrevia.stop(); if (!win.aberta && Date.now() - win.ultimoToque > 1500) atrasoPrevia.restart() }
            else { atrasoPrevia.stop(); fimPrevia.restart(); if (win.aberta && win.porHover) atrasoFechar.restart() }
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
    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad   // o toque não tem botão: dispararia
        onTapped: win.aberta && win.secao === "ajustes" ? win.fechar() : win.abrirAjustes()
    }
    // dedo na tela: a ilha passa para o modo toque
    PointHandler { acceptedDevices: PointerDevice.TouchScreen; onActiveChanged: if (active) { win.modoToque = true; win.ultimoToque = Date.now() } }
    // rolar: para baixo abre, para cima fecha; para o lado troca de música (touchpad) ou, com a
    // pílula parada, troca o cartão (no mouse: Shift + roda)
    // (WheelHandler não recebe a rolagem do Wayland aqui, nem do touchpad nem do mouse: a roda
    //  chega por um MouseArea sem botões na ilha, que chama esta função)
    property real acc: 0
    property real accX: 0
    function rolar(ev) {
            // roda de mouse (passos de 120): cada passo vale um gesto inteiro; touchpad: os pixels
            const passo = v => v !== 0 && v % 120 === 0
            const dy = passo(ev.angleDelta.y) || ev.pixelDelta.y === 0 ? ev.angleDelta.y / 120 * 24 : ev.pixelDelta.y
            const dx = passo(ev.angleDelta.x) || ev.pixelDelta.x === 0 ? ev.angleDelta.x / 120 * 24 : ev.pixelDelta.x
            const parada = win.atividade === "" && !win.aberta
            if (parada && (ev.modifiers & Qt.ShiftModifier)) {
                win.accX += dy !== 0 ? dy : (ev.angleDelta.x / 120 * 24)
                if (Math.abs(win.accX) >= 24) { win.passarCartao(win.accX > 0 ? -1 : 1); win.accX = 0 }
                return
            }
            if (Math.abs(dx) > Math.abs(dy) * 1.5) {
                win.accX += dx
                if (parada) { if (Math.abs(win.accX) >= 40) { win.passarCartao(win.accX > 0 ? -1 : 1); win.accX = 0 } return }
                if (Math.abs(win.accX) >= 40 && win.player) { win.accX > 0 ? win.player.Previous() : win.player.Next(); win.accX = 0 }
                return
            }
            win.acc += dy
            if (win.acc <= -16 && !win.aberta) { win.abrir(false); win.acc = 0 }
            else if (win.acc >= 16 && win.aberta) { win.fechar(); win.acc = 0 }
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
