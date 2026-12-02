// Retângulo de cantos contínuos (squircle), como os da Apple, no lugar do Rectangle de cantos
// circulares: mesmos nomes (color, radius, border.width, border.color). Suavização 0,6 (iOS/macOS),
// o mesmo cálculo da AreaDeVidro (o desfoque segue o mesmo contorno). Raio na metade do lado menor
// vira pílula, como no Mac.
import QtQuick
import QtQuick.Shapes

Shape {
    id: sq
    property color color: "white"
    property real radius: 0
    property real suavizacao: 0.6
    property Borda border: Borda { }
    // seta de balão embaixo, apontando para baixo: centro em x (negativo = sem seta). Faz parte do mesmo
    // contorno (cor, borda e desfoque contínuos) e passa alturaSeta para fora da altura do item
    property real seta: -1
    readonly property real alturaSeta: 9
    property var tracejado: []                // ex.: [4, 5] deixa a borda tracejada
    property color corFim: "transparent"     // com cor aqui, degradê vertical de color até corFim
    // imagem (ou outro item que dê textura) desenhada dentro do contorno: cantos arredondados sem
    // MultiEffect com máscara, que derrubava o processo quando a escala da tela mudava (#29)
    property Item preenchimento: null
    readonly property bool degrade: corFim.a > 0
    preferredRendererType: Shape.CurveRenderer

    // metade da base da seta: pé curvo (raio 6), lado a 45° e ponta redonda (raio 3); igual à setaPara do vidro.cpp
    function trechoSeta(cx, y, h) {
        const pe = 6, ponta = 3, k = Math.SQRT1_2
        const lado = h - (1 - k) * (pe + ponta), meia = k * (pe + ponta) + lado
        return ` L ${cx + meia} ${y} a ${pe} ${pe} 0 0 0 ${-k * pe} ${(1 - k) * pe} l ${-lado} ${lado}`
            + ` a ${ponta} ${ponta} 0 0 1 ${-2 * k * ponta} 0 l ${-lado} ${-lado} a ${pe} ${pe} 0 0 0 ${-k * pe} ${-(1 - k) * pe}`
    }
    function caminho(x0, y0, w, h, raio, seta = -1) {
        const limite = Math.min(w, h) / 2
        const r = Math.max(0, Math.min(raio, limite))
        if (w <= 0 || h <= 0) return ""
        if (r <= 0) return `M ${x0} ${y0} H ${x0 + w} V ${y0 + h} H ${x0} Z`
        const rad = Math.PI / 180
        const s = Math.min(suavizacao, limite / r - 1)
        const p = Math.min((1 + s) * r, limite)
        const arco = 90 * (1 - s)
        const secao = Math.sin(arco / 2 * rad) * r * Math.SQRT2
        const alfa = (90 - arco) / 2
        const p34 = r * Math.tan(alfa / 2 * rad)
        const beta = 45 * s
        const c = p34 * Math.cos(beta * rad)
        const d = c * Math.tan(beta * rad)
        const b = (p - secao - c - d) / 3
        const a = 2 * b
        const abc = a + b + c, bc = b + c
        return `M ${x0 + w - p} ${y0}`
            + ` c ${a} 0 ${a + b} 0 ${abc} ${d} a ${r} ${r} 0 0 1 ${secao} ${secao} c ${d} ${c} ${d} ${bc} ${d} ${abc}`
            + ` L ${x0 + w} ${y0 + h - p}`
            + ` c 0 ${a} 0 ${a + b} ${-d} ${abc} a ${r} ${r} 0 0 1 ${-secao} ${secao} c ${-c} ${d} ${-bc} ${d} ${-abc} ${d}`
            + (seta >= 0 ? trechoSeta(seta, y0 + h, alturaSeta) : "")
            + ` L ${x0 + p} ${y0 + h}`
            + ` c ${-a} 0 ${-(a + b)} 0 ${-abc} ${-d} a ${r} ${r} 0 0 1 ${-secao} ${-secao} c ${-d} ${-c} ${-d} ${-bc} ${-d} ${-abc}`
            + ` L ${x0} ${y0 + p}`
            + ` c 0 ${-a} 0 ${-(a + b)} ${d} ${-abc} a ${r} ${r} 0 0 1 ${secao} ${-secao} c ${c} ${-d} ${bc} ${-d} ${abc} ${-d} Z`
    }

    LinearGradient {
        id: degrade
        x1: 0; y1: 0; x2: 0; y2: sq.height
        GradientStop { position: 0; color: sq.color }
        GradientStop { position: 1; color: sq.corFim }
    }
    ShapePath {
        fillColor: sq.color
        fillGradient: sq.degrade ? degrade : null
        fillItem: sq.preenchimento
        strokeWidth: sq.border.width > 0 ? sq.border.width : -1
        strokeColor: sq.border.width > 0 ? sq.border.color : "transparent"
        strokeStyle: sq.tracejado.length > 0 ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: sq.tracejado.length > 0 ? sq.tracejado : [4, 2]
        // a borda fica por dentro, como a do Rectangle
        PathSvg {
            readonly property real m: sq.border.width / 2
            path: sq.caminho(m, m, sq.width - 2 * m, sq.height - 2 * m, sq.radius - m, sq.seta)
        }
    }
}
