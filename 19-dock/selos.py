#!/usr/bin/env python3
"""Selos do Dock (número vermelho e barra de progresso), como os do Mac. Os apps anunciam pelo
protocolo LauncherEntry (com.canonical.Unity.LauncherEntry.Update — Thunderbird, Telegram,
Discord, navegadores com downloads…). Aqui só se observa o barramento (dbus-monitor) e se repassa
ao Dock: qdbus6 org.redrix.Dock /Hud org.redrix.Hud.mostrar selo <n> "<app>.desktop|<progresso>"."""
import re
import subprocess

mon = subprocess.Popen(["dbus-monitor", "--session", "type='signal',interface='com.canonical.Unity.LauncherEntry',member='Update'"],
                       stdout=subprocess.PIPE, text=True)
estado = {}            # app -> {count, count-visible, progress, progress-visible}
atual, chave = None, None


def enviar(app):
    e = estado.get(app, {})
    n = int(e.get("count", 0)) if e.get("count-visible") else 0
    p = float(e.get("progress", 0)) if e.get("progress-visible") else -1
    subprocess.run(["qdbus6", "org.redrix.Dock", "/Hud", "org.redrix.Hud.mostrar", "selo", str(n), f"{app}|{p:.3f}"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


for linha in mon.stdout:
    s = linha.strip()
    if linha.startswith("signal") and "member=Update" in linha:
        if atual:
            enviar(atual)
        atual, chave = None, None
        continue
    if atual is None:
        m = re.match(r'string "application://(.+?)"', s)
        if m:
            atual = m.group(1)
            estado.setdefault(atual, {})
        continue
    m = re.match(r'string "([a-z-]+)"', s)
    if m:
        chave = m.group(1)
        continue
    m = re.match(r'variant\s+(int64|int32|uint32|double|boolean)\s+(\S+)', s)
    if m and chave:
        tipo, v = m.groups()
        estado[atual][chave] = (v == "true") if tipo == "boolean" else float(v)
        chave = None
        enviar(atual)
