#!/usr/bin/env bash
# Barra de cima no estilo do macOS 27 (sem sudo):
# - relógio próprio (org.redrix.relogio): "Sáb 31 out  22:51" em 13 pt, no lugar do relógio digital;
# - bandeja enxuta como a do Mac: só bateria (com %) e Wi-Fi à vista; o resto fica no menu
#   (volume, brilho, Bluetooth e música estão na Central de Controle).
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "rode SEM sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
# o plasmashell precisa achar o módulo org.redrix.vidro (menu do app usa o MenuDBus)
D=~/.config/systemd/user/plasma-plasmashell.service.d; mkdir -p "$D"
printf '[Service]\nEnvironment=QML_IMPORT_PATH=%%h/.local/lib/qt6/qml\n' > "$D/redrix-qml.conf"
systemctl --user daemon-reload
mkdir -p ~/.local/bin && ln -sf "$HERE/menu-maca" ~/.local/bin/menu-maca
# Forçar Encerrar Aplicativos (⌥⌘⎋ = Meta+Alt+Esc), como no Mac
ln -sf "$HERE/encerrar-apps" ~/.local/bin/encerrar-apps
mkdir -p ~/.local/share/applications
sed "s|@ENCERRAR@|$HOME/.local/bin/encerrar-apps|" "$HERE/redrix-encerrar.desktop" > ~/.local/share/applications/redrix-encerrar.desktop
python3 - <<'PY'
import dbus
ga = dbus.Interface(dbus.SessionBus().get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
ident = dbus.Array(["redrix-encerrar.desktop", "_launch", "Forçar Encerrar Aplicativos", "Forçar Encerrar Aplicativos"], signature="s")
ga.doRegister(ident)
seq = dbus.Array([dbus.Struct((dbus.Array([0x10000000 | 0x08000000 | 0x01000000], signature="i"),), signature="(ai)")], signature="(ai)")
ga.setShortcutKeys(ident, seq, dbus.UInt32(0x2 | 0x4))
PY
for pkg in org.redrix.relogio org.redrix.maca org.redrix.status org.redrix.menuapp; do
  kpackagetool6 -t Plasma/Applet -u "$HERE/$pkg" 2>/dev/null || kpackagetool6 -t Plasma/Applet -i "$HERE/$pkg"
done
# KDE recém-instalado só tem o painel de baixo (que o Dock tira): cria a barra de cima em cada tela sem ela
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript '
var tem = {};
panels().forEach(function (p) { if (p.location === "top") tem[p.screen] = true; });
for (var i = 0; i < screenCount; i++) {
  if (tem[i]) continue;
  var p = new Panel("org.kde.panel");
  p.screen = i; p.location = "top"; p.height = 28; p.floating = false;
  p.addWidget("luisbocanegra.panel.colorizer");
  p.addWidget("org.kde.plasma.panelspacer");
  p.addWidget("org.kde.plasma.systemtray");
  p.addWidget("org.kde.plasma.digitalclock");
}'
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript '
// barra de qualquer aparelho: saem lançadores (o do KDE ou outros), seletor de áreas de trabalho e
// lista de janelas; a maçã própria (org.redrix.maca) vem primeiro: o menu é uma janela à parte
// (menu-maca.qml), não o popup do plasmoide (que não abria no painel de cima). Sem appmenu do KDE,
// o menu do app entra logo depois dela (se houver, é trocado na mesma posição mais abaixo).
// (o nome do app agora vem do próprio menu do app, sem o application-title-bar)
var SAEM = /(kickoff|kicker|kickerdash|launcher|pager|taskmanager|icontasks|windowlist|application-title-bar)/i;
// A barra pode ser um painel só ou duas metades em volta do notch: maçã e menu do app ficam em um
// painel por tela, o que não tem a bandeja (se todos tiverem, o primeiro); dos outros, eles saem.
var doMenu = {};
panels().forEach(function (p) {
  if (p.location !== "top") return;
  var atual = doMenu[p.screen];
  if (!atual || (atual.widgets("org.kde.plasma.systemtray").length && !p.widgets("org.kde.plasma.systemtray").length)) doMenu[p.screen] = p;
});
panels().forEach(function (p) {
  if (p.location !== "top") return;
  p.widgets().forEach(function (w) { if (SAEM.test(w.type)) w.remove(); });
  if (doMenu[p.screen].id !== p.id) {
    p.widgets().forEach(function (w) { if (w.type === "org.redrix.maca" || w.type === "org.redrix.menuapp") w.remove(); });
    return;
  }
  var maca = p.widgets("org.redrix.maca")[0] || p.addWidget("org.redrix.maca");
  var menu = p.widgets("org.redrix.menuapp")[0] || (p.widgets("org.kde.plasma.appmenu")[0] ? null : p.addWidget("org.redrix.menuapp"));
  var o0 = p.widgetIds.filter(function (i) { return i !== maca.id && !(menu && i === menu.id); });
  if (menu) o0.unshift(menu.id);
  o0.unshift(maca.id);
  p.currentConfigGroup = ["General"]; p.writeConfig("AppletOrder", o0.join(";"));
});
panels().forEach(function (p) {
  var bandeja = p.widgets("org.kde.plasma.systemtray");
  if (p.location !== "top" || bandeja.length === 0) return;
  var t = bandeja[0];
  t.currentConfigGroup = ["General"];
  // bateria e Wi-Fi saem da bandeja: ficam no org.redrix.status (pílulas e menus do Mac)
  t.writeConfig("shownItems", []);
  t.writeConfig("hiddenItems", ["org.kde.plasma.battery", "org.kde.plasma.networkmanagement","org.kde.plasma.clipboard", "Cachy-Update", "org.kde.plasma.mediacontroller",
      "org.kde.plasma.bluetooth", "org.kde.plasma.brightness", "org.kde.kdeconnect", "org.kde.plasma.volume",
      "org.kde.plasma.cameraindicator", "org.kde.plasma.devicenotifier", "org.kde.plasma.keyboardlayout",
      "org.kde.plasma.keyboardindicator", "org.kde.plasma.manage-inputmethod", "org.kde.kscreen",
      "org.kde.plasma.weather", "org.kde.plasma.dwellclicker", "org.kde.plasma.notifications"]);
  t.writeConfig("iconSpacing", 2);
  t.reloadConfig();
  // relógio próprio no lugar do relógio digital, na mesma posição
  var ids = p.widgetIds, tipos = {};
  p.widgets().forEach(function (w) { tipos[w.id] = w.type; });
  var velho = p.widgets("org.kde.plasma.digitalclock");
  if (velho.length) {
    var idRel = velho[0].id, pos = ids.indexOf(idRel);
    velho[0].remove();
    var novo = p.addWidget("org.redrix.relogio");
    var ordem = ids.filter(function (i) { return i !== idRel; });
    ordem.splice(pos, 0, novo.id);
    p.currentConfigGroup = ["General"]; p.writeConfig("AppletOrder", ordem.join(";"));
  }
});
// status (Bateria, Wi-Fi, Central) logo depois da bandeja; sai o ícone avulso da Central
panels().forEach(function (p) {
  if (p.location !== "top" || p.widgets("org.kde.plasma.systemtray").length === 0) return;
  if (p.widgets("org.redrix.status").length) return;
  p.widgets("org.kde.plasma.icon").forEach(function (w) {
    w.currentConfigGroup = ["General"];
    if (String(w.readConfig("url", "")).indexOf("central-controle") >= 0) w.remove();
  });
  var ids = p.widgetIds, bandeja = p.widgets("org.kde.plasma.systemtray")[0].id;
  var st = p.addWidget("org.redrix.status");
  var ordem = ids.filter(function (i) { return i !== st.id && p.widgetById(i); });
  // ordem do Mac: … bandeja, Bateria/Wi-Fi/Central, data e hora
  var rel = p.widgets("org.redrix.relogio");
  ordem.splice(rel.length ? ordem.indexOf(rel[0].id) : ordem.indexOf(bandeja) + 1, 0, st.id);
  p.currentConfigGroup = ["General"]; p.writeConfig("AppletOrder", ordem.join(";"));
});
// nome do app em negrito: mostra o ÚLTIMO app ativo (clicar na barra dá foco ao painel; no Mac
// o nome do app continua lá enquanto se usa o menu)
panels().forEach(function (p) {
  p.widgets("com.github.antroids.application-title-bar").forEach(function (w) {
    w.currentConfigGroup = ["Behavior"]; w.writeConfig("widgetActiveTaskSource", 1); w.reloadConfig();
  });
});
// menu do app próprio no lugar do appmenu do KDE (que cortava o último menu no meio, no notch)
panels().forEach(function (p) {
  var velho = p.widgets("org.kde.plasma.appmenu");
  if (!velho.length) return;
  var idV = velho[0].id, ids = p.widgetIds, pos = ids.indexOf(idV);
  velho[0].remove();
  var novo = p.addWidget("org.redrix.menuapp");
  var ordem = ids.filter(function (i) { return i !== idV; });
  ordem.splice(pos, 0, novo.id);
  p.currentConfigGroup = ["General"]; p.writeConfig("AppletOrder", ordem.join(";"));
});
// ordem final, depois de todas as trocas acima: maçã e menu do app à esquerda; bandeja, status e relógio à direita
panels().forEach(function (p) {
  if (p.location !== "top") return;
  var id = function (t) { var w = p.widgets(t)[0]; return w ? w.id : null; };
  var esq = [id("org.redrix.maca"), id("org.redrix.menuapp")].filter(function (i) { return i !== null; });
  var dir = [id("org.kde.plasma.systemtray"), id("org.redrix.status"), id("org.redrix.relogio")].filter(function (i) { return i !== null; });
  var meio = p.widgetIds.filter(function (i) { return esq.indexOf(i) < 0 && dir.indexOf(i) < 0; });
  p.currentConfigGroup = ["General"]; p.writeConfig("AppletOrder", esq.concat(meio, dir).join(";"));
});
print("ok")'
# cápsulas do Panel Colorizer (só na bandeja) nos dois painéis de cima
G=$(python3 "$HERE/capsulas.py")
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript "
var g = $(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$G");
panels().forEach(function (p) {
  if (p.location !== 'top') return;
  p.widgets('luisbocanegra.panel.colorizer').forEach(function (c) {
    c.currentConfigGroup = ['General']; c.writeConfig('globalSettings', g);
    // o serviço DBus opcional do Colorizer deixava um python3 e dois gdbus por barra (~35 MB cada); nada usa
    c.writeConfig('enableDBusService', false); c.reloadConfig();
  });
});
print('ok')"
