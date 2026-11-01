#!/usr/bin/env python3
"""Dados e ações dos submenus da Central de Controle (JSON numa linha).
  cc.py redes                -> Wi-Fi: [{ssid, sinal, segura, conhecida, ativa}]
  cc.py conectar <ssid>      -> conecta (redes conhecidas ou abertas; as outras abrem os Ajustes)
  cc.py bt                   -> Bluetooth: [{mac, nome, conectado}]
  cc.py btalternar <mac>     -> conecta/desconecta
  cc.py saidas               -> Som: [{id, nome, ativa}]
  cc.py saida <id>           -> troca a saída padrão
  cc.py luz                  -> {"luz": true|false}  (Luz Noturna)
  cc.py teclado [N]          -> {"teclado": 0..100} / define o brilho do teclado
  cc.py telas                -> [{nome, ligada, interna}]
  cc.py bateria              -> {pct, estado, tempo, tomada, pouca}  (menu da bateria na barra)
  cc.py apps                 -> mixer por app: [{id, nome, icone, volume, mudo}]
  cc.py appvol <id> <0..150> -> volume do app (acima de 100 = reforço, como no Vorssaint)
  cc.py appmudo <id>         -> silencia/volta o app
  cc.py appsaida <id> <saida> -> manda o som do app para outra saída (música no alto-falante, chamada no fone)
"""
import json
import re
import subprocess
import sys


def sh(*args, entrada=None):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=8, input=entrada).stdout
    except Exception:
        return ""


def redes(rescan="auto"):
    conhecidas = {l.split(":")[0] for l in sh("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines()
                  if l.endswith(":802-11-wireless")}
    vistas = {}
    for l in sh("nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", rescan).splitlines():
        partes = re.split(r"(?<!\\):", l)
        if len(partes) < 4 or not partes[1]:
            continue
        ssid = partes[1].replace("\\:", ":")
        r = {"ssid": ssid, "sinal": int(partes[2] or 0), "segura": partes[3] not in ("", "--"),
             "conhecida": ssid in conhecidas, "ativa": partes[0] == "*"}
        if ssid not in vistas or r["ativa"] or r["sinal"] > vistas[ssid]["sinal"]:
            vistas[ssid] = r
    return sorted(vistas.values(), key=lambda r: (not r["ativa"], not r["conhecida"], -r["sinal"]))


def conectar(ssid):
    conhecidas = {l.split(":")[0] for l in sh("nmcli", "-t", "-f", "NAME,TYPE", "connection", "show").splitlines()}
    if ssid in conhecidas:
        sh("nmcli", "connection", "up", "id", ssid)
    else:
        r = next((x for x in redes() if x["ssid"] == ssid), None)
        if r and not r["segura"]:
            sh("nmcli", "dev", "wifi", "connect", ssid)
        else:  # pede a senha nos Ajustes de rede
            subprocess.Popen(["systemsettings", "kcm_networkmanagement"], start_new_session=True)


def bt():
    saida = []
    for l in sh("bluetoothctl", "devices", "Paired").splitlines():
        m = re.match(r"Device (\S+) (.*)", l)
        if m:
            info = sh("bluetoothctl", "info", m.group(1))
            saida.append({"mac": m.group(1), "nome": m.group(2), "conectado": "Connected: yes" in info})
    return saida


def btalternar(mac):
    info = sh("bluetoothctl", "info", mac)
    sh("bluetoothctl", "disconnect" if "Connected: yes" in info else "connect", mac)


def nome_saida(s):
    porta = next((p for p in s.get("ports", []) if p.get("name") == s.get("active_port")), {})
    n = porta.get("name", "")
    if "Speaker" in n:
        return "Alto-falantes"
    if "Headphones" in n:
        return "Fones de Ouvido"
    if "HDMI" in n:
        return "HDMI / DisplayPort"
    return s.get("description", s["name"])


def saidas():
    try:
        lista = json.loads(sh("pactl", "-f", "json", "list", "sinks") or "[]")
    except ValueError:
        lista = []
    padrao = sh("pactl", "get-default-sink").strip()
    saida = []
    for s in lista:
        if s["name"].startswith("effect_"):
            continue  # filtros (EQ) não são saídas
        porta = next((p for p in s.get("ports", []) if p.get("name") == s.get("active_port")), {})
        if porta.get("availability") == "not available":
            continue  # fone/HDMI desconectado
        saida.append({"id": s["name"], "nome": nome_saida(s), "ativa": s["name"] == padrao})
    return saida


def luz_alternar():
    """Liga/desliga a Luz Noturna em modo constante (como o Night Shift ligado na Central do Mac).
    O KWin só relê com --notify, e o modo tem que ser gravado antes do Active."""
    k = ["kwriteconfig6", "--notify", "--file", "kwinrc", "--group", "NightColor", "--key"]
    if luz()["luz"]:
        sh(*k, "Active", "--delete")
        sh(*k, "Mode", "--delete")
    else:
        sh(*k, "Mode", "Constant")
        sh(*k, "Active", "true")


def luz():
    r = sh("qdbus6", "org.kde.KWin", "/org/kde/KWin/NightLight", "org.freedesktop.DBus.Properties.Get",
           "org.kde.KWin.NightLight", "running").strip()
    return {"luz": r == "true"}


def teclado(valor=None):
    base = ["qdbus6", "org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl",
            "org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl."]
    maximo = int(sh(*base[:3], base[3] + "keyboardBrightnessMax").strip() or 0)
    if valor is not None and maximo:
        sh(*base[:3], base[3] + "setKeyboardBrightnessSilent", str(round(int(valor) * maximo / 100)))
    atual = int(sh(*base[:3], base[3] + "keyboardBrightness").strip() or 0)
    return {"teclado": round(atual * 100 / maximo) if maximo else -1}


def telas():
    """kscreen-doctor -o: uma linha "Output: N nome uuid" seguida de linhas com enabled/connected."""
    texto = re.sub(r"\x1b\[[0-9;]*m", "", sh("kscreen-doctor", "-o"))
    saida = []
    for bloco in re.split(r"(?m)^Output: ", texto)[1:]:
        linhas = [l.strip() for l in bloco.splitlines()]
        nome = linhas[0].split()[1] if len(linhas[0].split()) > 1 else linhas[0]
        if "connected" in linhas:
            saida.append({"nome": nome, "ligada": "enabled" in linhas, "interna": nome.startswith("eDP")})
    return saida


def apps():
    """Fluxos de áudio tocando agora (sink-inputs), um por app."""
    try:
        lista = json.loads(sh("pactl", "-f", "json", "list", "sink-inputs") or "[]")
    except ValueError:
        lista = []
    try:
        sinks = json.loads(sh("pactl", "-f", "json", "list", "sinks") or "[]")
    except ValueError:
        sinks = []
    nomes_saida = {k["index"]: k["name"] for k in sinks}
    # o EQ dos alto-falantes (effect_input.…) aparece como a saída dos alto-falantes
    falante = next((k["name"] for k in sinks if "Speaker" in (k.get("active_port") or "") or "Speaker" in k["name"]), "")
    for k in sinks:
        if k["name"].startswith("effect_input"):
            nomes_saida[k["index"]] = falante
    saida = []
    for f in lista:
        pr = f.get("properties", {})
        if pr.get("media.role") == "event" or pr.get("node.virtual") == "true":
            continue   # sons do sistema e filtros (o EQ B&O é um fluxo virtual) não entram
        canais = f.get("volume", {}).values()
        vols = [int(str(c.get("value_percent", "0")).rstrip("%")) for c in canais] or [0]
        nome = pr.get("application.name") or pr.get("application.process.binary") or "App"
        icone = pr.get("application.icon_name") or (pr.get("application.process.binary") or "").lower() or "audio-x-generic"
        saida.append({"id": f["index"], "nome": nome, "icone": icone, "volume": max(vols), "mudo": f.get("mute", False),
                      "saida": nomes_saida.get(f.get("sink"), "")})
    return saida


def bateria():
    info = sh("upower", "-i", "/org/freedesktop/UPower/devices/battery_BAT0")
    campo = lambda k: (re.search(r"^\s*" + k + r":\s*(.+)$", info, re.M) or [None, ""])[1].strip()
    estado = campo("state")                     # charging | discharging | fully-charged | pending-charge
    tempo = campo("time to empty") or campo("time to full")
    m = re.match(r"([\d,.]+) (\w+)", tempo)
    if m:   # "19,5 minutes" -> "20 min", "2,3 hours" -> "2 h 18 min"
        v = float(m.group(1).replace(",", "."))
        minutos = round(v * 60) if m.group(2).startswith("hour") else round(v)
        tempo = f"{minutos // 60} h {minutos % 60:02d} min" if minutos >= 60 else f"{minutos} min"
    tomada = estado != "discharging"
    return {"pct": int(campo("percentage").rstrip("%") or 0), "estado": estado, "tempo": tempo,
            "tomada": tomada, "pouca": sh("powerprofilesctl", "get").strip() == "power-saver"}


if __name__ == "__main__":
    c = sys.argv[1] if len(sys.argv) > 1 else ""
    a = sys.argv[2:]
    if c == "redes":   # "redes rapido" usa o que o NetworkManager já sabe (abre o menu na hora)
        print(json.dumps(redes("no" if a[:1] == ["rapido"] else "auto"), ensure_ascii=False))
    elif c == "conectar":
        conectar(a[0])
    elif c == "bt":
        print(json.dumps(bt(), ensure_ascii=False))
    elif c == "btalternar":
        btalternar(a[0])
    elif c == "saidas":
        print(json.dumps(saidas(), ensure_ascii=False))
    elif c == "saida":
        sh("pactl", "set-default-sink", a[0])
    elif c == "luzalternar":
        luz_alternar()
    elif c == "luz":
        print(json.dumps(luz()))
    elif c == "teclado":
        print(json.dumps(teclado(a[0] if a else None)))
    elif c == "apps":
        print(json.dumps(apps(), ensure_ascii=False))
    elif c == "appvol":
        sh("pactl", "set-sink-input-volume", a[0], f"{max(0, min(150, int(a[1])))}%")
    elif c == "appsaida":
        destino = a[1]
        if "Speaker" in destino:   # alto-falantes: passa pelo EQ, como o resto do sistema
            eq = next((l.split()[1] for l in sh("pactl", "list", "short", "sinks").splitlines() if "effect_input" in l), "")
            destino = eq or destino
        sh("pactl", "move-sink-input", a[0], destino)
    elif c == "appmudo":
        sh("pactl", "set-sink-input-mute", a[0], "toggle")
    elif c == "bateria":
        print(json.dumps(bateria(), ensure_ascii=False))
    elif c == "telas":
        print(json.dumps(telas(), ensure_ascii=False))
