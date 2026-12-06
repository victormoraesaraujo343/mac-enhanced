// Confirmação de desinstalar um app no Apps (#59): confirmar → trabalhando → some, ou o erro.
// O que aparece vem do acoes.py previa: de onde o app é, o que sai junto e quem precisa dele.
import QtQuick
import org.kde.kirigami as Kirigami
import org.redrix.vidro

Item {
    id: conf
    required property var pedir            // pedir(comando, arquivo, extra, função)
    property bool aberta: false
    property string passo: "confirmar"     // confirmar | presa | trabalhando | erro
    property var app: null
    property var previa: null
    property string erro: ""
    property bool dados: false             // apagar também os dados
    property int foco: 0                   // botão do teclado (0 = o da esquerda)
    readonly property bool trabalhando: aberta && passo === "trabalhando"
    // outra janela vai perguntar algo: a senha, ou o próprio app se quer salvar antes de fechar
    readonly property bool darLugar: trabalhando && previa !== null && (previa.senha === true || previa.aberto === true)
    readonly property bool atalho: previa !== null && previa.tipo === "atalho"
    signal saiu()
    signal fecharApps()

    readonly property string titulo: !app ? ""
        : passo === "trabalhando" ? (atalho ? "Removendo “" : "Desinstalando “") + app.nome + "”…"
        : passo === "erro" || passo === "presa" ? "Não foi possível desinstalar “" + app.nome + "”"
        : atalho ? "Remover o atalho “" + app.nome + "”?" : "Desinstalar “" + app.nome + "”?"
    // só o que muda a decisão: o que vai junto e se o app será fechado
    readonly property var avisos: {
        if (passo === "erro") return [erro]
        if (!previa || passo === "trabalhando") return []
        if (passo === "presa") return ["É usado por: " + lista(previa.usadoPor, 4) + "."]
        const a = []
        if (previa.aberto) a.push("Está aberto e será encerrado.")
        if (previa.apps.length) a.push((previa.apps.length > 1 ? "Também saem: " : "Também sai: ") + lista(previa.apps, 4) + ".")
        if (previa.pacotes.length) a.push((previa.pacotes.length > 1 ? "Mais " + previa.pacotes.length + " pacotes que só ele usa: " : "Mais um pacote que só ele usa: ") + lista(previa.pacotes, 4) + ".")
        return a
    }
    function lista(l, n) { return l.length > n ? l.slice(0, n).join(", ") + " e mais " + (l.length - n) : l.join(", ") }
    readonly property var botoes: passo === "confirmar" ? [{ t: "Cancelar" }, { t: atalho ? "Remover" : "Desinstalar", sim: true }] : [{ t: "OK" }]

    // a prévia é pedida já ao abrir o menu: quando a pessoa clica em Desinstalar, ela está pronta
    property var pronta: null              // { app, r }: r = null enquanto não chega
    property int vez: 0                    // resposta de um menu que já foi trocado é ignorada
    property bool esperando: false
    function preparar(a) {
        const v = ++vez
        pronta = { app: a, r: null }; esperando = false
        pedir("previa", a.arquivo, "", r => { if (v !== vez) return; pronta = { app: a, r: r }; if (esperando) mostrar() })
    }
    function abrir(a) {
        if (!pronta || pronta.app.arquivo !== a.arquivo) preparar(a)
        esperando = true
        if (pronta.r) mostrar()
    }
    function mostrar() {
        const r = pronta.r
        app = pronta.app; previa = null; erro = ""; dados = false; foco = 0; passo = "confirmar"; esperando = false
        if (!r.ok) { erro = r.erro; passo = "erro" }
        else if (r.tipo === "steam") { pedir("desinstalar", app.arquivo, ""); fechar(); fecharApps(); return }   // a Steam pergunta ela mesma
        else { previa = r; if (r.usadoPor.length) passo = "presa" }
        aberta = true
    }
    function fechar() { if (trabalhando) return; aberta = false; esperando = false; pronta = null; vez++ }
    function confirmar() {
        const a = app
        passo = "trabalhando"
        pedir("desinstalar", a.arquivo, dados ? "--dados" : "", r => {
            if (r.ok) { passo = "confirmar"; fechar(); saiu() }
            else if (r.cancelado) { passo = "confirmar"; fechar() }
            else { erro = r.erro; passo = "erro"; foco = 0; saiu() }
        })
    }
    function apertar(b) { if (b.sim) confirmar(); else fechar() }
    function tecla(k) {
        if (trabalhando) return
        if (k === Qt.Key_Escape) fechar()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) apertar(botoes[foco])
        else if (k === Qt.Key_Left) foco = 0
        else if (k === Qt.Key_Right) foco = botoes.length - 1
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) foco = (foco + 1) % botoes.length
        else if (k === Qt.Key_Space && previa && previa.dados && passo === "confirmar") dados = !dados
    }

    visible: opacity > 0
    opacity: aberta ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

    // escurece o Apps e segura os cliques; repintar: ver MenuDoApp.qml
    property int repintar: 0
    onFocoChanged: repintar++
    onDadosChanged: repintar++
    onPassoChanged: repintar++
    onAvisosChanged: repintar++
    Rectangle { anchors.fill: parent; radius: 26; color: Qt.rgba(0, 0, (conf.repintar % 2) / 255, 0.45) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: (w) => w.accepted = true }

    Item {
        anchors.centerIn: parent
        width: 320; height: col.height + 36
        Rectangle { anchors.fill: parent; radius: 22; color: Qt.rgba(0.13, 0.13, 0.15, 1); border.width: 1; border.color: Tema.contorno }
        Column {
            id: col
            x: 18; y: 20; width: parent.width - 36; spacing: 8
            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter; width: 60; height: 60; roundToIconSize: false
                source: conf.app ? conf.app.icone : ""; fallback: "application-x-executable"
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: conf.titulo; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                visible: conf.passo === "confirmar" && text !== ""
                text: conf.previa ? conf.previa.origem : ""; color: Tema.textoSecundario; font.family: Tema.fonte; font.pixelSize: Tema.subtitulo
            }
            Repeater {
                model: conf.avisos
                Text {
                    required property string modelData
                    width: col.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                    text: modelData; color: Tema.rotulo; font.family: Tema.fonte; font.pixelSize: Tema.chamada
                }
            }
            Item {   // apagar também os dados
                anchors.horizontalCenter: parent.horizontalCenter
                visible: conf.passo === "confirmar" && conf.previa !== null && conf.previa.dados === true
                width: caixa.width + 8 + rotuloDados.implicitWidth; height: 24
                Rectangle {
                    id: caixa
                    anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 4.5
                    color: conf.dados ? Tema.azul : Tema.realce
                    border.width: conf.dados ? 0 : 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                    Icone { anchors.centerIn: parent; width: 11; height: 11; visible: conf.dados; nome: "check"; peso: "bold"; cor: "white" }
                }
                Text { id: rotuloDados; x: 24; anchors.verticalCenter: parent.verticalCenter; text: "Apagar também os dados"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: Tema.chamada }
                MouseArea { anchors.fill: parent; onClicked: conf.dados = !conf.dados }
            }
            Item { width: 1; height: 2 }
            Icone {   // trabalhando
                id: giro
                anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: 22
                visible: conf.passo === "trabalhando"
                nome: "circle-notch"; peso: "bold"; cor: Tema.textoSecundario
                // aos passos, como o do Mac: cada passo repinta a janela
                Timer { interval: 100; repeat: true; running: giro.visible && conf.visible; onTriggered: { giro.rotation = (giro.rotation + 36) % 360; conf.repintar++ } }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                visible: conf.passo !== "trabalhando"
                Repeater {
                    model: conf.botoes
                    Rectangle {
                        id: bt
                        required property var modelData
                        required property int index
                        width: 138; height: 32; radius: 16
                        color: modelData.sim ? Qt.rgba(1, 0.27, 0.23, hb.hovered ? 0.34 : 0.24) : Qt.rgba(1, 1, 1, hb.hovered ? 0.18 : 0.12)
                        border.width: conf.foco === index && conf.botoes.length > 1 ? 2 : 0; border.color: Qt.rgba(1, 1, 1, 0.35)
                        Text { anchors.centerIn: parent; text: bt.modelData.t; color: bt.modelData.sim ? "#ff6961" : "white"; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.Medium }
                        MouseArea { id: hb; readonly property bool hovered: containsMouse; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: conf.repintar++; onClicked: conf.apertar(bt.modelData) }
                    }
                }
            }
        }
    }
}
