pragma Singleton
import QtQuick

// Medidas do macOS usadas por todas as peças (import org.redrix.vidro → Tema.corpo, Tema.texto...).
// Mudar aqui muda em todas. Nomes seguem os estilos do macOS (texto, cores do sistema no modo escuro).
QtObject {
    // texto: família e tamanhos dos estilos do macOS
    readonly property string fonte: "Inter"
    readonly property int nota: 10            // footnote / caption
    readonly property int subtitulo: 11       // subheadline
    readonly property int chamada: 12         // callout
    readonly property int corpo: 13           // body / headline
    readonly property int titulo3: 15
    readonly property int titulo2: 17
    readonly property int titulo1: 22
    readonly property int tituloGrande: 26

    // cores do sistema (modo escuro)
    readonly property color azul: "#0a84ff"
    readonly property color azulSelecao: "#0a64d6"
    readonly property color verde: "#30d158"
    readonly property color vermelho: "#ff453a"
    readonly property color laranja: "#ff9f0a"

    // texto sobre o vidro escuro
    readonly property color texto: Qt.rgba(1, 1, 1, 0.92)
    readonly property color rotulo: Qt.rgba(1, 1, 1, 0.85)
    readonly property color textoSecundario: Qt.rgba(1, 1, 1, 0.55)

    // contornos e realces brancos sobre o vidro
    readonly property color contorno: Qt.rgba(1, 1, 1, 0.12)
    readonly property color separador: Qt.rgba(1, 1, 1, 0.10)
    readonly property color realceSutil: Qt.rgba(1, 1, 1, 0.065)
    readonly property color realce: Qt.rgba(1, 1, 1, 0.10)
    readonly property color realceMedio: Qt.rgba(1, 1, 1, 0.12)
    readonly property color realceForte: Qt.rgba(1, 1, 1, 0.16)
}
