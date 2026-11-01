#!/usr/bin/env python3
"""Itens Recentes do menu da maçã: os 10 documentos abertos por último (recently-used.xbel,
o mesmo arquivo que o Dolphin, o Kate e os apps GTK usam). Imprime JSON [{nome, url}]."""
import json
import os
import urllib.parse
import xml.etree.ElementTree as ET

arq = os.path.expanduser("~/.local/share/recently-used.xbel")
itens = []
try:
    for b in ET.parse(arq).getroot().iter("bookmark"):
        url = b.get("href", "")
        if not url.startswith("file://"):
            continue
        caminho = urllib.parse.unquote(url[7:])
        if os.path.isfile(caminho):
            itens.append((b.get("visited") or b.get("modified") or "", os.path.basename(caminho), url))
except (OSError, ET.ParseError):
    pass
vistos, saida = set(), []
for _, nome, url in sorted(itens, reverse=True):
    if url not in vistos:
        vistos.add(url)
        saida.append({"nome": nome, "url": url})
print(json.dumps(saida[:10], ensure_ascii=False))
