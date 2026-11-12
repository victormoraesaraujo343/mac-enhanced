// Itens de status da barra no estilo do macOS 27 (medidos no Mac em 01/11):
// - Bateria (porcentagem dentro do ícone), Wi-Fi e Central de Controle, nesta ordem;
// - cada item numa pílula de 22 pt de altura; o Mac não tem hover na barra, só a pílula do menu aberto
//   (branco ~18%); aqui há um hover bem leve (8%), igual ao do relógio, porque o Victor pediu;
// - centros a ~37 pt um do outro, ícones de 16–17 pt na cor do texto da barra;
// - clique abre o menu do item (13-central-controle, modo --menu) embaixo dele; clicar de novo fecha.
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5S
import org.kde.kirigami as Kirigami
import org.redrix.vidro

PlasmoidItem {
    id: raiz
    // sem popup próprio: o conteúdo é a própria linha de itens (os menus são janelas à parte)
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property color cor: Kirigami.Theme.textColor
    readonly property string phosphor: StandardPaths.writableLocation(StandardPaths.GenericDataLocation).toString() + "/icones/phosphor/"
    function simbolo(nome, peso) { return phosphor + peso + "/" + nome + "-" + peso + ".svg" }

    // ---- dados ---------------------------------------------------------------------------------
    P5S.DataSource {
        id: energia
        engine: "powermanagement"
        connectedSources: ["Battery", "AC Adapter"]
    }
    readonly property int pct: energia.data["Battery"] ? energia.data["Battery"]["Percent"] || 0 : 0
    readonly property bool naTomada: energia.data["AC Adapter"] ? energia.data["AC Adapter"]["Plugged in"] === true : false
    readonly property bool carregando: energia.data["Battery"] ? energia.data["Battery"]["State"] === "Charging" : false

    // num PC de cabo não há bateria nem Wi-Fi: as pílulas só aparecem onde existem
    readonly property bool temBateria: energia.data["Battery"] ? energia.data["Battery"]["Has Battery"] === true : false
    property bool temWifi: true
    property bool wifiLigado: true
    property int sinal: -1          // -1 = sem rede
    property string aberto: ""      // menu aberto agora ("bateria", "wifi", "central")
    readonly property string lancador: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "") + "/.local/bin/central-controle"
    // menus da barra: processo próprio; a Central fica carregada no redrix-sessao (estado pelo DBus).
    // [.] no padrão: a linha do próprio shell da sonda não pode casar com o pgrep
    readonly property string sondaMenu: "pgrep -af 'central[.]qml -- --modo='; qdbus6 org.redrix.Central /Hud org.redrix.Hud.estado 2>/dev/null | grep -qE '^(aberta|puxando)' && echo --modo=central"
    readonly property string sondaWifi: "nmcli -t -f WIFI g; nmcli -t -f ACTIVE,SIGNAL dev wifi list --rescan no; nmcli -t -f TYPE dev | grep -qx wifi && echo temwifi"
    P5S.DataSource {
        id: exec
        engine: "executable"
        interval: 5000
        connectedSources: [raiz.sondaWifi]
        onNewData: (fonte, dados) => {
            if (fonte === raiz.sondaWifi) {
                const l = dados["stdout"].trim().split("\n")
                raiz.wifiLigado = l[0] === "enabled"
                raiz.temWifi = l.includes("temwifi")
                const ativa = l.slice(1).find(x => x.startsWith("sim:") || x.startsWith("yes:"))
                raiz.sinal = ativa ? parseInt(ativa.split(":")[1]) : -1
                return
            }
            disconnectSource(fonte)
        }
    }
    // qual menu/Central está aberto agora (inclusive se abriu por atalho de teclado): 0,4 s
    P5S.DataSource {
        engine: "executable"
        interval: 400
        connectedSources: [raiz.sondaMenu]
        onNewData: (fonte, dados) => {
            const m = dados["stdout"].match(/--modo=(\w+)/)
            raiz.aberto = m ? m[1] : ""
        }
    }
    function abrir(qual, item) {
        const g = item.mapToGlobal(0, 0)
        // #35: x relativo à tela deste painel (a Central abre nela e conta da borda dela)
        const p = Qt.point(g.x >= Screen.virtualX ? g.x - Screen.virtualX : g.x, g.y)
        const args = qual === "central" ? "" : " --menu=" + qual + " --x=" + Math.round(p.x) + " --xd=" + Math.round(p.x + item.width)
        aberto = aberto === qual ? "" : qual     // já marca; a sonda confirma
        exec.connectSource("setsid -f " + raiz.lancador + args + " >/dev/null 2>&1 #" + Date.now())
    }
    readonly property string iconeWifi: !wifiLigado ? "wifi-slash" : sinal < 0 ? "wifi-x"
                                       : sinal >= 67 ? "wifi-high" : sinal >= 34 ? "wifi-medium" : "wifi-low"

    // ---- pílula ----------------------------------------------------------------------------------
    component Pilula: MouseArea {
        id: pil
        property string qual
        default property alias conteudo: dentro.data
        readonly property bool ativo: raiz.aberto === qual
        // modo tablet (#41): pílulas mais largas e altas, alvos do tamanho do dedo
        implicitWidth: dentro.childrenRect.width + (ModoTablet.ativo ? 32 : 18)
        Layout.fillHeight: true
        Layout.preferredWidth: implicitWidth
        hoverEnabled: true
        onClicked: raiz.abrir(qual, pil)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width; height: ModoTablet.ativo ? 28 : 22; radius: height / 2
            color: Qt.rgba(1, 1, 1, pil.ativo || pil.pressed ? 0.18 : pil.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Item {
            id: dentro
            anchors.centerIn: parent
            width: childrenRect.width; height: childrenRect.height
        }
    }

    fullRepresentation: RowLayout {
        spacing: 0
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth

        // Bateria: corpo de 25×12 com a porcentagem dentro, ponta à direita (como o macOS 27)
        Pilula {
            qual: "bateria"
            visible: raiz.temBateria
            Item {
                width: 28; height: 12
                // corpo com a porcentagem VAZADA (o fundo aparece pelo número), como no macOS 27.
                // Máscara em vez de texto escuro: o Panel Colorizer repinta textos da barra.
                Item {
                    id: corpo
                    width: 25; height: 12
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true; maskInverted: true; maskSource: fonteMascara
                        maskThresholdMin: 0.4; maskSpreadAtMin: 0.3
                    }
                    Rectangle { anchors.fill: parent; radius: 3.5; color: Qt.rgba(raiz.cor.r, raiz.cor.g, raiz.cor.b, 0.38) }
                    Item {   // parte cheia
                        width: Math.max(3.5, corpo.width * raiz.pct / 100); height: parent.height; clip: true
                        Rectangle {
                            width: corpo.width; height: corpo.height; radius: 3.5
                            color: !raiz.naTomada && raiz.pct <= 20 ? "#ff453a" : raiz.cor   // monocromática; vermelha só quando acaba
                        }
                    }
                }
                // hideSource em vez de visible: false: num item oculto, o raio some e a Row não se
                // refaz quando a tomada muda (número preso à esquerda, sem raio)
                ShaderEffectSource {
                    id: fonteMascara
                    width: corpo.width; height: corpo.height
                    sourceItem: mascara; hideSource: true; visible: false
                }
                Item {
                    id: mascara
                    width: corpo.width; height: corpo.height
                    Row {
                        // o texto tem 13 de altura no corpo de 12: centralizar subiria 1 px
                        anchors.horizontalCenter: parent.horizontalCenter; y: 0; spacing: 0
                        Text {
                            text: raiz.pct; color: "white"
                            font.family: "Inter"; font.pixelSize: 10; font.weight: Font.Bold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Kirigami.Icon {
                            visible: raiz.naTomada
                            width: 8; height: 8; y: 2   // alinha com o centro visual dos números
                            source: raiz.simbolo("lightning", "fill"); isMask: true; color: "white"
                        }
                    }
                }
                Rectangle {   // ponta
                    x: 26; anchors.verticalCenter: corpo.verticalCenter
                    width: 1.6; height: 4; radius: 0.8; color: Qt.rgba(raiz.cor.r, raiz.cor.g, raiz.cor.b, 0.35)
                }
            }
        }

        Pilula {
            qual: "wifi"
            visible: raiz.temWifi
            Kirigami.Icon {
                width: 17; height: 17
                source: raiz.simbolo(raiz.iconeWifi, "bold"); isMask: true; color: raiz.cor
            }
        }

        // Central de Controle: dois interruptores, como o símbolo do Mac
        Pilula {
            qual: "central"
            Item {
                width: 16; height: 14
                Rectangle {
                    y: 0; width: 16; height: 6; radius: 3; color: "transparent"
                    border.width: 1.2; border.color: raiz.cor
                    Rectangle { x: 11; y: 1; width: 4; height: 4; radius: 2; color: raiz.cor }
                }
                Rectangle {
                    y: 8; width: 16; height: 6; radius: 3; color: raiz.cor
                    Rectangle { x: 1; y: 1; width: 4; height: 4; radius: 2; color: Qt.rgba(0, 0, 0, 0.55) }
                }
            }
        }
    }
}
