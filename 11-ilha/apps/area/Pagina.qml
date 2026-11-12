// App "area": histórico da área de transferência (Klipper). Clicar copia de novo. Senhas e chaves
// aparecem mascaradas (passar o mouse mostra).
import QtQuick
import QtQuick.Controls
import QtMultimedia
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5S
import org.redrix.vidro
import "../comum"

Item {
    id: pagina
    property var ilha: null
    property var itens: []
    readonly property string script: Qt.resolvedUrl("area.py").toString().replace("file://", "")
    property int copiado: -1
    P5S.DataSource {
        id: exec; engine: "executable"; interval: 3000
        connectedSources: ["python3 '" + pagina.script + "'"]
        onNewData: (f, d) => { if (f.includes(" copiar ")) { disconnectSource(f); return } try { pagina.itens = JSON.parse(d["stdout"]) } catch (e) {} }
    }
    readonly property real altura: 186
    Text { visible: !pagina.itens.length; anchors.centerIn: parent; text: "Nada copiado ainda"; color: ilha.secundario; font.pixelSize: Tema.corpo }
    ListView {
        anchors.fill: parent; clip: true; spacing: 2
        model: pagina.itens
        delegate: Rectangle {
            required property var modelData
            required property int index
            width: ListView.view.width; height: 30; radius: 8
            color: hl.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            Text {
                x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; elide: Text.ElideRight
                textFormat: Text.PlainText
                text: parent.modelData.segredo && !hl.hovered ? "••••••••••" : parent.modelData.texto.replace(/\s+/g, " ")
                color: index === 0 ? "white" : Qt.rgba(1, 1, 1, 0.82); font.pixelSize: Tema.corpo
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                text: pagina.copiado === parent.modelData.i ? "copiado" : index === 0 ? "atual" : ""
                color: pagina.copiado === parent.modelData.i ? Tema.verde : ilha.secundario; font.pixelSize: Tema.subtitulo
            }
            HoverHandler { id: hl }
            TapHandler { onTapped: { exec.connectSource("python3 '" + pagina.script + "' copiar " + parent.modelData.i + " #" + Date.now()); pagina.copiado = parent.modelData.i } }
        }
    }
}
