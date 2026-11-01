// Nome e símbolo de um aparelho de som (objeto do módulo de áudio do Plasma), usados pelo app Som
// da ilha e pelo Som da Central. USB e Bluetooth pelo nome do produto; HDMI com o nome do monitor;
// placa da placa-mãe pela porta; os do notebook (UCM) pelo papel.
.pragma library

function nome(o) {
    var n = (o.ports[o.activePortIndex] || {}).name || ""
    var p = o.properties || {}
    if (/Speaker|analog-output-speaker/.test(n)) return "Alto-falantes"
    if (/Headphone|analog-output-headphones/.test(n)) return "Fones de ouvido"
    if (/Headset/.test(n)) return "Microfone do fone"
    if (/hdmi|HDMI/.test(n)) return p["node.nick"] && !/HDMI/i.test(p["node.nick"]) ? "HDMI · " + p["node.nick"] : "HDMI"
    if (/iec958/.test(n)) return "Óptica (S/PDIF)"
    if (p["device.api"] === "bluez5") return o.description
    if (p["device.bus"] === "usb") return p["node.nick"] || p["device.product.name"] || o.description
    if (/front-mic/.test(n)) return "Microfone frontal"
    if (/rear-mic/.test(n)) return "Microfone traseiro"
    if (/linein/.test(n)) return "Entrada de linha"
    if (/Mic|mic/.test(n)) return "Microfone"
    if (/analog-output/.test(n)) return "Saída analógica"
    return o.description.replace(/ interno \(Redrix\)$/, "").replace(/ \(Redrix\)$/, "")
                        .replace(/ (Analog|Digital) (Stereo|Mono|Surround [0-9.]+)( \(.*\))?$/, "")
}

function simbolo(o, entrada) {
    var n = (o.ports[o.activePortIndex] || {}).name || ""
    var p = o.properties || {}
    if (p["device.api"] === "bluez5" || /head/i.test(o.formFactor) || /Headphone|Headset|headphones/.test(n)) return entrada ? "headset" : "headphones"
    if (/hdmi|HDMI|DisplayPort/.test(n)) return "monitor"
    return entrada ? "microphone" : "speaker-high"
}
