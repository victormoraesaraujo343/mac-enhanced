// Sessão: um processo só para as peças que ficam sempre carregadas e são desenhadas por software
// (HUD de volume/brilho, menu do botão verde, Apps, Spotlight, Central de Controle e de Notificações). Cada uma continua sendo o próprio
// arquivo e a própria janela; juntas, o Qt, o QML e as bibliotecas ficam carregados uma vez só
// (eram 4 processos de ~75–140 MB). Dock e ilha ficam à parte (usam efeitos de GPU), e as
// notificações também (são o servidor de notificações da sessão: isoladas, uma falha aqui não as derruba).
// Rodar: qml6 sessao.qml -- --residente   (o redrix-sessao.service faz isso)
import QtQuick

QtObject {
    id: sessao
    // Central de Controle e Central de Notificações também, para seguir o dedo (#38, #39): sem estarem
    // carregadas, abrir levava o tempo de subir um processo
    readonly property var pecas: ["../25-hud/hud.qml", "../27-janelas/menu-verde.qml", "../12-apps/apps.qml", "../30-spotlight/spotlight.qml",
                                  "../13-central-controle/central.qml", "../26-notificacoes/notificacoes.qml",
                                  // #45: tela preta antes de desligar o monitor (só é chamada pelo PowerDevil)
                                  "../34-repouso/repouso.qml"]
    property var objetos: []
    Component.onCompleted: {
        const l = []
        for (const p of pecas) {
            const c = Qt.createComponent(Qt.resolvedUrl(p))
            if (c.status === Component.Ready) l.push(c.createObject(sessao))
            else console.warn("sessão: não carregou", p, c.errorString())
        }
        objetos = l
    }
}
