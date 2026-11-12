// App "som": mixer ao vivo (módulo de áudio do Plasma, sem consultas). Abas Saídas/Entradas; cada
// aparelho é um cartão com o próprio volume e, embaixo, os apps que tocam (ou gravam) nele, cada um
// com volume (apps até 150%) e mudo. Tocar no ícone do aparelho o torna padrão; tocar no nome de
// um app mostra os outros aparelhos para onde mandar o som. Lista rola quando passa da altura.
// Filtros do Redrix não aparecem como aparelhos: o EQ dos alto-falantes vale como "Alto-falantes"
// e o microfone com ganho fica no lugar do microfone cru que ele usa.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.volume as Vol
import org.redrix.vidro
import "aparelhos.js" as Aparelhos

Item {
    id: pagina
    property var ilha: null
    property bool entradas: false     // aba
    readonly property real altura: Math.min(320, 34 + lista.contentHeight)
    readonly property color secundario: ilha ? ilha.secundario : Tema.textoSecundario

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
    readonly property var todosGravando: objetos(mGravando, mGravando.count)
    // filtros: EQ (sink virtual) -> aparelho onde ele toca; microfone cru -> microfone com ganho
    function saidaReal(i) {
        const s = todasSaidas.find(o => o.index === i)
        if (!s || !s.virtualDevice) return i
        const f = todosTocando.find(f => f.virtualStream && f.properties["node.link-group"] === s.properties["node.link-group"])
        return f ? f.deviceIndex : i
    }
    readonly property var crus: todosGravando.filter(f => f.virtualStream)
    function entradaReal(i) {
        const f = crus.find(f => f.deviceIndex === i)
        if (!f) return i
        const v = objetos(mEntradas, mEntradas.count).find(o => o.virtualDevice && o.properties["node.link-group"] === f.properties["node.link-group"])
        return v ? v.index : i
    }
    readonly property var saidas: todasSaidas.filter(o => !o.virtualDevice && o.name !== "auto_null" && !indisponivel(o))
    readonly property var microfones: {
        const c = crus.map(f => f.deviceIndex)
        return objetos(mEntradas, mEntradas.count).filter(o => !o.name.endsWith(".monitor") && !c.includes(o.index) && !indisponivel(o))
    }
    readonly property var tocando: todosTocando.filter(f => !f.virtualStream && f.properties["media.role"] !== "event"
                                                        && !String(f.properties["application.name"] ?? "").startsWith("speech-dispatcher"))
    readonly property var gravando: todosGravando.filter(f => !f.virtualStream && f.properties["stream.monitor"] !== "true")

    readonly property var aparelhos: entradas ? microfones : saidas
    // apps de um aparelho (os que estão num aparelho que não aparece vão para o padrão)
    function appsDe(o) {
        const lista = entradas ? gravando : tocando
        const real = entradas ? entradaReal : saidaReal
        const visiveis = aparelhos.map(a => a.index)
        return lista.filter(f => { const r = real(f.deviceIndex); return r === o.index || (o.default && !visiveis.includes(r)) })
    }

    function nomeAparelho(o) { return Aparelhos.nome(o) }
    function simbolo(o) { return Aparelhos.simbolo(o, entradas) }
    function nomeApp(f) { return f.properties["application.name"] || f.properties["application.process.binary"] || f.name }
    function iconeApp(f) { return f.properties["application.icon_name"] || String(f.properties["application.process.binary"] ?? "").toLowerCase() || "audio-x-generic" }

    // linha única: ícone, nome, trilho, valor, mudo
    component Linha: Item {
        id: lv
        required property var obj
        property bool aparelho: false
        property string nome
        property string simbolo
        property string iconeApp
        property int maximo: 100
        property bool podeMover: false
        signal tocouIcone()
        signal tocouNome()
        width: parent ? parent.width : 0; height: 34
        readonly property int vol: Math.round(obj.volume / Vol.PulseAudio.NormalVolume * 100)
        property int local: vol
        readonly property int mostrado: trilho.mexendo ? local : vol

        Rectangle {
            visible: lv.aparelho
            x: 0; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 13
            color: lv.obj.default ? Tema.azul : Qt.rgba(1, 1, 1, hic.hovered ? 0.2 : 0.12)
            Behavior on color { ColorAnimation { duration: 160 } }
            Icone { anchors.centerIn: parent; width: 14; height: 14; nome: lv.simbolo; cor: "white" }
            HoverHandler { id: hic }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: lv.tocouIcone() }
        }
        Kirigami.Icon {
            visible: !lv.aparelho
            x: 3; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20
            source: lv.iconeApp; fallback: "audio-x-generic"
            opacity: lv.obj.muted ? 0.4 : 1
        }
        Item {   // nome (app: toque abre para onde mandar o som)
            id: caixaNome
            x: 36; width: 150; height: parent.height
            Text {
                id: tn
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width - (seta.visible ? 14 : 0)); elide: Text.ElideRight
                text: lv.nome; color: lv.aparelho || !lv.obj.muted ? "white" : pagina.secundario
                font.pixelSize: Tema.chamada; font.weight: lv.aparelho ? Font.DemiBold : Font.Normal
            }
            Icone { id: seta; visible: lv.podeMover; x: tn.width + 4; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; nome: "caret-down"; peso: "bold"; cor: pagina.secundario }
            HoverHandler { id: hn; enabled: lv.podeMover; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: lv.podeMover; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: lv.tocouNome() }
        }
        Item {
            id: trilho
            x: caixaNome.x + caixaNome.width + 8; width: pct.x - x - 8; height: parent.height
            readonly property bool mexendo: arr.active || tq.pressed
            readonly property real p: lv.mostrado / lv.maximo
            opacity: lv.obj.muted ? 0.4 : 1
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Tema.realceForte }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter; height: 4; radius: 2
                width: Math.max(4, parent.width * Math.min(1, parent.p))
                color: lv.mostrado > 100 ? Tema.laranja : "white"
            }
            Rectangle {   // marca dos 100%
                visible: lv.maximo > 100
                x: parent.width * 100 / lv.maximo - 0.5; anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 8; color: Qt.rgba(1, 1, 1, 0.35)
            }
            function em(x) {
                let v = Math.round(Math.max(0, Math.min(1, x / width)) * lv.maximo)
                if (lv.maximo > 100 && Math.abs(v - 100) <= 4) v = 100   // encaixa nos 100%
                lv.local = v
                lv.obj.volume = Math.round(v / 100 * Vol.PulseAudio.NormalVolume)
                if (lv.obj.muted && v > 0) lv.obj.muted = false
            }
            DragHandler { id: arr; target: null; yAxis.enabled: false; onCentroidChanged: if (active) trilho.em(centroid.position.x) }
            TapHandler { id: tq; onTapped: (ev) => trilho.em(ev.position.x) }
        }
        Text {
            id: pct
            x: mudo.x - width - 8; width: 34; anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: lv.mostrado + "%"; font.pixelSize: Tema.subtitulo; font.features: { "tnum": 1 }
            color: lv.mostrado > 100 ? Tema.laranja : pagina.secundario
        }
        Rectangle {
            id: mudo
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 24; height: 24; radius: 12
            color: lv.obj.muted ? "white" : Qt.rgba(1, 1, 1, hmu.hovered ? 0.18 : 0.08)
            Icone {
                anchors.centerIn: parent; width: 12; height: 12
                nome: pagina.entradas ? (lv.obj.muted ? "microphone-slash" : "microphone") : (lv.obj.muted ? "speaker-x" : "speaker-high")
                cor: lv.obj.muted ? "black" : Qt.rgba(1, 1, 1, 0.8)
            }
            HoverHandler { id: hmu }
            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: lv.obj.muted = !lv.obj.muted }
        }
    }

    // abas
    Row {
        id: abas
        spacing: 4
        Repeater {
            model: [{ t: "Saídas", e: false, n: pagina.saidas.length }, { t: "Entradas", e: true, n: pagina.microfones.length }]
            Rectangle {
                required property var modelData
                readonly property bool atual: pagina.entradas === modelData.e
                height: 24; radius: 12; width: ta.implicitWidth + 22
                color: atual ? Tema.realceForte : Qt.rgba(1, 1, 1, ha.hovered ? 0.08 : 0)
                Text {
                    id: ta; anchors.centerIn: parent
                    text: modelData.t + (modelData.n > 1 ? "  " + modelData.n : "")
                    color: parent.atual ? "white" : pagina.secundario; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold
                }
                HoverHandler { id: ha }
                TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: { pagina.entradas = modelData.e; lista.contentY = 0 } }
            }
        }
    }

    Flickable {
        id: lista
        y: 34; width: parent.width; height: parent.height - y
        contentHeight: grupos.implicitHeight
        interactive: contentHeight > height; clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: grupos
            width: parent.width; spacing: 6
            Repeater {
                model: pagina.aparelhos
                Squircle {   // um aparelho e os apps nele
                    id: grupo
                    required property var modelData
                    readonly property var apps: pagina.appsDe(modelData)
                    width: grupos.width; radius: 16; color: Tema.realceSutil
                    height: col.implicitHeight + 8
                    property var movendo: null       // app com a escolha de aparelho aberta
                    Column {
                        id: col
                        x: 8; y: 4; width: parent.width - 16
                        Linha {
                            obj: grupo.modelData; aparelho: true
                            nome: pagina.nomeAparelho(grupo.modelData); simbolo: pagina.simbolo(grupo.modelData)
                            onTocouIcone: grupo.modelData.default = true
                        }
                        Repeater {
                            model: grupo.apps
                            Column {
                                id: app
                                required property var modelData
                                width: col.width
                                Linha {
                                    obj: app.modelData; nome: pagina.nomeApp(app.modelData); iconeApp: pagina.iconeApp(app.modelData)
                                    maximo: pagina.entradas ? 100 : 150; podeMover: pagina.aparelhos.length > 1
                                    onTocouNome: grupo.movendo = grupo.movendo === app.modelData ? null : app.modelData
                                }
                                Flow {   // para onde mandar o som deste app
                                    visible: grupo.movendo === app.modelData
                                    x: 36; width: parent.width - 36; spacing: 6; bottomPadding: 6
                                    Repeater {
                                        model: parent.visible ? pagina.aparelhos.filter(o => o.index !== grupo.modelData.index) : []
                                        Rectangle {
                                            required property var modelData
                                            height: 24; radius: 12; width: td.implicitWidth + 32
                                            color: Qt.rgba(1, 1, 1, hd.hovered ? 0.18 : 0.10)
                                            Icone { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 11; height: 11; nome: pagina.simbolo(modelData); cor: "white" }
                                            Text { id: td; x: 24; anchors.verticalCenter: parent.verticalCenter; text: pagina.nomeAparelho(modelData); color: "white"; font.pixelSize: Tema.subtitulo }
                                            HoverHandler { id: hd }
                                            TapHandler {
                                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                                onTapped: { app.modelData.deviceIndex = modelData.index; grupo.movendo = null }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
