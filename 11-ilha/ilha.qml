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
import "apps/comum"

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
    // pílula; aberta, concêntrica com os cartões das páginas (16) a 22 da borda: 16 + 22
    function raio(h) { return Math.min(h / 2, 38) }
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
    readonly property string atividade: aviso ? "aviso" : timerAtivo ? "timer" : pomodoro.fase !== "" ? "foco" : baixando ? "download" : tocando ? "musica"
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
    // um app pode informar a altura do próprio conteúdo (propriedade "altura" da página, ex. por aba);
    // senão vale a do registro
    property real alturaDoApp: 0
    property string donoDaAltura: ""   // a página que definiu alturaDoApp (só ela a desfaz)
    readonly property var paginaAtual: {
        const p = paginas[secaoMostrada] ?? paginas.secoes
        return alturaDoApp > 0 ? { w: p.w, h: alturaDoApp } : p
    }
    readonly property real largAberta: paginaAtual.w + 2 * margem
    readonly property real altAberta: 36 + 12 + paginaAtual.h + margem

    // ---- tela Apps: a grade sai do registro, 10 por página (5 × 2), com bolinhas se passar ----
    readonly property var appsDaGrade: Registro.daGrade(ajustes.appsOcultos.split(","))
    readonly property int porPaginaGrade: 10
    readonly property int paginasGrade: Math.max(1, Math.ceil(appsDaGrade.length / porPaginaGrade))
    readonly property real alturaGrade: paginasGrade > 1 ? 86 * 2 + 8 + 18 : appsDaGrade.length > 5 ? 86 * 2 + 8 : 86
    // troca de página da grade: o touchpad leva a página junto com os dedos (1:1, no sentido de
    // qualquer lista: com rolagem natural, dedos para a direita trazem a página da esquerda) e, ao
    // soltar, ela completa se passou de 25% ou se o gesto foi rápido, senão volta; a roda troca uma
    // página por passo (120)
    property int paginaGrade: 0           // a página em que a grade está (ou para onde vai)
    property int gradeInicio: 0           // página onde o gesto começou
    onPaginasGradeChanged: if (paginaGrade >= paginasGrade) irParaPagina(paginasGrade - 1)
    property real accRoda: 0
    property var amostras: []             // [{t, d}] dos últimos eventos, para a velocidade
    function irParaPagina(n) {
        n = Math.max(0, Math.min(paginasGrade - 1, n))
        paginaGrade = n
        assentar.stop(); assentar.to = n * gradeApps.width; assentar.start()
    }
    function rolarGrade(ev) {
        if (paginasGrade < 2) return
        const px = ev.pixelDelta
        if (ev.phase === Qt.ScrollEnd) { if (fimGesto.running) assentarGrade(); return }   // dedos soltaram
        if (ev.phase === Qt.ScrollBegin) return
        if (ev.phase === Qt.ScrollMomentum) return
        if (ev.phase === Qt.NoScrollPhase) {   // roda (sem fases; o touchpad tem): um passo, uma página
            fimGesto.stop()
            const a = Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y) ? ev.angleDelta.x : ev.angleDelta.y
            accRoda += a
            if (Math.abs(accRoda) >= 120) {
                irParaPagina(paginaGrade + (accRoda > 0 ? -1 : 1))
                accRoda = 0
            }
            return
        }
        const d = Math.abs(px.x) >= Math.abs(px.y) ? px.x : px.y
        if (!fimGesto.running || ev.phase === Qt.ScrollBegin) {   // começo do gesto
            assentar.stop(); amostras = []
            gradeInicio = paginaGrade
        }
        const max = (paginasGrade - 1) * gradeApps.width
        gradeApps.contentX = Math.max(0, Math.min(max, gradeApps.contentX - d))
        const t = Date.now()
        amostras = amostras.filter(a => t - a.t < 100).concat([{ t: t, d: -d }])
        fimGesto.restart()
    }
    function assentarGrade(vDedo) {   // vDedo: velocidade do dedo na tela (px/ms); sem ela, a do touchpad
        fimGesto.stop()
        const w = gradeApps.width, pos = gradeApps.contentX / w, t = Date.now()
        // velocidade dos últimos 100 ms (px/ms, no sentido do contentX)
        const rec = amostras.filter(a => t - a.t < 100)
        const v = vDedo !== undefined ? vDedo : rec.length ? rec.reduce((s, a) => s + a.d, 0) / Math.max(30, t - rec[0].t) : 0
        amostras = []
        let alvo
        if (Math.abs(v) > 0.5) alvo = v > 0 ? Math.floor(pos) + 1 : Math.ceil(pos) - 1
        else alvo = pos >= gradeInicio ? Math.floor(pos + 0.75) : Math.ceil(pos - 0.75)
        irParaPagina(alvo)
    }
    // botões laterais: esquerda (2), direita (2), embaixo (1), escolhidos nos ajustes
    // escolhidos em Ajustes › Apps (até 5, pode ser menos); sem escolha, o padrão do registro
    readonly property var atalhos: ajustes.atalhosLaterais === "" ? Registro.atalhosPadrao
                                   : ajustes.atalhosLaterais.split(",").filter(id => id === "-" || Registro.app(id)).filter(id => id !== "-").slice(0, 5)
    readonly property var registro: Registro     // para os apps (Ajustes lista todos)
    function alternarAtalho(id) {
        let l = atalhos.slice()
        if (l.indexOf(id) >= 0) l = l.filter(x => x !== id)
        else { if (l.length >= 5) l.shift(); l.push(id) }
        ajustes.atalhosLaterais = l.length ? l.join(",") : "-"     // "-" = nenhum botão
    }
    function alternarOculto(id) {
        let l = ajustes.appsOcultos.split(",").filter(x => x)
        l = l.indexOf(id) >= 0 ? l.filter(x => x !== id) : l.concat([id])
        ajustes.appsOcultos = l.join(",")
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
    // Top, como o Dock e a barra: um app em tela cheia fica por cima (no Overlay a ilha cobria o app)
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    LayerShell.Window.activateOnShow: false

    // aberta por clique: fecha ao clicar fora (a janela perde o foco) ou com Esc
    onActiveChanged: if (!active && aberta && !porHover) fechar()
    Shortcut { sequence: "Escape"; onActivated: win.fechar() }

    Mpris.Mpris2Model { id: mpris }
    // Escolha do player: o "atual" do Plasma pula entre players parecidos (o mesmo vídeo do PC chega
    // duas vezes pelo KDE Connect, um com capa e outro sem, e a ordem deles muda). Aqui vale o melhor:
    // tocando > deste computador > com capa > com artista; só troca quando aparece um MELHOR.
    Instantiator {
        id: players
        model: mpris
        delegate: QtObject {
            required property var model
            required property int index
            readonly property bool remoto: model.desktopEntry === "org.kde.kdeconnect.app"
            readonly property int nota: (model.playbackStatus === Mpris.PlaybackStatus.Playing ? 100 : 0)
                                      + (remoto ? 0 : 20) + (model.artUrl ? 10 : 0) + (model.artist ? 5 : 0)
            onNotaChanged: escolha.restart()
        }
        onObjectAdded: escolha.restart()
        onObjectRemoved: escolha.restart()
    }
    Timer {
        id: escolha; interval: 300
        onTriggered: {
            let melhor = -1, notaMelhor = -1, notaAtual = -1
            for (let i = 0; i < players.count; i++) {
                const o = players.objectAt(i); if (!o) continue
                if (o.index === mpris.currentIndex) notaAtual = o.nota
                if (o.nota > notaMelhor) { notaMelhor = o.nota; melhor = o.index }
            }
            if (melhor >= 0 && notaMelhor > notaAtual) mpris.currentIndex = melhor
        }
    }
    readonly property bool playerRemoto: {
        for (let i = 0; i < players.count; i++) { const o = players.objectAt(i); if (o && o.index === mpris.currentIndex) return o.remoto }
        return false
    }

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
        property int pomodoroFoco: 25
        property int pomodoroPausa: 5
        property int lembreteAgua: 0                      // minutos; 0 = desligado
        property int lembretePostura: 0
        property string servidor: ""                      // aparelho do Tailscale marcado como servidor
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
    // o que os apps (apps/<id>/Pagina.qml) usam da ilha além das propriedades
    property alias modeloPrateleira: prateleira
    property alias config: ajustes
    property alias relogio: timer
    Component.onCompleted: {
        cartaoMostrado = cartaoAtual
        rodarComando("systemctl --user kill -s HUP ilha-dados.service")   // pede downloads e agentes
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
            else if (atividade === "foco") secao = "foco"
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
    // agentes e downloads chegam do dados.py (ilha-dados.service) pelo DBus, só quando mudam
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
        connectedSources: (win.aberta && (win.secao === "sistema" || win.secao === "rede")) || (win.atividade === "" && win.cartaoMostrado === "sistema") || (win.emPrevia && win.cartoesProntos.indexOf("sistema") >= 0)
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
    property real dlHora: 0
    function receberDownloads(texto) {
        {
            try {
                const d = JSON.parse(texto), antes = win.dl
                const agora = Date.now(), dt = Math.max(0.5, (agora - (win.dlHora || agora - 1000)) / 1000); win.dlHora = agora
                const taxa = {}
                for (const a of d.andamento) taxa[a.nome] = Math.max(0, (a.bytes - (win.dlBytes[a.nome] ?? a.bytes)) / dt)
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
            return { icone: clima.icone ?? "cloud", cor: quente ? "#ffd60a" : Tema.rotulo,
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
        : atividade === "foco" ? (pomodoro.fase === "foco" ? "Foco" : "Pausa") + "  ·  " + mmss(pomodoro.restante)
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

    // ---- Foco (Pomodoro): blocos de foco com o Não Perturbe ligado (foco.service) e pausas ----
    QtObject {
        id: pomodoro
        property string fase: ""          // "" | foco | pausa
        property int restante: 0
        property int ciclos: 0            // blocos de foco completos hoje (nesta sessão)
        readonly property int minFoco: ajustes.pomodoroFoco
        readonly property int minPausa: ajustes.pomodoroPausa
        function comecar() { fase = "foco"; restante = minFoco * 60; win.rodarComando("systemctl --user start foco.service") }
        function parar() { if (fase === "foco") win.rodarComando("systemctl --user stop foco.service"); fase = ""; restante = 0 }
        function proxima() {
            if (fase === "foco") {
                ciclos++; win.rodarComando("systemctl --user stop foco.service")
                fase = "pausa"; restante = minPausa * 60
                win.avisar("Pausa de " + minPausa + " min", "#30d158", 6000, 2); win.aviso.secao = "foco"
            } else { fase = ""; restante = 0; win.avisar("Pausa terminou", "#bf5af2", 6000, 2); win.aviso.secao = "foco" }
        }
    }
    Timer { interval: 1000; repeat: true; running: pomodoro.fase !== ""; onTriggered: { pomodoro.restante--; if (pomodoro.restante <= 0) pomodoro.proxima() } }
    property alias pomodoro: pomodoro

    // ---- Lembretes: água e postura, de tempos em tempos (0 = desligado) ----
    property int coposHoje: 0
    property string diaCopos: ""
    function bebiAgua() { const d = new Date().toDateString(); if (diaCopos !== d) { diaCopos = d; coposHoje = 0 } coposHoje++ }
    Timer {
        interval: Math.max(1, ajustes.lembreteAgua) * 60000; repeat: true; running: ajustes.lembreteAgua > 0
        onTriggered: { win.avisar("Hora de beber água", "#64d2ff", 8000, 1); win.aviso.secao = "lembretes" }
    }
    Timer {
        interval: Math.max(1, ajustes.lembretePostura) * 60000; repeat: true; running: ajustes.lembretePostura > 0
        onTriggered: { win.avisar("Ajuste a postura", "#ff9f0a", 8000, 1); win.aviso.secao = "lembretes" }
    }
    P5S.DataSource { id: execGeral; engine: "executable"; onNewData: (f) => disconnectSource(f) }
    function rodarComando(cmd) { execGeral.connectSource(cmd + " #" + Date.now()) }

    readonly property color laranja: Tema.laranja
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
                Text { visible: text !== ""; text: modelData.r; color: Qt.rgba(1, 1, 1, 0.5); font.pixelSize: Tema.chamada; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                Text { visible: text !== ""; text: modelData.v; color: Qt.rgba(1, 1, 1, 0.95); font.pixelSize: Tema.corpo; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
    // um app na tela Apps: ícone na cor do app sobre um quadrado suave, nome embaixo
    component BlocoApp: Squircle {
        id: ba
        property var app
        width: 92; height: 86; radius: 16
        color: Qt.rgba(1, 1, 1, hba.hovered ? 0.11 : 0.045)
        border.width: hba.hovered ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.35)
        scale: tba.pressed ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Column {
            anchors.centerIn: parent; spacing: 8
            Squircle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 34; height: 34; radius: 10
                color: Qt.rgba(Qt.color(ba.app.cor).r, Qt.color(ba.app.cor).g, Qt.color(ba.app.cor).b, 0.18)
                Icone { anchors.centerIn: parent; width: 20; height: 20; nome: ba.app.icone; cor: ba.app.cor }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: ba.app.nome; color: "white"; font.pixelSize: Tema.subtitulo; font.weight: Font.Medium }
        }
        HoverHandler { id: hba }
        TapHandler { id: tba; onTapped: win.secao = ba.app.id }
    }
    component ItemMenu: Rectangle {
        id: im
        property string rotulo
        property bool marcado: false
        signal clicado()
        width: parent ? parent.width : 0; height: 26; radius: 6
        color: him.hovered ? Tema.azulSelecao : "transparent"
        Icone { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 11; height: 11; nome: "check"; peso: "bold"; cor: "white"; visible: im.marcado }
        Text { x: 26; anchors.verticalCenter: parent.verticalCenter; text: im.rotulo; color: "white"; font.pixelSize: Tema.corpo }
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
        font.pixelSize: Tema.corpo; font.weight: Font.Medium
    }
    // botão de ícone do topo: 28×28, glifo 12, branco 0,55 (selecionado: branco com placa 0,12)
    component BotaoTopo: Rectangle {
        id: bt
        property string glifo
        property bool ligado: false
        signal clicado()
        width: 28; height: 28; radius: 14   // círculo: folga de ~8 até a curva do canto (38)
        color: ligado ? Tema.realceMedio : hbt.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent"
        scale: tbt.pressed ? 0.965 : hbt.hovered ? 1.022 : 1
        Behavior on scale { SpringAnimation { spring: 4; damping: 0.7 } }
        Icone { anchors.centerIn: parent; width: 14; height: 14; nome: bt.glifo; peso: "bold"; cor: bt.ligado ? "white" : Tema.textoSecundario }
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
            color: Qt.rgba(0.12, 0.12, 0.14, 0.96); border.width: 1; border.color: Tema.contorno
            x: rd.lado === "esq" ? -width - 6 : rd.lado === "dir" ? rd.width + 6 : (rd.width - width) / 2
            y: rd.lado === "baixo" ? rd.height + 6 : (rd.height - height) / 2
            Text { id: tdica; anchors.centerIn: parent; text: rd.rotulo; color: "white"; font.pixelSize: Tema.chamada; font.weight: Font.Medium }
        }
    }

    // equalizador (NotchEqualizerBars.swift): barras com envelope no centro, onda cossenoide
    // níveis reais (eq.py); vazio ou velho (> 0,4 s) = animação sintética
    property var eqNiveis: []
    property real eqHora: 0
    // o equalizador real ouve o áudio deste computador: mídia de outro aparelho (KDE Connect) não
    // passa por aqui, então usa a animação própria
    readonly property bool eqReal: eqNiveis.length === 7 && eqAgora - eqHora < 400 && !playerRemoto
    property real eqAgora: 0
    Timer { interval: 200; repeat: true; running: win.tocando; onTriggered: win.eqAgora = Date.now() }
    ServicoDBus {
        nome: "org.redrix.Ilha"
        estado: win.aberta + "|" + win.atividade + "|" + win.secao + "|eq=" + win.eqReal + "|previa=" + win.emPrevia + "|toque=" + win.modoToque + "|mouse=" + (win.mouseNoPalco ? Math.round(win.mouseNoPalco.x) + "," + Math.round(win.mouseNoPalco.y) : "-") + "|cartao=" + win.cartaoMostrado + "|prontos=" + win.cartoesProntos.join(",") + "|grade=" + win.paginaGrade
        onChamada: (tipo, valor, texto) => {
            if (tipo === "eq") { win.eqNiveis = texto.split(",").map(Number); win.eqHora = Date.now() }
            else if (tipo === "downloads") win.receberDownloads(texto)
            else if (tipo === "agentes") { try { win.atualizarAgentes(JSON.parse(texto)) } catch (e) {} }
            else if (tipo === "alternar") win.aberta ? win.fechar() : win.abrir(false)     // atalho de teclado
            else if (tipo === "abrir") { win.abrir(false); win.secao = texto }       // abre num app (Central › Som › Mixer)
        }
    }
    // liga o eq.py só com música tocando
    P5S.DataSource { id: execEq; engine: "executable"; onNewData: (f) => disconnectSource(f) }
    onTocandoChanged: execEq.connectSource("systemctl --user " + (tocando ? "start" : "stop") + " redrix-eq.service #" + Date.now())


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
            Squircle {
                anchors.fill: parent
                radius: win.raio(height)
                color: Qt.rgba(0.06, 0.06, 0.07, win.aberta || win.arrastando ? 0.92 : 0.78)
                Behavior on color { ColorAnimation { duration: 200 } }
                border.width: 1; border.color: Tema.contorno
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
                                    font.pixelSize: Tema.chamada; font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: text !== ""; text: modelData.v; color: Qt.rgba(1, 1, 1, 0.95)
                                    font.pixelSize: Tema.corpo; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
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
                        Capa { anchors.fill: parent; raio: width / 2; url: win.player?.artUrl ?? ""; borda: true; iconeVazio: "music-note-simple" }
                    }
                    Equalizador { ilha: win;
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
                // foco (Pomodoro): roxo no foco, verde na pausa
                Item {
                    anchors.fill: parent
                    visible: win.atividade === "foco"
                    readonly property color cor: pomodoro.fase === "foco" ? "#bf5af2" : Tema.verde
                    Icone { x: compacta.recuo + 4; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; nome: pomodoro.fase === "foco" ? "brain" : "coffee"; cor: parent.cor }
                    MeioCompacto { esquerda: 30; direita: 60; texto: pomodoro.fase === "foco" ? "Foco" : "Pausa"; cor: parent.cor }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: win.mmss(pomodoro.restante); color: parent.cor
                        font.pixelSize: Math.min(16, win.barra - 12); font.weight: Font.Medium; font.features: { "tnum": 1 }
                    }
                }
                // baixando: seta azul à esquerda, velocidade à direita (Vorssaint)
                Item {
                    id: dlCompacto
                    anchors.fill: parent
                    visible: win.atividade === "download"
                    // #47: balanço num relógio de 30 quadros/s (animação solta redesenhava a ilha inteira a cada
                    // quadro do monitor); o deslocamento vai na âncora, que o y de item ancorado não mexe
                    Icone {
                        id: setaDl
                        property real t: 0
                        x: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2 * Math.cos(2 * Math.PI * t / 1.2)
                        width: 14; height: 14; nome: "download-simple"; cor: Tema.azul
                        Timer { interval: 33; repeat: true; running: dlCompacto.visible; onTriggered: setaDl.t += 0.033 }
                    }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: { let t = 0; for (const k in win.dlTaxa) t += win.dlTaxa[k]; return win.bytes(t, true) }
                        color: Tema.azul; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                    }
                    MeioCompacto { esquerda: 30; direita: 78; texto: win.dl.andamento[0]?.nome ?? "" }
                }
                // agente trabalhando: marca pulsando + tempo
                Item {
                    id: agenteCompacto
                    anchors.fill: parent
                    visible: win.atividade === "agente"
                    readonly property string quem: win.agentes.claude?.estado === "trabalhando" ? "claude" : "codex"
                    // #47: pulso num relógio de 30 quadros/s (a animação solta custava ~10% de um núcleo,
                    // somando a ilha e o KWin, enquanto um agente trabalhava)
                    Rectangle {
                        id: pontoAgente
                        property real t: 0
                        x: compacta.recuo + 4; anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 5; color: win.tintas[agenteCompacto.quem]
                        opacity: 0.675 + 0.325 * Math.cos(2 * Math.PI * t / 1.3)
                        Timer { interval: 33; repeat: true; running: agenteCompacto.visible; onTriggered: pontoAgente.t += 0.033 }
                    }
                    Text {
                        anchors.right: parent.right; anchors.rightMargin: compacta.recuo + 2; anchors.verticalCenter: parent.verticalCenter
                        text: agenteCompacto.quem === "claude" ? "Claude" : "Codex"; color: win.tintas[agenteCompacto.quem]
                        font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold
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
                        font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold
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
                        Capa { anchors.fill: parent; raio: 10; url: win.player?.artUrl ?? ""; iconeVazio: "music-note-simple" }
                    }
                    Column {
                        x: capaPrevia.x + capaPrevia.width + 12; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 50; spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: win.player?.track ?? ""; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: win.player?.artist ?? ""; color: win.secundario; font.pixelSize: Tema.chamada }
                    }
                    Equalizador { ilha: win; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; height: 16; cor: win.tom; ativo: win.tocando }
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
                        text: win.resumoAtividade; color: "white"; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold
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
                            text: "Clique direito para escolher o que aparece aqui"; color: win.secundario; font.pixelSize: Tema.chamada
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
                layer.enabled: desfoque.blur > 0.01 && painel.opacity > 0.01   // invisível, a camada não tem textura (erro + queda)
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
                    y: 8; height: 28; spacing: 6
                    BotaoTopo { glifo: "squares-four"; ligado: win.secao === "secoes"; onClicado: win.secao = (win.secao === "secoes" ? (win.temMusica ? "musica" : "timer") : "secoes") }
                }
                Row {
                    anchors.right: parent.right; y: 8; spacing: 6
                    BotaoTopo { visible: win.secaoMostrada === "prateleira" && prateleira.count > 0; glifo: "trash"; onClicado: { prateleira.clear(); win.salvarPrateleira() } }
                    BotaoTopo { visible: win.secaoMostrada === "musica" && win.temMusica; glifo: "quotes"; ligado: ajustes.mostrarLetras; onClicado: ajustes.mostrarLetras = !ajustes.mostrarLetras }
                    BotaoTopo { glifo: "caret-up"; onClicado: win.fechar() }
                }

                Item {
                    id: corpo
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 36 + 12 }

                    height: win.paginaAtual.h
                    // ---------------- Apps (grade, a partir do registro) ----------------
                    Item {
                        anchors.fill: parent
                        visible: win.secaoMostrada === "secoes"
                        // páginas lado a lado num Flickable (o ListView pulava de página enquanto a ilha
                        // abria: a largura anima e ele reposicionava os itens)
                        Flickable {
                            id: gradeApps
                            width: parent.width; height: 86 * 2 + 8
                            contentWidth: width * win.paginasGrade; contentHeight: height
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: win.paginasGrade > 1
                            clip: true
                            // o dedo na tela: arrasta junto e, ao soltar, assenta como o touchpad
                            onMovementStarted: { assentar.stop(); win.gradeInicio = win.paginaGrade }
                            onFlickStarted: { const v = horizontalVelocity / 1000; cancelFlick(); win.assentarGrade(v) }
                            onMovementEnded: if (!assentar.running) win.assentarGrade(0)
                            onWidthChanged: if (!assentar.running && !moving) contentX = win.paginaGrade * width
                            Row {
                                Repeater {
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
                            }
                        }
                        NumberAnimation { id: assentar; target: gradeApps; property: "contentX"; duration: 220; easing.type: Easing.OutCubic }
                        // rolar troca de página (a lista sozinha não recebe a rolagem aqui, como a pílula)
                        MouseArea {
                            anchors.fill: gradeApps; acceptedButtons: Qt.NoButton
                            onWheel: (ev) => win.rolarGrade(ev)
                        }
                        Timer { id: fimGesto; interval: 120; onTriggered: win.assentarGrade() }
                        Row {   // bolinhas das páginas
                            visible: win.paginasGrade > 1
                            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                            spacing: 7
                            Repeater {
                                model: win.paginasGrade
                                delegate: Rectangle {
                                    required property int index
                                    width: 7; height: 7; radius: 3.5
                                    color: Qt.rgba(1, 1, 1, Math.round(gradeApps.contentX / Math.max(1, gradeApps.width)) === index ? 0.9 : 0.3)
                                    TapHandler { onTapped: win.irParaPagina(index) }
                                }
                            }
                        }
                    }

                    // ---------------- os apps (apps/<id>/Pagina.qml) ----------------
                    // carregados só quando abertos; recebem a ilha em "ilha" para usar o que ela oferece
                    Repeater {
                        model: Registro.apps.filter(a => a.pagina !== "embutida")
                        delegate: Loader {
                            required property var modelData
                            anchors.fill: parent
                            active: win.secaoMostrada === modelData.id
                            // a ilha entra como propriedade inicial: as ligações da página já nascem com ela
                            Component.onCompleted: setSource(Qt.resolvedUrl(modelData.pagina), { ilha: win })
                            // a página que sai não desfaz a altura da que entrou (a ordem dos sinais varia)
                            onLoaded: if (item.altura !== undefined) { win.donoDaAltura = modelData.id; win.alturaDoApp = Qt.binding(() => item ? item.altura : 0) }
                            onActiveChanged: if (!active && win.donoDaAltura === modelData.id) { win.donoDaAltura = ""; win.alturaDoApp = 0 }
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
            visible: win.atalhos.length > 4 && p > 0.03
            glifo: win.atalhos.length > 4 ? Registro.app(win.atalhos[4]).icone : ""; rotulo: win.atalhos.length > 4 ? Registro.app(win.atalhos[4]).nome : ""; lado: "baixo"
            p: palco.p; selecionado: win.secao === win.atalhos[4]; onClicado: win.secao = win.atalhos[4]
            AreaDeEntrada { anchors.fill: parent; visible: win.comBotoes && botaoMusica.visible }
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
