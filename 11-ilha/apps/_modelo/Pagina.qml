// Modelo de app da ilha. Copie esta pasta para apps/<id>/ e registre o app em apps/registro.js
// com  pagina: "apps/<id>/Pagina.qml". A página ocupa a área de conteúdo da ilha aberta (largura
// e altura do registro); a ilha a carrega só enquanto ela está aberta.
//
// O que a ilha entrega em "ilha" (é a janela da ilha, ilha.qml):
//   ilha.secundario, ilha.laranja        cores de texto e destaque
//   ilha.secao = "outro-id"              abre outro app
//   ilha.fechar()                        fecha a ilha
//   ilha.avisar(texto, cor, ms, prio)    mostra um aviso na pílula fechada
// Componentes do módulo org.redrix.vidro: Icone { nome; peso; cor }, AreaDeVidro, ServicoDBus.
import QtQuick
import org.redrix.vidro

Item {
    property var ilha: null

    Column {
        anchors.centerIn: parent
        spacing: 8
        Icone { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 28; nome: "puzzle-piece"; cor: "white" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "App de modelo"; color: "white"; font.pixelSize: Tema.titulo3; font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Copie apps/_modelo para começar um app novo"; color: ilha ? ilha.secundario : "gray"; font.pixelSize: Tema.chamada
        }
    }
}
