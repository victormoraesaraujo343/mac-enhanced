#!/usr/bin/env python3
"""Histórico da área de transferência (Klipper) para o app da ilha, em JSON.
Itens com cara de senha/chave saem marcados como "segredo" (a ilha os mostra mascarados).
Uso: area.py          -> lista
     area.py copiar N -> põe o item N de volta na área de transferência"""
import json
import re
import sys

import dbus

k = dbus.Interface(dbus.SessionBus().get_object("org.kde.klipper", "/klipper"), "org.kde.klipper.klipper")


def segredo(t):
    t = t.strip()
    if " " in t or "\n" in t or not 8 <= len(t) <= 128:
        return False
    if re.match(r"^(https?://|/|~/)", t) or re.match(r"^[\w.+-]+@[\w-]+\.[\w.]+$", t):
        return False
    classes = sum(bool(re.search(x, t)) for x in (r"[a-z]", r"[A-Z]", r"\d", r"[^\w]"))
    return classes >= 3


if len(sys.argv) > 2 and sys.argv[1] == "copiar":
    k.setClipboardContents(k.getClipboardHistoryItem(int(sys.argv[2])))
else:
    itens = [str(x) for x in k.getClipboardHistoryMenu()][:15]
    print(json.dumps([{"i": i, "texto": t[:300], "segredo": segredo(t)} for i, t in enumerate(itens)], ensure_ascii=False))
