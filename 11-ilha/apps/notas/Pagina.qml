// App "notas" da ilha (registrado em apps/registro.js). Recebe a janela da ilha em "ilha".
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
    Item {
        anchors.fill: parent
        Row {   // abas
            id: abasNotas
            spacing: 6; height: 26
            Repeater {
                model: ilha.notas
                Rectangle {
                    required property var modelData
                    required property int index
                    height: 26; width: Math.min(130, ta.implicitWidth + 24); radius: 13
                    color: ilha.notaAtual === index ? Tema.realceForte : Qt.rgba(1, 1, 1, hab.hovered ? 0.08 : 0.04)
                    Text { id: ta; anchors.centerIn: parent; width: Math.min(110, implicitWidth); elide: Text.ElideRight
                           text: (modelData.texto.split("\n")[0].replace(/^#+\s*/, "") || "Nota " + modelData.n); color: "white"; font.pixelSize: Tema.subtitulo }
                    HoverHandler { id: hab }
                    TapHandler { onTapped: ilha.notaAtual = index; onDoubleTapped: ilha.apagarNota(index) }
                }
            }
            Rectangle {
                width: 26; height: 26; radius: 13; color: Qt.rgba(1, 1, 1, hmaisn.hovered ? 0.14 : 0.06)
                Icone { anchors.centerIn: parent; width: 12; height: 12; nome: "plus"; peso: "bold"; cor: "white" }
                HoverHandler { id: hmaisn }
                TapHandler { onTapped: ilha.novaNota() }
            }
        }
        Rectangle {   // Markdown: editar | ver
            anchors.right: parent.right; height: 26; width: tmd.implicitWidth + 20; radius: 13
            color: ilha.notaPrevia ? Tema.realceForte : Qt.rgba(1, 1, 1, 0.06)
            Text { id: tmd; anchors.centerIn: parent; text: ilha.notaPrevia ? "Editar" : "Ver Markdown"; color: "white"; font.pixelSize: Tema.subtitulo }
            TapHandler { onTapped: ilha.notaPrevia = !ilha.notaPrevia }
        }
        Squircle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: abasNotas.bottom; topMargin: 8 }
            radius: 16; color: Qt.rgba(1, 1, 1, 0.045)
            Flickable {
                id: rolarNota
                anchors.fill: parent; anchors.margins: 12; clip: true
                contentHeight: ilha.notaPrevia ? previa.height : editor.height
                TextEdit {
                    id: editor
                    visible: !ilha.notaPrevia
                    width: rolarNota.width; height: Math.max(rolarNota.height, implicitHeight)
                    wrapMode: TextEdit.Wrap; color: "white"; selectionColor: Tema.azulSelecao
                    font.family: Tema.fonte; font.pixelSize: Tema.corpo
                    text: (ilha.notas[ilha.notaAtual] || {}).texto || ""
                    onTextChanged: if (activeFocus) salvarAtraso.restart()
                    Timer { id: salvarAtraso; interval: 700; onTriggered: ilha.salvarNota(ilha.notaAtual, editor.text) }
                    Text { visible: editor.text === ""; text: "Escreva aqui… (salva sozinho)"; color: Qt.rgba(1, 1, 1, 0.35); font: editor.font }
                }
                Text {
                    id: previa
                    visible: ilha.notaPrevia
                    width: rolarNota.width; wrapMode: Text.Wrap; textFormat: Text.MarkdownText
                    text: (ilha.notas[ilha.notaAtual] || {}).texto || ""; color: "white"; font.pixelSize: Tema.corpo
                }
            }
            // a ilha precisa do teclado para escrever
            TapHandler { onTapped: { ilha.requestActivate(); editor.forceActiveFocus() } }
        }
    }
}
