// Menu do botão direito de um app no Apps (#59), com o visual do menu do Dock. Abre na hora com todas as
// linhas; o que já está marcado e o tipo do app chegam logo depois (acoes.py info) sem mudar o tamanho.
import QtQuick
import org.redrix.vidro

Item {
    id: menu
    required property Item limite          // não passa das bordas da janela
    property bool aberto: false
    property var app: null
    property string lugar: ""
    property var info: null
    property int linha: -1                 // a linha azul: do mouse ou das setas
    signal escolhida(string acao, var app, var valor)
    signal precisaInfo(var app)

    readonly property var linhas: {
        if (!app) return []
        const i = info && info.ok ? info : {}, ls = [{ t: "Abrir", acao: "abrir" }]
        const acoes = (app.acoes || []).slice(0, 8)
        if (acoes.length) ls.push({ sep: true })
        for (const a of acoes) ls.push({ t: a.nome, acao: "acao", valor: a.id })
        ls.push({ sep: true },
                { t: "Manter no Dock", acao: "dock", marcado: i.noDock === true, valor: !i.noDock, espera: !info },
                { t: "Colocar na Mesa", acao: "mesa", marcado: i.naMesa === true, valor: !i.naMesa, espera: !info },
                { t: "Abrir ao Iniciar Sessão", acao: "inicio", marcado: i.noInicio === true, valor: !i.noInicio, espera: !info },
                { sep: true },
                { t: "Mostrar no Dolphin", acao: "mostrar" },
                { sep: true },
                { t: i.tipo === "atalho" ? "Remover Atalho…" : "Desinstalar…", acao: "desinstalar",
                  desativado: i.tipo === "sistema" || (info !== null && !info.ok), espera: !info })
        return ls
    }
    function abrir(a, onde, px, py) {
        app = a; lugar = onde; info = null; linha = -1
        let m = 250
        for (const l of linhas) if (!l.sep) { medidor.text = l.t; m = Math.max(m, Math.ceil(medidor.advanceWidth) + 46) }
        width = Math.min(m, 380)
        // pela lista, não pela coluna: as linhas ainda não foram montadas
        const altura = 10 + linhas.reduce((s, l) => s + (l.sep ? 11 : 24), 0)
        x = Math.max(8, Math.min(px, limite.width - width - 8))
        y = Math.max(8, Math.min(py, limite.height - altura - 8))
        aberto = true
        precisaInfo(a)
    }
    function fechar() { aberto = false }
    function escolher(l) {
        if (!l || l.sep || l.desativado || l.espera) return
        const a = app
        fechar(); escolhida(l.acao, a, l.valor)
    }
    function tecla(k) {
        if (k === Qt.Key_Escape || k === Qt.Key_Menu) fechar()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) escolher(linhas[linha])
        else if (k === Qt.Key_Down || k === Qt.Key_Up) {
            const d = k === Qt.Key_Down ? 1 : -1, n = linhas.length
            let j = linha < 0 && d < 0 ? n : linha
            do j += d; while (j >= 0 && j < n && (linhas[j].sep || linhas[j].desativado))
            if (j >= 0 && j < n) linha = j
        }
    }

    height: coluna.implicitHeight + 10
    visible: opacity > 0
    enabled: aberto
    opacity: aberto ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    TextMetrics { id: medidor; font.family: Tema.fonte; font.pixelSize: Tema.corpo }
    // opaco: o desfoque do KWin só alcança o que está atrás da janela, não os ícones.
    // repintar: no desenho por software, quando só uma linha muda, os ícones de baixo que encostam nela são
    // redesenhados inteiros por cima do menu; mudar a cor do fundo em 1/255 faz o menu todo ser repintado
    property int repintar: 0
    onLinhaChanged: repintar++
    onLinhasChanged: repintar++
    Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(0.13, 0.13, (38 + menu.repintar % 2) / 255, 1); border.width: 1; border.color: Tema.contorno }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }   // o clique entre as linhas não passa para os ícones
    Column {
        id: coluna
        x: 5; y: 5; width: parent.width - 10
        Repeater {
            model: menu.linhas
            delegate: Item {
                id: ln
                required property var modelData
                required property int index
                readonly property bool ativa: !modelData.sep && !modelData.desativado
                width: coluna.width; height: modelData.sep ? 11 : 24
                Rectangle { visible: !!ln.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Tema.realceMedio }
                // concêntrica: menu de 12 com 5 de margem
                Rectangle { anchors.fill: parent; radius: 7; visible: ln.ativa && menu.linha === ln.index; color: Tema.azulSelecao }
                Text { x: 9; anchors.verticalCenter: parent.verticalCenter; visible: ln.modelData.marcado === true; text: "✓"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: Tema.chamada }
                Text {
                    x: 24; width: parent.width - 36; elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: ln.modelData.t ?? ""; color: ln.ativa ? Tema.texto : Tema.textoSecundario
                    font.family: Tema.fonte; font.pixelSize: Tema.corpo
                }
                // MouseArea, não TapHandler: com a MouseArea de fundo embaixo, o TapHandler perde o clique
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onContainsMouseChanged: if (containsMouse) menu.linha = ln.index; else if (menu.linha === ln.index) menu.linha = -1
                    onClicked: menu.escolher(ln.modelData)
                }
            }
        }
    }
}
