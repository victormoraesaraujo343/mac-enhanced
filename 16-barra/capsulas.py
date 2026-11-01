#!/usr/bin/env python3
"""Gera a configuração do Panel Colorizer para a barra de cima no estilo do macOS 27:
barra sem fundo (preset Transparent) + cápsula SÓ nos ícones da bandeja (apps de terceiros):
hover branco 8% e menu aberto 18%, iguais aos do relógio e do org.redrix.status.
Os widgets em si (relógio, status, menu do app) desenham a própria pílula; se o Colorizer
também desenhasse, a bandeja inteira acendia junto com o item (duas formas sobrepostas).
Imprime o JSON de globalSettings."""
import copy, json
BASE = "/usr/share/plasma/plasmoids/luisbocanegra.panel.colorizer/contents/ui/presets/Transparent/settings.json"
g = json.load(open(BASE))["globalSettings"]

def capsula(alpha):
    return {
        "enabled": True, "blurBehind": False, "backgroundClipping": False,
        "backgroundColor": {"enabled": True, "sourceType": 0, "custom": "#ffffff", "alpha": alpha,
                            "lightnessValue": 0.5, "saturationValue": 0.5, "systemColor": "backgroundColor",
                            "systemColorSet": "View", "list": ["#ffffff"], "followColor": 0,
                            "saturationEnabled": False, "lightnessEnabled": False,
                            "animation": {"enabled": False, "interval": 3000, "smoothing": 800}},
        "foregroundColor": {"enabled": False},
        # cápsula: raio grande (metade da altura útil) e 3 px de folga em cima e embaixo
        "radius": {"enabled": True, "corner": {"topLeft": 11, "topRight": 11, "bottomRight": 11, "bottomLeft": 11}},
        "margin": {"enabled": True, "side": {"right": 0, "left": 0, "top": 3, "bottom": 3}},
        "spacing": 4,
        "border": {"enabled": False}, "borderSecondary": {"enabled": False},
        "shadow": {"background": {"enabled": False}, "foreground": {"enabled": False}},
        "opacity": 1.0,
    }

g.setdefault("widgets", {})
for estado in ("hovered", "expanded"):
    c = capsula(0); c["enabled"] = False
    g["widgets"][estado] = c
g.setdefault("trayWidgets", {})
g["trayWidgets"]["hovered"] = capsula(0.08)
g["trayWidgets"]["expanded"] = capsula(0.18)
print(json.dumps(g))
