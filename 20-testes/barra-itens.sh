#!/usr/bin/env bash
# Confere, só lendo o Plasma (sem mouse), se cada tela tem uma maçã e no máximo um menu do app, e no
# painel certo: com a barra em duas metades (notch), é o que não tem a bandeja. Saída 1 = falhou.
qdbus6 org.kde.plasmashell /PlasmaShell evaluateScript '
var telas = {};
panels().forEach(function (p) {
  if (p.location !== "top") return;
  var t = telas[p.screen] = telas[p.screen] || { paineis: 0, maca: 0, menu: 0, comBandeja: 0, errado: 0 };
  var bandeja = p.widgets("org.kde.plasma.systemtray").length > 0;
  var m = p.widgets("org.redrix.maca").length, a = p.widgets("org.redrix.menuapp").length;
  t.paineis++; t.maca += m; t.menu += a; if (bandeja) { t.comBandeja++; t.errado += m + a; }
});
Object.keys(telas).forEach(function (s) {
  var t = telas[s];
  var ok = t.maca === 1 && t.menu <= 1 && (t.paineis === t.comBandeja || t.errado === 0);
  print((ok ? "PASSOU" : "FALHOU") + "  tela " + s + ": " + t.paineis + " painel(is), " + t.maca + " maçã(s), " + t.menu + " menu(s) do app, " + t.errado + " no painel da bandeja\n");
});' | tee /dev/stderr | grep -q FALHOU && exit 1
exit 0
