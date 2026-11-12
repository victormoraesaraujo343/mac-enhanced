// App "musica" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    Column {
        anchors.fill: parent
        spacing: 14
        Row {
            width: parent.width; height: 56; spacing: 14
            Item {
                width: 56; height: 56
                scale: ilha.tocando ? 1 : 0.94
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Capa { id: capa; anchors.fill: parent; raio: 56 * 0.19; url: ilha.player?.artUrl ?? ""; borda: true }
                Icone { anchors.centerIn: parent; visible: !capa.pronta; width: 24; height: 24; nome: "music-note-simple"; cor: Qt.rgba(1, 1, 1, 0.4) }
            }
            Column {
                width: parent.width - 56 - 14 - 40; anchors.bottom: parent.bottom; spacing: 1
                Text { width: parent.width; elide: Text.ElideRight; text: ilha.temMusica ? ilha.player.track : "Nada tocando"; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { width: parent.width; elide: Text.ElideRight; text: ilha.player?.artist || ilha.player?.identity || ""; color: ilha.secundario; font.pixelSize: Tema.corpo }
            }
            Equalizador { ilha: pagina.ilha; barras: 4; larg: 2.5; height: 15; cor: Qt.rgba(1, 1, 1, 0.5); ativo: ilha.tocando; anchors.bottom: parent.bottom; anchors.bottomMargin: 4 }
        }
        // linha do tempo: decorrido | barra | −restante
        Item {
            id: tempo
            width: parent.width; height: 14
            readonly property real dur: (ilha.player?.length ?? 0) / 1e6
            readonly property real pos: (ilha.player?.position ?? 0) / 1e6
            Timer { interval: 1000; repeat: true; running: ilha.aberta && ilha.tocando; onTriggered: ilha.player.updatePosition() }
            Text { id: tDec; anchors.verticalCenter: parent.verticalCenter; width: 34; text: ilha.mmss(tempo.pos); color: ilha.secundario; font.pixelSize: Tema.nota; font.weight: Font.Medium; font.features: { "tnum": 1 } }
            Text { id: tRes; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 38; horizontalAlignment: Text.AlignRight; text: "−" + ilha.mmss(tempo.dur - tempo.pos); color: ilha.secundario; font.pixelSize: Tema.nota; font.weight: Font.Medium; font.features: { "tnum": 1 } }
            Rectangle {
                id: trilho
                anchors { left: tDec.right; right: tRes.left; leftMargin: 6; rightMargin: 6; verticalCenter: parent.verticalCenter }
                height: 7.8; radius: 3.9; color: Qt.rgba(1, 1, 1, 0.14)
                Rectangle { height: parent.height; radius: 3.9; color: Qt.alpha(ilha.tom, 0.92); width: parent.width * Math.min(1, tempo.pos / Math.max(1, tempo.dur)) }
                TapHandler {
                    enabled: ilha.player?.canSeek ?? false
                    onTapped: (ev) => { const alvo = ev.position.x / trilho.width * tempo.dur; ilha.player.Seek((alvo - tempo.pos) * 1e6); ilha.player.updatePosition() }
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
                    color: (ilha.player?.shuffle ?? 0) === Mpris.ShuffleStatus.On ? Tema.realceMedio : "transparent"
                    Icone { anchors.centerIn: parent; width: 16; height: 16; nome: "shuffle"
                            cor: (ilha.player?.shuffle ?? 0) === Mpris.ShuffleStatus.On ? ilha.tom : Tema.textoSecundario }
                }
                TapHandler { onTapped: if (ilha.player) ilha.player.shuffle = (ilha.player.shuffle === Mpris.ShuffleStatus.On ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On) }
            }
            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "prev"; glifo: 20; onClicado: ilha.player?.Previous() } }
            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "play"; glifo: 28; tocando: ilha.tocando; onClicado: ilha.player?.PlayPause() } }
            Item { width: parent.width / 5; height: 44; Transporte { anchors.centerIn: parent; tipo: "next"; glifo: 20; onClicado: ilha.player?.Next() } }
            Item {
                width: parent.width / 5; height: 44
                Icone { anchors.centerIn: parent; width: 16; height: 16; nome: "speaker-high"; cor: Tema.textoSecundario }
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: (ev) => { if (ilha.player) ilha.player.volume = Math.max(0, Math.min(1, ilha.player.volume + (ev.angleDelta.y > 0 ? 0.05 : -0.05))) } }
            }
        }
        // letra: linha atual em destaque, vizinhas apagadas, rolando suave
        Item {
            id: areaLetra
            visible: ilha.verLetras
            width: parent.width; height: 112
            clip: true
            readonly property var linhas: ilha.letra.linhas ?? []
            readonly property int atual: {
                if (!ilha.letra.sincronizada) return -1
                let k = -1
                for (let i = 0; i < linhas.length; i++) { if (linhas[i].t <= ilha.posLetra + 0.25) k = i; else break }
                return k
            }
            Column {   // pedido de permissão (o Vorssaint também pergunta antes de ir à internet)
                visible: !ilha.letrasLiberadas
                anchors.centerIn: parent; width: parent.width - 20; spacing: 10
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: ilha.secundario; font.pixelSize: Tema.chamada
                       text: "As letras vêm do LRCLIB, na internet: o nome da música e do artista é enviado para lá." }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter; width: 150; height: 28; radius: 14
                    color: Qt.rgba(1, 1, 1, hperm.hovered ? 0.2 : 0.12)
                    Text { anchors.centerIn: parent; text: "Mostrar letras"; color: "white"; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
                    HoverHandler { id: hperm }
                    TapHandler { onTapped: { ilha.config.letrasOnline = true; ilha.letraDe = ""; ilha.buscarLetra() } }
                }
            }
            Text {
                visible: ilha.letrasLiberadas && ilha.letra.estado !== "ok"
                anchors.centerIn: parent; color: ilha.secundario; font.pixelSize: Tema.chamada
                text: ilha.letra.estado === "carregando" ? "Buscando a letra…" : "Letra não encontrada"
            }
            Column {   // sincronizada
                id: colLetra
                visible: ilha.letrasLiberadas && ilha.letra.estado === "ok"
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
                        readonly property bool eh: index === areaLetra.atual || !ilha.letra.sincronizada
                        color: eh ? "white" : Qt.rgba(1, 1, 1, 0.32)
                        font.pixelSize: eh ? 15 : 13; font.weight: eh ? Font.DemiBold : Font.Normal
                        Behavior on color { ColorAnimation { duration: 300 } }
                        // toque numa linha leva a música até ela
                        TapHandler { enabled: ilha.letra.sincronizada && (ilha.player?.canSeek ?? false)
                                     onTapped: { ilha.player.Seek((modelData.t - ilha.posLetra) * 1e6); ilha.player.updatePosition() } }
                    }
                }
            }
        }
    }
}
