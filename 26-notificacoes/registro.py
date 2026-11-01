#!/usr/bin/env python3
"""Histórico de notificações para a Central de Notificações (notificacoes.qml). O servidor de
notificações do Plasma não expõe o histórico; aqui cada Notify do barramento é observado com
dbus-monitor (só leitura) e guardado em ~/.local/share/redrix-notificacoes.json (as 60 últimas).
  registro.py            -> serviço (escuta e grava)
  registro.py limpar [app] -> apaga tudo, ou só as de um app"""
import json
import os
import re
import subprocess
import sys
import time

ARQ = os.path.expanduser("~/.local/share/redrix-notificacoes.json")
IGNORAR = {"Teste-redrix-silencioso"}


def ler():
    try:
        return json.load(open(ARQ))
    except (OSError, ValueError):
        return []


def gravar(lista):
    tmp = ARQ + ".tmp"
    json.dump(lista[-60:], open(tmp, "w"), ensure_ascii=False)
    os.replace(tmp, ARQ)


if sys.argv[1:2] == ["limpar"]:
    app = sys.argv[2] if len(sys.argv) > 2 else None
    gravar([n for n in ler() if app and n["app"] != app])
    sys.exit()

mon = subprocess.Popen(["dbus-monitor", "--session", "interface='org.freedesktop.Notifications',member='Notify'"],
                       stdout=subprocess.PIPE, text=True)
atual = None          # {"args": [...strings de primeiro nível...], "hints": {...}}
pendente = None       # string que continua na linha seguinte (corpo com várias linhas)
chave = None


def concluir():
    global atual
    if atual and len(atual["args"]) >= 4:
        app, icone, titulo, corpo = atual["args"][:4]
        if app not in IGNORAR:
            lista = ler()
            lista.append({"app": app or "Sistema", "icone": icone or atual["hints"].get("image-path", ""),
                          "titulo": titulo, "corpo": corpo, "desktop": atual["hints"].get("desktop-entry", ""),
                          "hora": time.time()})
            gravar(lista)
    atual = None


for linha in mon.stdout:
    linha = linha.rstrip("\n")
    if pendente is not None:
        pendente["texto"] += "\n" + linha
        if linha.endswith('"'):
            pendente["fim"](pendente["texto"][:-1]); pendente = None
        continue
    if linha.startswith("method call") and "member=Notify" in linha:
        concluir(); atual = {"args": [], "hints": {}}; chave = None
        continue
    if linha.startswith(("method call", "signal", "method return", "error")):
        concluir(); continue
    if atual is None:
        continue
    if linha.startswith("   int32 "):    # o último argumento (tempo de exibição): a notificação acabou
        concluir(); continue
    m = re.match(r'^(\s*)(?:variant\s+)?string "(.*)$', linha)
    if not m:
        continue
    nivel, resto = len(m.group(1)), m.group(2)
    if nivel == 3:          # argumento de primeiro nível (app, ícone, título, corpo)
        guardar = atual["args"].append
    elif "variant" in linha and chave:
        guardar = (lambda k: lambda v: atual["hints"].__setitem__(k, v))(chave)
    else:                   # chave do dicionário de hints
        guardar = (lambda v: globals().__setitem__("chave", v))
    if resto.endswith('"') and len(resto) >= 1:
        guardar(resto[:-1])
    else:
        pendente = {"texto": resto, "fim": guardar}
