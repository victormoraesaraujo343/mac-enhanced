#!/usr/bin/env python3
"""Repassa ao indicador (hud.qml) o que o Plasma manda para o OSD dele (org.kde.osdService):
volume, brilho da tela, luz do teclado, microfone e avisos de texto. Escuta com dbus-monitor
(só observa; o Plasma continua recebendo, mas o popup dele fica desligado no plasmarc)."""
import re
import subprocess

MAPA = {"volumeChanged": "volume", "brightnessChanged": "brilho", "screenBrightnessChanged": "brilho",
        "keyboardBrightnessChanged": "teclado", "microphoneVolumeChanged": "microfone",
        "mediaPlayerVolumeChanged": "volume", "showText": "texto"}


def enviar(tipo, valor, texto=""):
    subprocess.run(["qdbus6", "org.redrix.Hud", "/Hud", "org.redrix.Hud.mostrar", tipo, str(int(valor)), texto],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


mon = subprocess.Popen(["dbus-monitor", "--session", "interface='org.kde.osdService'"], stdout=subprocess.PIPE, text=True)
membro, args = None, []


def fechar():
    global membro, args
    if membro in MAPA and args:
        tipo = MAPA[membro]
        if tipo == "texto":
            textos = [a for a in args if isinstance(a, str)]
            if len(textos) >= 2:
                enviar("texto", 0, textos[0] + "|" + textos[1])
        else:
            nums = [a for a in args if isinstance(a, int)]
            if nums:
                enviar(tipo, nums[0])   # percentual (acima de 100 = volume com reforço)
    membro, args = None, []


for linha in mon.stdout:
    m = re.search(r"member=(\w+)", linha)
    if linha.startswith(("method call", "signal")):
        fechar()
        membro = m.group(1) if m else None
        continue
    s = linha.strip()
    if s.startswith("int32 "):
        args.append(int(s.split()[1]))
    elif s.startswith("string "):
        args.append(s[len("string "):].strip('"'))
