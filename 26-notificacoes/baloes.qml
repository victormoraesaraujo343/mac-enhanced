// Servidor de notificações com os balões do macOS 26/27, sobre o backend do próprio KDE
// (org.kde.notificationmanager: o mesmo modelo, ações, respostas, trabalhos e "Não Perturbe"
// que o applet do Plasma usa). O applet de notificações sai da bandeja (instalar-baloes.sh);
// este processo passa a ser o org.freedesktop.Notifications.
// Balão: canto superior direito, abaixo da barra; cartão escuro de 18 pt de raio, ícone do app à
// esquerda, título em negrito, texto em 2 linhas, "agora" à direita; ao passar o mouse aparecem o
// × (canto) e os botões de ação; tocar abre o app (ação padrão). Some em 5 s (pausa no hover).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NM
import org.redrix.vidro

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Notificações"
    width: 392
    height: Math.max(1, coluna.height + 16)

    LayerShell.Window.scope: "notificacoes"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.top: 2
    LayerShell.Window.margins.right: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    // a janela só pega clique onde há balão
    AreaDeEntrada { visible: false }

    readonly property color texto: Qt.rgba(1, 1, 1, 0.92)
    readonly property color texto2: Qt.rgba(1, 1, 1, 0.6)

    // Não Perturbe: a mesma conta que o applet do Plasma fazia (Globals.qml), agora aqui:
    // "Não Perturbe até…" das configurações, apps que pedem inibição (o Foco da Central faz isso)
    // e telas espelhadas. O resultado vai para o servidor (histórico "adicionadas durante…").
    NM.Settings { id: ajustesNoti; live: true }
    property real agora: Date.now()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: win.agora = Date.now() }
    readonly property bool naoPerturbe: {
        if (!NM.Server.valid) return false
        let i = false
        const ate = ajustesNoti.notificationsInhibitedUntil
        if (!isNaN(ate.getTime())) i = i || (win.agora < ate.getTime())
        if (ajustesNoti.notificationsInhibitedByApplication) i = true
        if (ajustesNoti.inhibitNotificationsWhenScreensMirrored && ajustesNoti.screensMirrored) i = true
        return i
    }
    onNaoPerturbeChanged: NM.Server.inhibited = naoPerturbe
    Component.onCompleted: NM.Server.inhibited = naoPerturbe

    NM.Notifications {
        id: noti
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false   // as que chegaram no Foco vão só para a Central de Notificações
        showJobs: true
        showNotifications: true
        // Não Perturbe/Foco (inibição): só as críticas aparecem, como no Mac
        urgencies: win.naoPerturbe ? NM.Notifications.CriticalUrgency
                   : (NM.Notifications.CriticalUrgency | NM.Notifications.NormalUrgency | NM.Notifications.LowUrgency)
        sortMode: NM.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NM.Notifications.GroupDisabled
        limit: 4
    }
    // para os testes: quantos balões e títulos
    ServicoDBus {
        nome: "org.redrix.Baloes"
        estado: NM.Server.valid + "|" + rep.count + "|" + titulos + "|inibido=" + win.naoPerturbe + "|servidor=" + NM.Server.inhibited
        property string titulos: { let t = []; for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it && it.visible) t.push(it.titulo) } return t.join(";") }
    }

    Column {
        id: coluna
        x: 8; y: 8; width: win.width - 16
        spacing: 8
        move: Transition { NumberAnimation { properties: "y"; duration: 220; easing.type: Easing.OutCubic } }

        Repeater {
            id: rep
            model: noti
            delegate: Item {
                id: balao
                required property int index
                required property var model
                readonly property string titulo: model.summary || model.applicationName || ""
                readonly property bool trabalho: model.type === NM.Notifications.JobType
                readonly property bool critica: model.urgency === NM.Notifications.CriticalUrgency
                readonly property var acoes: (model.actionNames || []).map((n, i) => ({ n: n, t: (model.actionLabels || [])[i] }))
                                                .filter(a => a.n !== "default" && a.t)
                width: coluna.width
                height: doFoco ? 0 : cartao.height
                function idx() { return noti.index(balao.index, 0) }
                // chegou durante o Foco/Não Perturbe: no Mac ela vai só para a Central, sem balão
                // (o filtro showAddedDuringInhibition do modelo não a tira sozinho)
                readonly property bool doFoco: model.wasAddedDuringInhibition === true && !critica && !win.naoPerturbe
                visible: !doFoco
                Component.onCompleted: if (doFoco) Qt.callLater(() => noti.expire(balao.idx()))
                Component.onCompleted: console.warn("balao", balao.titulo, "durante=", balao.model.wasAddedDuringInhibition)

                AreaDeEntrada { anchors.fill: parent }

                // some sozinho (o Mac: ~5 s); críticas, residentes e trabalhos ficam
                Timer {
                    interval: balao.model.timeout > 0 ? Math.max(4000, balao.model.timeout) : 5000
                    running: !balao.trabalho && !balao.critica && balao.model.timeout !== 0 && !hb.hovered
                    onTriggered: noti.expire(balao.idx())
                }
                HoverHandler { id: hb }

                Item {
                    id: cartao
                    width: parent.width
                    height: Math.max(66, conteudo.height + 24)
                    x: entrou ? 0 : 40
                    opacity: entrou ? 1 : 0
                    property bool entrou: false
                    Component.onCompleted: entrou = true
                    Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    AreaDeVidro { anchors.fill: parent; raio: 18; contraste: true }
                    Rectangle {
                        anchors.fill: parent; radius: 18
                        color: Qt.rgba(0.11, 0.11, 0.13, hb.hovered ? 0.88 : 0.80)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                    }
                    Kirigami.Icon {
                        id: ic
                        x: 12; y: 14; width: 36; height: 36
                        source: balao.model.applicationIconName || balao.model.iconName || balao.model.desktopEntry || "preferences-desktop-notification"
                        fallback: "preferences-desktop-notification"
                    }
                    Column {
                        id: conteudo
                        x: 58; y: 12; width: parent.width - x - 14
                        spacing: 2
                        Item {
                            width: parent.width; height: 18
                            Text {
                                width: parent.width - 52; elide: Text.ElideRight
                                text: balao.titulo; color: win.texto
                                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.DemiBold
                            }
                            Text {
                                anchors.right: parent.right
                                text: balao.trabalho ? (balao.model.percentage + "%") : "agora"
                                color: win.texto2; font.family: "Inter"; font.pixelSize: 11
                            }
                        }
                        Text {
                            visible: text !== ""
                            width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: balao.model.body || ""
                            color: Qt.rgba(1, 1, 1, 0.80); font.family: "Inter"; font.pixelSize: 13
                        }
                        Rectangle {   // trabalho (cópia, download): barra de progresso
                            visible: balao.trabalho
                            width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.16)
                            Rectangle { height: parent.height; radius: 2.5; color: "#0a84ff"; width: parent.width * (balao.model.percentage || 0) / 100 }
                        }
                        // ações (no hover, como os botões que o Mac mostra ao passar o mouse)
                        Row {
                            visible: balao.acoes.length > 0 && (hb.hovered || balao.critica || balao.model.timeout === 0)
                            spacing: 6; topPadding: 6
                            Repeater {
                                model: balao.acoes
                                Rectangle {
                                    required property var modelData
                                    height: 26; width: tb.implicitWidth + 22; radius: 13
                                    color: Qt.rgba(1, 1, 1, hbt.hovered ? 0.22 : 0.13)
                                    Text { id: tb; anchors.centerIn: parent; text: modelData.t; color: "white"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    HoverHandler { id: hbt }
                                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: noti.invokeAction(balao.idx(), modelData.n, NM.Notifications.Close) }
                                }
                            }
                        }
                    }
                    // tocar no balão: ação padrão (abre o app), como no Mac
                    TapHandler {
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: {
                            if (balao.model.hasDefaultAction) noti.invokeDefaultAction(balao.idx(), NM.Notifications.Close)
                            else noti.expire(balao.idx())
                        }
                    }
                    // × no canto (hover)
                    Rectangle {
                        visible: hb.hovered && balao.model.closable !== false
                        x: -6; y: -6; width: 22; height: 22; radius: 11
                        color: Qt.rgba(0.22, 0.22, 0.25, 1); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                        Icone { anchors.centerIn: parent; width: 10; height: 10; nome: "x"; peso: "bold"; cor: win.texto }
                        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: noti.close(balao.idx()) }
                    }
                }
            }
        }
    }
}
