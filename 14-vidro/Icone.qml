// Ícone do pack Phosphor (15-icones), recolorido. Ex.: Icone { nome: "wifi-high"; peso: "fill" }
import QtQuick
import QtCore
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property string nome
    property string peso: "fill"          // fill | regular | bold
    property color cor: "white"
    readonly property string pasta: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/icones/phosphor/"
    source: nome ? pasta + peso + "/" + nome + (peso === "regular" ? "" : "-" + peso) + ".svg" : ""
    isMask: true
    color: cor
    roundToIconSize: false
}
