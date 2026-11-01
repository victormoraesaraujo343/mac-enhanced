#!/usr/bin/env python3
"""Rascunho da ilha (Scratchpad do Vorssaint): notas em abas, salvas sozinhas em
~/.local/share/redrix-notas/<n>.md.
  notas.py ler            -> JSON [{"n": 1, "texto": "..."}]   (pelo menos uma aba)
  notas.py salvar <n> <texto-codificado-em-URI>
  notas.py apagar <n>"""
import json
import os
import sys
import urllib.parse

D = os.path.expanduser("~/.local/share/redrix-notas")
os.makedirs(D, exist_ok=True)
c = sys.argv[1] if len(sys.argv) > 1 else "ler"
if c == "ler":
    abas = sorted(int(f[:-3]) for f in os.listdir(D) if f.endswith(".md") and f[:-3].isdigit())
    print(json.dumps([{"n": n, "texto": open(os.path.join(D, f"{n}.md"), encoding="utf-8").read()} for n in abas] or [{"n": 1, "texto": ""}],
                     ensure_ascii=False))
elif c == "salvar":
    open(os.path.join(D, f"{int(sys.argv[2])}.md"), "w", encoding="utf-8").write(urllib.parse.unquote(sys.argv[3]))
elif c == "apagar":
    try:
        os.remove(os.path.join(D, f"{int(sys.argv[2])}.md"))
    except OSError:
        pass
