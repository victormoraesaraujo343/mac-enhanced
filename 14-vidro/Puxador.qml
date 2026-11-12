// Puxador: um painel que segue o dedo, como no iPad (#38, #39, #40). O 24-gestos/gestos.py avisa a
// peça pelo DBus a cada evento do dedo; a peça repassa aqui:
//   puxar(px)    o dedo andou px desde onde começou (para o lado que abre)
//   soltar(vps)  o dedo saiu, com velocidade vps (px/s, positiva = para o lado que abre)
// progresso vai de 0 (fechado) a 1 (aberto) e passa um pouco de 1 como elástico. Enquanto o dedo está
// na tela, progresso desenha onde o dedo estava um intervalo de eventos atrás, interpolado (o dedo
// manda ~80–120 eventos por segundo e a tela desenha 60: com o último evento, os passos saíam
// desiguais). Ao soltar, conta o embalo (um peteleco abre antes da metade) e uma mola leva ao fim
// partindo da velocidade do dedo. Quando a mola para, emite chegou(aberto).
// Uso:  Puxador { id: pux; distancia: 400; onChegou: (aberto) => { if (!aberto) esconder() } }
import QtQuick

Item {
    id: p
    visible: false
    property real distancia: 300            // px do dedo para abrir de todo
    property real progresso: 0
    property bool puxando: false
    property bool aberto: false             // para onde a mola vai (ou foi)
    readonly property bool emMovimento: puxando || mola.running
    signal comecou()
    signal chegou(bool aberto)

    property var amostras: []               // [ms, progresso] dos últimos eventos do dedo
    property real vel: 0                    // progresso por segundo (mola)

    function elastico(x) { return x <= 1 ? Math.max(0, x) : 1 + 0.12 * (1 - 1 / (1 + (x - 1) / 0.3)) }

    function puxar(px) {
        const v = px / Math.max(1, distancia)
        amostras = amostras.slice(-7).concat([[Date.now(), v]])
        if (!puxando) {
            mola.running = false
            progresso = elastico(v); puxando = true
            comecou()
        }
    }
    function soltar(vps) {
        if (!puxando) return
        const ultimo = amostras.length ? amostras[amostras.length - 1][1] : progresso
        const v = Math.max(-4000, Math.min(4000, vps)) / Math.max(1, distancia)
        puxando = false; amostras = []
        // onde o dedo pararia com o embalo (como o iOS projeta o gesto)
        ir(ultimo + v * 0.15 >= 0.5, v)
    }
    // abrir ou fechar com a mola, partindo da velocidade v (progresso por segundo)
    function ir(abrir, v) { aberto = abrir; vel = v || 0; mola.running = true }
    function zerar() { mola.running = false; puxando = false; amostras = []; progresso = 0; aberto = false; vel = 0 }

    FrameAnimation {
        running: p.puxando
        onTriggered: {
            const a = p.amostras, n = a.length
            if (n === 0) return
            if (n === 1) { p.progresso = p.elastico(a[0][1]); return }
            const intervalo = Math.max(8, Math.min(25, (a[n - 1][0] - a[0][0]) / (n - 1)))
            const t = Date.now() - intervalo
            let v = a[n - 1][1]
            if (t <= a[0][0]) v = a[0][1]
            else for (let i = n - 1; i > 0; i--)
                if (a[i - 1][0] <= t) { const f = Math.min(1, (t - a[i - 1][0]) / Math.max(1, a[i][0] - a[i - 1][0])); v = a[i - 1][1] + (a[i][1] - a[i - 1][1]) * f; break }
            p.progresso = p.elastico(v)
        }
    }
    // mola (resposta 0,38 s, amortecimento 0,9: como as do iOS, quase sem quicar), em passos de até 4 ms
    FrameAnimation {
        id: mola
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), resp = 0.38, amort = 0.9
            const k = Math.pow(2 * Math.PI / resp, 2), c = 4 * Math.PI * amort / resp, alvo = p.aberto ? 1 : 0
            let x = p.progresso, v = p.vel
            const n = Math.max(1, Math.ceil(dt / 0.004)), h = dt / n
            for (let i = 0; i < n; i++) { v += (-k * (x - alvo) - c * v) * h; x += v * h }
            const fim = Math.abs(x - alvo) < 0.002 && Math.abs(v) < 0.02
            if (fim) { x = alvo; v = 0 }
            p.vel = v; p.progresso = x
            if (fim) { running = false; p.chegou(p.aberto) }
        }
    }
}
