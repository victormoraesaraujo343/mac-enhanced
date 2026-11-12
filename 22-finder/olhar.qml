// Visualização Rápida (Quick Look) do macOS: Barra de Espaço no Dolphin abre a prévia do item;
// Espaço ou Esc fecha; ← → passam pelos itens selecionados. Imagem, PDF (todas as páginas, com
// rolagem), vídeo e áudio tocando, texto; o resto mostra ícone grande, tipo, tamanho e data.
// Barra de cima como a do Mac: fechar, nome, "Abrir com <app>".
// Rodar: olhar arquivo1 [arquivo2 …]   (a ação "Visualização Rápida" do Dolphin faz isso)
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Pdf
import QtMultimedia
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window
    title: info.nome ? info.nome : "Visualização Rápida"
    width: Math.min(Screen.width * 0.72, 980)
    height: Math.min(Screen.height * 0.8, 720)

    readonly property var arquivos: {
        const a = Qt.application.arguments, i = a.indexOf("--")
        return (i >= 0 ? a.slice(i + 1) : a.slice(2)).filter(x => !x.startsWith("-"))
    }
    property int atual: 0
    readonly property string caminho: arquivos[atual] ?? ""
    readonly property url url: "file://" + caminho.split("/").map(encodeURIComponent).join("/")
    property var info: ({})

    readonly property string pasta: Qt.resolvedUrl(".").toString().replace("file://", "")
    function citar(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    P5S.DataSource {
        id: exec
        engine: "executable"
        onNewData: (fonte, dados) => {
            if (fonte.includes("olhar.py")) { try { win.info = JSON.parse(dados["stdout"]) } catch (e) {} }
            disconnectSource(fonte)
        }
    }
    onCaminhoChanged: { info = ({}); if (caminho) exec.connectSource("python3 '" + pasta + "olhar.py' " + citar(caminho) + " #" + Date.now()) }
    function abrirNoApp() { exec.connectSource("setsid -f xdg-open " + citar(caminho) + " >/dev/null 2>&1 #" + Date.now()); sair() }

    // ---- teclado (Mac: Espaço/Esc fecha, setas passam) -----------------------------------------
    Shortcut { sequences: ["Space", "Escape"]; onActivated: win.sair() }
    Shortcut { sequence: "Right"; enabled: win.arquivos.length > 1; onActivated: win.atual = (win.atual + 1) % win.arquivos.length }
    Shortcut { sequence: "Left"; enabled: win.arquivos.length > 1; onActivated: win.atual = (win.atual - 1 + win.arquivos.length) % win.arquivos.length }
    Shortcut { sequence: "Return"; onActivated: win.abrirNoApp() }
    Component.onCompleted: requestActivate()
    // ServicoDBus só para os testes saberem o que está aberto
    ServicoDBus { nome: "org.redrix.Olhar"; estado: (win.info.tipo ?? "") + "|" + (win.info.nome ?? "") }

    function sair() { if (!saida.running) saida.start() }

    Item {
        id: raiz
        anchors.fill: parent
        opacity: 0; scale: 0.96

        AreaDeVidro { anchors.fill: parent; raio: 16; contraste: true }
        Squircle { anchors.fill: parent; radius: 16; color: Qt.rgba(0.10, 0.10, 0.12, 0.86); border.width: 1; border.color: Tema.contorno }

        // barra de cima: arrastar move a janela (como a barra do Quick Look)
        Item {
            id: barra
            width: parent.width; height: 46
            DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }
            Rectangle {   // fechar
                x: 14; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 13
                color: Qt.rgba(1, 1, 1, hx.hovered ? 0.18 : 0.10)
                Icone { anchors.centerIn: parent; width: 12; height: 12; nome: "x"; peso: "bold"; cor: "white" }
                HoverHandler { id: hx }
                TapHandler { onTapped: win.sair() }
            }
            Text {
                anchors.centerIn: parent; width: parent.width - 360; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                text: (win.info.nome ?? "") + (win.arquivos.length > 1 ? "   " + (win.atual + 1) + " de " + win.arquivos.length : "")
                color: Tema.texto; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.DemiBold
            }
            Rectangle {   // "Abrir com …"
                visible: (win.info.app ?? "") !== ""
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                width: ta.implicitWidth + 24; height: 28; radius: 14
                color: Qt.rgba(1, 1, 1, ha.hovered ? 0.18 : 0.10)
                Text { id: ta; anchors.centerIn: parent; text: "Abrir com " + (win.info.app ?? ""); color: "white"; font.family: Tema.fonte; font.pixelSize: Tema.chamada; font.weight: Font.DemiBold }
                HoverHandler { id: ha }
                TapHandler { onTapped: win.abrirNoApp() }
            }
        }

        Item {
            id: conteudo
            anchors { fill: parent; topMargin: barra.height; leftMargin: 10; rightMargin: 10; bottomMargin: 10 }
            clip: true

            Image {
                anchors.fill: parent; visible: win.info.tipo === "imagem"
                source: visible ? win.url : ""; fillMode: Image.PreserveAspectFit; asynchronous: true
                sourceSize: Qt.size(width * 2, height * 2); smooth: true; mipmap: true
            }
            Loader {
                anchors.fill: parent; active: win.info.tipo === "pdf"
                sourceComponent: PdfMultiPageView {
                    document: PdfDocument { source: win.url }
                }
            }
            Loader {
                anchors.fill: parent; active: win.info.tipo === "video" || win.info.tipo === "audio"
                sourceComponent: Item {
                    MediaPlayer {
                        id: tocador; source: win.url; videoOutput: saidaVideo
                        audioOutput: AudioOutput { }
                        Component.onCompleted: play()
                    }
                    VideoOutput { id: saidaVideo; anchors.fill: parent; visible: win.info.tipo === "video" }
                    Kirigami.Icon { anchors.centerIn: parent; visible: win.info.tipo === "audio"; width: 160; height: 160; source: win.info.icone ?? ""; fallback: "audio-x-generic" }
                    Rectangle {   // tocar/pausar e progresso
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width - 40, 420); height: 36; radius: 18; color: Qt.rgba(0, 0, 0, 0.55)
                        Icone { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; cor: "white"
                                nome: tocador.playbackState === MediaPlayer.PlayingState ? "pause" : "play"
                                TapHandler { onTapped: tocador.playbackState === MediaPlayer.PlayingState ? tocador.pause() : tocador.play() } }
                        Rectangle {
                            x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 58; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.2)
                            Rectangle { height: 4; radius: 2; color: "white"; width: parent.width * (tocador.duration > 0 ? tocador.position / tocador.duration : 0) }
                            TapHandler { onTapped: (ev) => tocador.position = ev.position.x / parent.width * tocador.duration }
                        }
                    }
                }
            }
            ScrollView {
                anchors.fill: parent; visible: win.info.tipo === "texto"
                TextArea {
                    readOnly: true; text: win.info.texto ?? ""; wrapMode: TextEdit.Wrap
                    color: Qt.rgba(1, 1, 1, 0.9); font.family: "monospace"; font.pixelSize: Tema.corpo
                    background: null
                }
            }
            Column {   // outros tipos e pastas: como o Quick Look, ícone grande e informações
                anchors.centerIn: parent; spacing: 10
                visible: win.info.tipo === "outro" || win.info.tipo === "pasta"
                Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; width: 200; height: 200; source: win.info.tipo === "pasta" ? "folder" : (win.info.icone ?? ""); fallback: "text-x-generic" }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.info.nome ?? ""; color: "white"; font.family: Tema.fonte; font.pixelSize: Tema.titulo2; font.weight: Font.DemiBold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: [win.info.tamanho, "Modificado em " + (win.info.data ?? "")].filter(x => x).join("  ·  "); color: Qt.rgba(1, 1, 1, 0.6); font.family: Tema.fonte; font.pixelSize: Tema.corpo }
            }
        }
    }

    // abre crescendo do centro (o Mac cresce a partir do ícone; aqui, do centro), fecha rápido
    ParallelAnimation {
        running: true
        NumberAnimation { target: raiz; property: "opacity"; to: 1; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { target: raiz; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: saida
        ParallelAnimation {
            NumberAnimation { target: raiz; property: "opacity"; to: 0; duration: 120 }
            NumberAnimation { target: raiz; property: "scale"; to: 0.96; duration: 120 }
        }
        ScriptAction { script: Qt.quit() }
    }
}
