// "Forçar Encerrar Aplicativos" do macOS (⌥⌘⎋ / menu da maçã) com as opções do Vorssaint
// ("Encerrar apps": encerrar todos, todos menos o da frente).
// Lista os apps abertos (um por app, ícone + nome; "não está respondendo" em vermelho quando o KWin
// marca a janela); Encerrar fecha as janelas com educação (o app pode perguntar sobre salvar);
// Forçar Encerrar mata o processo, com a confirmação do Mac.
// Rodar: encerrar-apps
import QtQuick
import QtQuick.Window
import QtQml
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window
    title: "Forçar Encerrar Aplicativos"
    width: 420; height: 440

    readonly property color texto: Tema.texto
    readonly property color texto2: Tema.textoSecundario

    TaskManager.TasksModel {
        id: tarefas
        groupMode: TaskManager.TasksModel.GroupApplications
        filterByVirtualDesktop: false; filterByActivity: false
        filterNotMinimized: false
        sortMode: TaskManager.TasksModel.SortAlpha
    }
    // dados de cada app (tarefas.data() com o enum de papel não funciona do QML)
    Instantiator {
        id: info
        model: tarefas
        delegate: QtObject {
            required property var model
            readonly property bool ativo: model.IsActive === true
            readonly property int pid: model.AppPid || 0
            readonly property string nome: model.AppName || model.display || ""
        }
    }
    property int escolhido: -1
    property var confirmar: null       // { nome, pid } aguardando confirmação do Forçar

    P5S.DataSource { id: exec; engine: "executable"; onNewData: (f) => disconnectSource(f) }
    function rodar(cmd) { exec.connectSource(cmd + " #" + Date.now()) }
    function encerrar(i) { tarefas.requestClose(tarefas.makeModelIndex(i)) }
    function forcar(pid) { if (pid > 0) rodar("kill -KILL " + pid) }
    function encerrarTodos(menosFrente) {
        for (let i = tarefas.count - 1; i >= 0; i--) {
            const o = info.objectAt(i)
            if (menosFrente && o && o.ativo) continue
            tarefas.requestClose(tarefas.makeModelIndex(i))
        }
    }

    Shortcut { sequence: "Escape"; onActivated: win.confirmar ? (win.confirmar = null) : Qt.quit() }
    Component.onCompleted: requestActivate()
    ServicoDBus { nome: "org.redrix.Encerrar"; estado: lista.count + "|" + (win.confirmar ? "confirmando" : "") }

    Item {
        anchors.fill: parent
        AreaDeVidro { anchors.fill: parent; raio: 14; contraste: true }
        Squircle { anchors.fill: parent; radius: 14; color: Qt.rgba(0.11, 0.11, 0.13, 0.9); border.width: 1; border.color: Tema.contorno }
        DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }

        Text { x: 20; y: 16; text: "Forçar Encerrar Aplicativos"; color: win.texto; font.family: Tema.fonte; font.pixelSize: Tema.titulo3; font.weight: Font.Bold }
        Text {
            x: 20; y: 40; width: parent.width - 40; wrapMode: Text.WordWrap
            text: "Se um app não estiver respondendo, selecione-o e clique em Forçar Encerrar."
            color: win.texto2; font.family: Tema.fonte; font.pixelSize: Tema.chamada
        }
        Rectangle {
            x: 16; y: 76; width: parent.width - 32; height: parent.height - 76 - 96; radius: 8
            color: Qt.rgba(0, 0, 0, 0.25); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
            ListView {
                id: lista
                anchors.fill: parent; anchors.margins: 4; clip: true
                model: tarefas
                delegate: Rectangle {
                    required property int index
                    required property var model
                    width: lista.width; height: 32; radius: 6
                    color: win.escolhido === index ? Tema.azulSelecao : "transparent"
                    Kirigami.Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; source: model.decoration }
                    Text {
                        x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46; elide: Text.ElideRight
                        text: (model.AppName || model.display) + (model.IsDemandingAttention ? "  (não está respondendo)" : "")
                        color: model.IsDemandingAttention && win.escolhido !== index ? Tema.vermelho : win.texto
                        font.family: Tema.fonte; font.pixelSize: Tema.corpo
                    }
                    TapHandler { onTapped: win.escolhido = index; onDoubleTapped: { win.escolhido = index; win.pedirForcar() } }
                }
            }
        }
        // opções do Vorssaint
        Row {
            x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 56; spacing: 8
            Botao { texto: "Encerrar Todos"; onClicado: win.encerrarTodos(false) }
            Botao { texto: "Todos Menos o da Frente"; onClicado: win.encerrarTodos(true) }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; spacing: 8
            Botao { texto: "Encerrar"; ativo: win.escolhido >= 0; onClicado: win.encerrar(win.escolhido) }
            Botao { texto: "Forçar Encerrar"; azul: true; ativo: win.escolhido >= 0; onClicado: win.pedirForcar() }
        }
    }
    function pedirForcar() {
        if (escolhido < 0) return
        const o = info.objectAt(escolhido)
        if (o) confirmar = { nome: o.nome, pid: o.pid, indice: escolhido }
    }

    // confirmação do Mac
    Squircle {
        visible: win.confirmar !== null
        anchors.fill: parent; radius: 14; color: Qt.rgba(0, 0, 0, 0.55)
        MouseArea { anchors.fill: parent }
        Squircle {
            anchors.centerIn: parent; width: 300; height: 170; radius: 14
            color: Qt.rgba(0.16, 0.16, 0.18, 1); border.width: 1; border.color: Tema.contorno
            Column {
                x: 18; y: 18; width: parent.width - 36; spacing: 8
                Text { width: parent.width; wrapMode: Text.WordWrap; text: "Deseja forçar o encerramento de “" + (win.confirmar?.nome ?? "") + "”?"; color: win.texto; font.family: Tema.fonte; font.pixelSize: Tema.corpo; font.weight: Font.Bold }
                Text { width: parent.width; wrapMode: Text.WordWrap; text: "Você perderá todas as alterações não salvas."; color: win.texto2; font.family: Tema.fonte; font.pixelSize: Tema.chamada }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; spacing: 8
                Botao { texto: "Cancelar"; onClicado: win.confirmar = null }
                Botao { texto: "Forçar Encerrar"; azul: true; onClicado: { win.forcar(win.confirmar.pid); win.confirmar = null; win.escolhido = -1 } }
            }
        }
    }

    component Botao: Rectangle {
        id: b
        property string texto
        property bool azul: false
        property bool ativo: true
        signal clicado()
        width: tb.implicitWidth + 24; height: 28; radius: 7
        opacity: ativo ? 1 : 0.4
        color: azul ? (hb.hovered ? "#1a74e6" : Tema.azulSelecao) : Qt.rgba(1, 1, 1, hb.hovered ? 0.18 : 0.11)
        Text { id: tb; anchors.centerIn: parent; text: b.texto; color: "white"; font.family: Tema.fonte; font.pixelSize: Tema.corpo }
        HoverHandler { id: hb }
        TapHandler { enabled: b.ativo; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: b.clicado() }
    }
}
