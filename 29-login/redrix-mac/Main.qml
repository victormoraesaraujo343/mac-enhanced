// Tela de login do macOS 26/27 para o SDDM, no mesmo desenho da tela de bloqueio (28-bloqueio):
// papel de parede desfocado, data e hora grandes no alto, foto e nome embaixo, senha em pílula
// translúcida (a seta aparece ao digitar; senha errada sacode, como no Mac) e, no pé da tela,
// Suspender / Reiniciar / Desligar como a janela de login do Mac. Com mais de um usuário, as fotos
// ficam lado a lado e clicar escolhe. Medidas em pt (a tela do notebook: 1556 × 1037 pt).
// Squircle.qml e Borda.qml vêm do 14-vidro (o greeter roda como sddm e não enxerga o módulo
// org.redrix.vidro): o instalador copia para a pasta do tema.
// Testar sem sair da sessão: sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/redrix-mac
import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Rectangle {
    id: raiz
    width: 1556; height: 1037
    color: "black"

    readonly property color texto: Qt.rgba(1, 1, 1, 0.92)
    readonly property string fonte: "Inter"
    readonly property string pasta: Qt.resolvedUrl(".").toString()

    // ---- usuários e sessão ---------------------------------------------------------------------
    property int escolhido: Math.max(0, userModel.lastIndex)
    Item {
        visible: false
        Repeater {
            id: usuarios
            model: userModel
            delegate: Item {
                required property string name
                required property string realName
                required property string icon
                required property bool needsPassword
            }
        }
        Repeater {
            id: sessoes
            model: sessionModel
            delegate: Item { required property string file; required property string name; required property int index }
        }
    }
    readonly property var usuario: usuarios.count > 0 ? usuarios.itemAt(Math.min(escolhido, usuarios.count - 1)) : null
    // a última sessão usada; na primeira vez, o Plasma (Wayland)
    property int sessaoEscolhida: -1      // trocada no seletor do canto (−1 = a de sempre)
    readonly property int sessao: {
        if (sessaoEscolhida >= 0) return sessaoEscolhida
        if (sessionModel.lastIndex >= 0) return sessionModel.lastIndex
        for (let i = 0; i < sessoes.count; i++) { const s = sessoes.itemAt(i); if (s && s.file.indexOf("plasma") >= 0) return i }
        return 0
    }

    // ---- bateria e Wi-Fi (canto de cima), lidos de /sys (QML_XHR_ALLOW_FILE_READ no greeter) ----
    property int bateria: -1
    property bool carregando: false
    property bool wifi: false
    function ler(caminho, fn) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => { if (x.readyState === XMLHttpRequest.DONE) fn(x.status === 200 || x.status === 0 ? x.responseText.trim() : "") }
        x.open("GET", "file://" + caminho); x.send()
    }
    function lerEstado() {
        ler("/sys/class/power_supply/BAT0/capacity", t => raiz.bateria = t ? parseInt(t) : -1)
        ler("/sys/class/power_supply/BAT0/status", t => raiz.carregando = t === "Charging" || t === "Full")
        ler("/sys/class/net/wlan0/operstate", t => raiz.wifi = t === "up")
    }
    Timer { interval: 20000; running: true; repeat: true; triggeredOnStart: true; onTriggered: raiz.lerEstado() }
    function entrar() {
        if (!usuario || ocupado) return
        ocupado = true
        sddm.login(usuario.name, senha.text, sessao)
    }
    property bool ocupado: false
    Connections {
        target: sddm
        function onLoginFailed() { raiz.ocupado = false; senha.text = ""; sacode.start(); senha.forceActiveFocus() }
        function onLoginSucceeded() { raiz.ocupado = false }
    }

    // ---- fundo -----------------------------------------------------------------------------------
    // o fundo passa da tela: o desfoque não escurece as bordas
    Image {
        id: fundo
        anchors.fill: parent; anchors.margins: -96
        source: config.fundo ? "file://" + config.fundo : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        visible: false
        sourceSize: Qt.size(raiz.width * 2, raiz.height * 2)
    }
    MultiEffect {
        anchors.fill: fundo
        source: fundo
        blurEnabled: true; blur: 1.0; blurMax: 64; blurMultiplier: 0.6
        brightness: -0.06
    }

    // ---- data e hora (RelogioMac da tela de bloqueio) -------------------------------------------
    property date agora: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: raiz.agora = new Date() }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 70
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: { const t = Qt.locale("pt_BR").toString(raiz.agora, "dddd, d 'de' MMMM"); return t.charAt(0).toUpperCase() + t.slice(1) }
            color: Qt.rgba(1, 1, 1, 0.88)
            font.family: raiz.fonte; font.pixelSize: 24; font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(raiz.agora, "HH:mm")
            color: Qt.rgba(1, 1, 1, 0.82)
            font.family: raiz.fonte; font.pixelSize: 118; font.weight: Font.Bold
            font.letterSpacing: -4
            font.features: { "tnum": 1 }
        }
    }

    // ---- foto, nome e senha -----------------------------------------------------------------------
    Row {   // fotos (com mais de um usuário, lado a lado; a escolhida maior)
        id: fotos
        anchors.horizontalCenter: parent.horizontalCenter
        y: 695 - 60
        spacing: 28
        Repeater {
            model: usuarios.count
            delegate: Item {
                required property int index
                readonly property bool atual: index === raiz.escolhido
                readonly property var dados: usuarios.itemAt(index)
                width: atual ? 120 : 76; height: 120
                visible: usuarios.count > 1 || atual
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Foto {
                    anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                    tamanho: parent.width
                    imagem: dados ? dados.icon : ""
                    opacity: parent.atual ? 1 : 0.65
                }
                TapHandler { onTapped: { raiz.escolhido = index; senha.text = ""; senha.forceActiveFocus() } }
            }
        }
    }
    Text {
        id: nome
        anchors.horizontalCenter: parent.horizontalCenter
        y: fotos.y + 120 + 18
        text: raiz.usuario ? (raiz.usuario.realName || raiz.usuario.name) : ""
        color: raiz.texto
        font.family: raiz.fonte; font.pixelSize: 21; font.weight: Font.Medium
    }

    Item {
        id: pilula
        anchors.horizontalCenter: parent.horizontalCenter
        y: nome.y + 52
        width: 288; height: 34
        transform: Translate { id: deslocamento }
        SequentialAnimation {   // senha errada: sacode como no Mac
            id: sacode
            loops: 1
            NumberAnimation { target: deslocamento; property: "x"; to: -14; duration: 50 }
            NumberAnimation { target: deslocamento; property: "x"; to: 12; duration: 70 }
            NumberAnimation { target: deslocamento; property: "x"; to: -8; duration: 70 }
            NumberAnimation { target: deslocamento; property: "x"; to: 5; duration: 60 }
            NumberAnimation { target: deslocamento; property: "x"; to: 0; duration: 50 }
        }
        TextField {
            id: senha
            anchors.fill: parent
            visible: !raiz.usuario || raiz.usuario.needsPassword
            focus: true
            enabled: !raiz.ocupado
            echoMode: TextInput.Password
            passwordCharacter: "•"
            color: "white"
            horizontalAlignment: TextInput.AlignHCenter
            leftPadding: 34; rightPadding: 34
            font.family: raiz.fonte; font.pixelSize: 14
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(1, 1, 1, senha.activeFocus ? 0.24 : 0.18)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
            }
            onAccepted: raiz.entrar()
            Keys.onEscapePressed: text = ""
            Keys.onLeftPressed: (ev) => { if (!text && usuarios.count > 1) raiz.escolhido = (raiz.escolhido - 1 + usuarios.count) % usuarios.count; else ev.accepted = false }
            Keys.onRightPressed: (ev) => { if (!text && usuarios.count > 1) raiz.escolhido = (raiz.escolhido + 1) % usuarios.count; else ev.accepted = false }
            Component.onCompleted: forceActiveFocus()
        }
        Text {   // "Digite a senha" (desenhado aqui: o placeholder do estilo do greeter não aparece)
            anchors.centerIn: parent
            visible: senha.visible && senha.text.length === 0 && senha.preeditText.length === 0
            text: "Digite a senha"
            color: Qt.rgba(1, 1, 1, 0.6)
            font.family: raiz.fonte; font.pixelSize: 14
        }
        Image {   // Caps Lock ligado
            visible: keyboard.capsLock && senha.text.length === 0
            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; sourceSize: Qt.size(32, 32)
            source: raiz.pasta + "icones/arrow-fat-line-up-fill.svg"
        }
        Rectangle {   // seta: entra (aparece ao digitar)
            visible: senha.text.length > 0 || (raiz.usuario && !raiz.usuario.needsPassword)
            anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
            width: 26; height: 26; radius: 13
            color: Qt.rgba(1, 1, 1, hs.hovered ? 0.34 : 0.24)
            Image { anchors.centerIn: parent; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: raiz.pasta + "icones/arrow-right-bold.svg" }
            HoverHandler { id: hs }
            TapHandler { onTapped: raiz.entrar() }
        }
    }

    // ---- canto de cima: Wi-Fi e bateria ---------------------------------------------------------
    Row {
        anchors.right: parent.right; anchors.rightMargin: 18; y: 10
        spacing: 12
        Image { visible: raiz.wifi; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; sourceSize: Qt.size(32, 32); source: raiz.pasta + "icones/wifi-high-bold.svg" }
        Row {
            visible: raiz.bateria >= 0; spacing: 5; anchors.verticalCenter: parent.verticalCenter
            Text { anchors.verticalCenter: parent.verticalCenter; text: raiz.bateria + "%"; color: Qt.rgba(1, 1, 1, 0.9); font.family: raiz.fonte; font.pixelSize: 13; font.weight: Font.Medium }
            Squircle {   // pilha do Mac: carga concêntrica com a casca (3,5 = 1,5 + 2)
                anchors.verticalCenter: parent.verticalCenter; width: 24; height: 12; radius: 3.5
                color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.55)
                Squircle {
                    x: 2; y: 2; height: parent.height - 4; radius: 1.5
                    width: Math.max(2, (parent.width - 4) * raiz.bateria / 100)
                    color: raiz.carregando ? "#30d158" : raiz.bateria <= 20 ? "#ff453a" : "white"
                }
                Rectangle { x: parent.width + 1; anchors.verticalCenter: parent.verticalCenter; width: 1.5; height: 4; radius: 1; color: Qt.rgba(1, 1, 1, 0.55) }
            }
        }
    }

    // ---- canto de baixo: sessão (clique troca), só se houver mais de uma ------------------------
    Rectangle {
        visible: sessoes.count > 1
        anchors.left: parent.left; anchors.leftMargin: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
        width: ts.implicitWidth + 24; height: 26; radius: 13
        color: Qt.rgba(1, 1, 1, hss.hovered ? 0.2 : 0.12)
        Text {
            id: ts; anchors.centerIn: parent
            text: { const s = sessoes.itemAt(raiz.sessao); return s ? s.name : "" }
            color: Qt.rgba(1, 1, 1, 0.9); font.family: raiz.fonte; font.pixelSize: 12
        }
        HoverHandler { id: hss }
        TapHandler { onTapped: raiz.sessaoEscolhida = (raiz.sessao + 1) % sessoes.count }
    }

    // ---- Suspender / Reiniciar / Desligar ------------------------------------------------------
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 34
        spacing: 46
        BotaoEnergia { rotulo: "Suspender"; icone: "moon-fill"; onAcionado: sddm.suspend() }
        BotaoEnergia { rotulo: "Reiniciar"; icone: "arrow-clockwise-bold"; onAcionado: sddm.reboot() }
        BotaoEnergia { rotulo: "Desligar"; icone: "power-bold"; onAcionado: sddm.powerOff() }
    }

    component Foto: Item {
        property real tamanho: 120
        property string imagem
        width: tamanho; height: tamanho
        // a foto do usuário, se ele tiver uma; senão a silhueta do Mac num círculo cinza
        readonly property bool temFoto: imagem !== "" && imagem.indexOf("/usr/share/sddm/faces/") < 0 && img.status === Image.Ready
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: "#4a4a4c"; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.55)
            visible: !parent.temFoto
            Image {
                anchors.centerIn: parent; anchors.verticalCenterOffset: parent.height * 0.07
                width: parent.width * 0.74; height: width; sourceSize: Qt.size(256, 256)
                source: raiz.pasta + "icones/user-fill.svg"
            }
        }
        Image { id: img; visible: false; source: !parent.imagem ? "" : parent.imagem.startsWith("file:") ? parent.imagem : "file://" + parent.imagem; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; anchors.fill: parent }
        MultiEffect {
            anchors.fill: parent; source: img; visible: parent.temFoto
            maskEnabled: true; maskSource: mascara
        }
        Item {
            id: mascara; anchors.fill: parent; visible: false; layer.enabled: true
            Rectangle { anchors.fill: parent; radius: width / 2 }
        }
    }

    component BotaoEnergia: Column {
        id: b
        property string rotulo
        property string icone
        signal acionado()
        spacing: 8
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 44; height: 44; radius: 22
            color: Qt.rgba(1, 1, 1, hb.hovered ? (tb.pressed ? 0.34 : 0.26) : 0.16)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
            Image { anchors.centerIn: parent; width: 20; height: 20; sourceSize: Qt.size(40, 40); source: raiz.pasta + "icones/" + b.icone + ".svg" }
            HoverHandler { id: hb }
            TapHandler { id: tb; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: b.acionado() }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: b.rotulo; color: Qt.rgba(1, 1, 1, 0.85)
            font.family: raiz.fonte; font.pixelSize: 12; font.weight: Font.Medium
        }
    }
}
