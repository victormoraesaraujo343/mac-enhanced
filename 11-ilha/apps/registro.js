// Registro dos apps da ilha: a ÚNICA lista que a ilha consulta para montar a tela Apps, os botões
// laterais, o tamanho de cada página e o que carregar. Para criar um app, veja apps/README.md.
//
// Campos:
//   id        identificador (também o nome da pasta, se o app tiver arquivo próprio)
//   nome      como aparece na tela Apps e no nome do botão lateral
//   icone     ícone Phosphor (15-icones), sem o "-fill"
//   cor       cor do ícone na tela Apps (um tom por app, como os do Mac)
//   largura   344 (estreita, como Música e Timer) ou 504 (larga)
//   altura    altura do conteúdo da página, em pt (sem a faixa de cima e a margem)
//   pagina    caminho do QML do app, relativo a 11-ilha/ ("embutida" só para a tela Apps, que é da ilha)
//   naGrade   false esconde da tela Apps (a própria tela Apps)
.pragma library

var apps = [
    { id: "musica",     nome: "Música",     icone: "music-note-simple", cor: "#ff375f", largura: 344, altura: 146, pagina: "apps/musica/Pagina.qml" },
    { id: "prateleira", nome: "Prateleira", icone: "tray",              cor: "#64d2ff", largura: 504, altura: 150, pagina: "apps/prateleira/Pagina.qml" },
    { id: "timer",      nome: "Timer",      icone: "timer",             cor: "#ff9f0a", largura: 344, altura: 170, pagina: "apps/timer/Pagina.qml" },
    { id: "agentes",    nome: "Agentes",    icone: "sparkle",           cor: "#d97757", largura: 504, altura: 170, pagina: "apps/agentes/Pagina.qml" },
    { id: "notas",      nome: "Notas",      icone: "note-pencil",       cor: "#ffd60a", largura: 504, altura: 186, pagina: "apps/notas/Pagina.qml" },
    { id: "sistema",    nome: "Sistema",    icone: "cpu",               cor: "#30d158", largura: 504, altura: 110, pagina: "apps/sistema/Pagina.qml" },
    { id: "downloads",  nome: "Downloads",  icone: "download-simple",   cor: "#0a84ff", largura: 504, altura: 150, pagina: "apps/downloads/Pagina.qml" },
    { id: "celular",    nome: "Celular",    icone: "device-mobile",     cor: "#30d158", largura: 504, altura: 96,  pagina: "apps/celular/Pagina.qml" },
    { id: "rede",       nome: "Rede",       icone: "globe",             cor: "#64d2ff", largura: 504, altura: 150, pagina: "apps/rede/Pagina.qml" },
    { id: "area",       nome: "Copiados",   icone: "clipboard-text",    cor: "#ac8e68", largura: 504, altura: 186, pagina: "apps/area/Pagina.qml" },
    { id: "camera",     nome: "Câmera",     icone: "camera",            cor: "#8e8e93", largura: 344, altura: 194, pagina: "apps/camera/Pagina.qml" },
    { id: "som",        nome: "Som",        icone: "speaker-high",      cor: "#5e5ce6", largura: 504, altura: 120, pagina: "apps/som/Pagina.qml" },
    { id: "foco",       nome: "Foco",       icone: "brain",             cor: "#bf5af2", largura: 504, altura: 140, pagina: "apps/foco/Pagina.qml" },
    { id: "lembretes",  nome: "Lembretes",  icone: "bell-ringing",      cor: "#64d2ff", largura: 504, altura: 150, pagina: "apps/lembretes/Pagina.qml" },
    { id: "ajustes",    nome: "Ajustes",    icone: "gear-six",          cor: "#98989d", largura: 504, altura: 236, pagina: "apps/ajustes/Pagina.qml" },
    { id: "secoes",     nome: "Apps",       icone: "squares-four",      cor: "#ffffff", largura: 504, altura: 180, pagina: "embutida", naGrade: false }
]

// botões laterais da ilha aberta, na ordem: esquerda (2), direita (2), embaixo (1)
var atalhosPadrao = ["secoes", "timer", "agentes", "prateleira", "musica"]

function app(id) {
    for (var i = 0; i < apps.length; i++) if (apps[i].id === id) return apps[i]
    return null
}

function daGrade(ocultos) {
    return apps.filter(function (a) { return a.naGrade !== false && (ocultos || []).indexOf(a.id) < 0 })
}
