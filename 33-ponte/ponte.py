#!/usr/bin/env python3
"""Relé da Ponte: lê os eventos do Lan Mouse (socket local, JSON por linha) e repassa o empurrão
na borda para a membrana (ponte.qml, org.redrix.Ponte) pelo DBus:
  mostrar("empurrao", progresso 0..1000, "borda|x|y|nome do outro aparelho")
Quando a captura ou o controle de mouse/teclado do sistema caem (a sessão do portal fecha), pede
de novo, esperando cada vez mais (3 s até 2 min) para não insistir se a permissão foi negada.
Reconecta sozinho quando o Lan Mouse reinicia."""
import json
import os
import socket
import time
import threading
import tomllib

import dbus

SOCK = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "lan-mouse-socket.sock")
CONF = os.path.expanduser("~/.config/lan-mouse/config.toml")


def nome_do_outro():
    try:
        with open(CONF, "rb") as f:
            nomes = list(tomllib.load(f).get("authorized_fingerprints", {}).values())
        return nomes[0] if nomes else ""
    except (OSError, tomllib.TOMLDecodeError):
        return ""


def membrana():
    try:
        return dbus.SessionBus().get_object("org.redrix.Ponte", "/Hud")
    except dbus.DBusException:
        return None


def rodar():
    s = socket.socket(socket.AF_UNIX)
    s.connect(SOCK)
    s.sendall(b'{"Enumerate":[]}\n')
    bordas, nome, alvo = {}, nome_do_outro(), membrana()
    espera = {"Capture": 3, "Emulation": 3}
    def reativar(qual):   # depois da espera, pede de novo (Enable{Capture,Emulation})
        try:
            s.sendall(json.dumps(f"Enable{qual}").encode() + b"\n")
        except OSError:
            pass
    with s.makefile("r") as linhas:
        for linha in linhas:
            try:
                ev = json.loads(linha)
            except ValueError:
                continue
            if not isinstance(ev, dict):
                continue
            if "Enumerate" in ev:
                bordas = {h: cfg["pos"] for h, cfg, _ in ev["Enumerate"]}
            elif "Created" in ev or "State" in ev:
                h, cfg, _ = ev.get("Created") or ev.get("State")
                bordas[h] = cfg["pos"]
            elif "CaptureStatus" in ev or "EmulationStatus" in ev:
                qual = "Capture" if "CaptureStatus" in ev else "Emulation"
                if ev[qual + "Status"] == "Disabled":
                    threading.Timer(espera[qual], reativar, (qual,)).start()
                    espera[qual] = min(120, espera[qual] * 2)
                else:
                    espera[qual] = 3
            elif "PushProgress" in ev:
                h, p, (x, y) = ev["PushProgress"]
                if alvo is None:
                    alvo = membrana()
                if alvo is None:
                    continue
                try:
                    alvo.mostrar("empurrao", int(round(p * 1000)), f"{bordas.get(h, '')}|{x:.0f}|{y:.0f}|{nome}",
                                 dbus_interface="org.redrix.Hud")
                except dbus.DBusException:
                    alvo = None   # a membrana reiniciou: acha de novo no próximo evento


while True:
    try:
        rodar()
    except OSError:
        pass
    time.sleep(1)
