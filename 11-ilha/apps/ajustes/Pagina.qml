// App "ajustes" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import "../comum"

Item {
    id: pagina
    property var ilha: null
    property string aba: "pilula"
    // altura de cada aba: abas + 12 + conteúdo; a ilha se ajusta a ela até a maior página da ilha
    // (música com letra) e, passando disso, o conteúdo rola dentro da página
    readonly property real altMaxConteudo: ilha.altMax - 36 - 12 - ilha.margem - (24 + 12)
    readonly property real altura: 24 + 12 + (aba === "apps" ? rolApps.height : aba === "atalhos" ? rolAtalhos.height : rolPilula.height)
    // abas, como as de Ajustes do Sistema do Mac
    Row {
        id: abas
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 2
        Repeater {
            model: [{ id: "pilula", t: "Pílula" }, { id: "apps", t: "Apps" }, { id: "atalhos", t: "Atalhos" }]
            delegate: Rectangle {
                required property var modelData
                width: ta.implicitWidth + 24; height: 24; radius: 7
                color: pagina.aba === modelData.id ? Tema.realceForte : hta.hovered ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                Text { id: ta; anchors.centerIn: parent; text: modelData.t; color: "white"; font.pixelSize: Tema.chamada; font.weight: pagina.aba === modelData.id ? Font.DemiBold : Font.Normal }
                HoverHandler { id: hta }
                TapHandler { onTapped: pagina.aba = modelData.id }
            }
        }
    }
    Item {
        anchors { left: parent.left; right: parent.right; top: abas.bottom; topMargin: 12; bottom: parent.bottom }

        // ---- pílula: cartões, revezar, letras, cidade ----
        Rolagem {
            id: rolPilula
            visible: pagina.aba === "pilula"
            Row {
                width: parent.width
                spacing: 16
                Column {   // pílula e música
                    width: (parent.width - 16) / 2; spacing: 2
                    Text { text: "Na pílula"; color: ilha.secundario; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold; bottomPadding: 4 }
                    Repeater {
                        model: ["claude", "sistema", "clima"]
                        delegate: LinhaAjuste {
                            required property string modelData
                            rotulo: ilha.nomesCartoes[modelData] + (modelData === "claude" && !ilha.limitesClaude.length ? "  (sem login)" : "")
                            ligado: ilha.config.cartoes.split(",").indexOf(modelData) >= 0
                            onAlternado: ilha.ligarCartao(modelData, !ligado)
                        }
                    }
                    LinhaAjuste {
                        rotulo: "Revezar a cada 10 s"
                        ligado: ilha.config.cartaoFixo === ""
                        onAlternado: ilha.config.cartaoFixo = ilha.config.cartaoFixo ? "" : ilha.cartaoAtual
                    }
                    LinhaAjuste {
                        rotulo: "Letras das músicas"
                        ligado: ilha.config.mostrarLetras
                        onAlternado: ilha.config.mostrarLetras = !ilha.config.mostrarLetras
                    }
                }
                Column {
                    width: (parent.width - 16) / 2; spacing: 2
                    Text { text: "Cidade do clima"; color: ilha.secundario; font.pixelSize: Tema.subtitulo; font.weight: Font.DemiBold; bottomPadding: 4 }
                    Rectangle {
                        width: parent.width; height: 26; radius: 7
                        color: Qt.rgba(1, 1, 1, 0.08); border.width: campoCidade.activeFocus ? 1 : 0; border.color: Tema.azul
                        TextInput {
                            id: campoCidade
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter; clip: true
                            color: "white"; font.pixelSize: Tema.chamada; selectByMouse: true
                            text: ilha.config.cidade
                            onAccepted: { ilha.config.cidade = text.trim(); ilha.clima = ({}); if (text.trim()) ilha.ligarCartao("clima", true); focus = false }
                            Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text && !parent.activeFocus; text: "ex.: São Paulo (Enter)"; color: Qt.rgba(1, 1, 1, 0.4); font.pixelSize: Tema.chamada }
                        }
                    }
                    Text {
                        visible: ilha.clima.ok === false && ilha.config.cidade !== ""
                        width: parent.width; topPadding: 3; wrapMode: Text.WordWrap
                        text: "Cidade não encontrada ou sem internet."
                        color: Tema.laranja; font.pixelSize: Tema.nota
                    }
                }
            }
        }

        // ---- apps: na tela Apps e nos botões laterais ----
        Rolagem {
            id: rolApps
            visible: pagina.aba === "apps"
            Grid {
                columns: 2; columnSpacing: 16; rowSpacing: 2
                width: parent.width
                Repeater {
                    model: ilha.registro.apps
                    delegate: Item {
                        required property var modelData
                        readonly property bool oculto: ilha.config.appsOcultos.split(",").indexOf(modelData.id) >= 0
                        readonly property int posAtalho: ilha.atalhos.indexOf(modelData.id)
                        width: (parent.width - 16) / 2; height: 26
                        Icone { id: ic; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; nome: modelData.icone; cor: modelData.cor; opacity: parent.oculto ? 0.35 : 1 }
                        Text { x: 24; anchors.verticalCenter: parent.verticalCenter; text: modelData.nome; color: "white"; font.pixelSize: Tema.chamada; opacity: parent.oculto ? 0.45 : 1 }
                        Row {
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            BotaoIcone { visible: modelData.naGrade !== false; glifo: parent.parent.oculto ? "eye-slash" : "eye"; ligado: !parent.parent.oculto; onClicado: ilha.alternarOculto(modelData.id) }
                            BotaoIcone {
                                glifo: "push-pin"; ligado: parent.parent.posAtalho >= 0
                                rotulo: parent.parent.posAtalho >= 0 ? String(parent.parent.posAtalho + 1) : ""
                                onClicado: ilha.alternarAtalho(modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // ---- atalhos e gestos ----
        Rolagem {
            id: rolAtalhos
            visible: pagina.aba === "atalhos"
            Grid {
                width: parent.width
                columns: 2; columnSpacing: 20; rowSpacing: 3
                Repeater {
                    model: [
                        ["⌘⇧Espaço", "abre / fecha"], ["Passar o mouse", "prévia"], ["Clique", "abre"], ["Rolar ↓ / ↑", "abre / fecha"],
                        ["Dois dedos ↔", "troca cartão/música"], ["Shift + roda", "troca cartão/música"], ["Clique direito", "Ajustes"],
                        ["Esc ou clicar fora", "fecha"], ["Arrastar arquivo ao topo", "Prateleira"],
                        ["Dedo: tocar · segurar", "abre · Ajustes"], ["Dedo: arrastar ↔", "troca cartão/música"] ]
                    delegate: Item {
                        required property var modelData
                        width: (parent.width - 20) / 2; height: 20
                        Text { text: modelData[0]; color: "white"; font.pixelSize: Tema.subtitulo; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        Text { anchors.right: parent.right; text: modelData[1]; color: ilha.secundario; font.pixelSize: Tema.subtitulo; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }

    // conteúdo de uma aba: a altura dele até altMaxConteudo; passando, rola (roda, touchpad, dedo)
    component Rolagem: Item {
        id: rol
        default property alias conteudo: dentro.data
        readonly property alias lista: f
        width: parent.width
        height: Math.min(dentro.height, pagina.altMaxConteudo)
        Flickable {
            id: f
            anchors.fill: parent
            contentWidth: width; contentHeight: dentro.height
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            clip: true
            Column { id: dentro; width: f.width }
        }
        Rectangle {   // barra de rolagem fina, como a do Mac: aparece ao rolar
            x: rol.width - width + 2; width: 4; radius: 2
            y: f.visibleArea.yPosition * rol.height
            height: f.visibleArea.heightRatio * rol.height
            color: Qt.rgba(1, 1, 1, 0.4)
            visible: f.interactive
            opacity: f.moving ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: f.moving ? 100 : 600 } }
        }
    }

    // botão de ícone pequeno (olho, alfinete); o número diz a posição do botão lateral
    component BotaoIcone: Rectangle {
        id: bi
        property string glifo
        property bool ligado: false
        property string rotulo
        signal clicado()
        width: rotulo ? 34 : 24; height: 22; radius: 6
        color: hbi.hovered ? Tema.realceMedio : (ligado ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
        Row {
            anchors.centerIn: parent; spacing: 3
            Icone { anchors.verticalCenter: parent.verticalCenter; width: 13; height: 13; nome: bi.glifo; cor: bi.ligado ? "white" : Qt.rgba(1, 1, 1, 0.4) }
            Text { visible: bi.rotulo !== ""; anchors.verticalCenter: parent.verticalCenter; text: bi.rotulo; color: "white"; font.pixelSize: Tema.nota; font.weight: Font.DemiBold }
        }
        HoverHandler { id: hbi }
        TapHandler { onTapped: bi.clicado() }
    }
}
