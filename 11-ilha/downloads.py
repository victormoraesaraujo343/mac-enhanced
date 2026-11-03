#!/usr/bin/env python3
"""Downloads para a ilha (como o Vorssaint): o que está baixando (arquivos temporários dos
navegadores: .part do Firefox, .crdownload do Chrome/Chromium, .download, .partial) e os prontos
nas últimas 24 h. JSON: {"andamento": [{nome, bytes}], "recentes": [{nome, url, bytes, quando}]}"""
import json
import os
import re
import time
import urllib.parse


def pasta_downloads():
    try:
        for l in open(os.path.expanduser("~/.config/user-dirs.dirs")):
            m = re.match(r'XDG_DOWNLOAD_DIR="(.*)"', l.strip())
            if m:
                return m.group(1).replace("$HOME", os.path.expanduser("~"))
    except OSError:
        pass
    return os.path.expanduser("~/Downloads")


TEMP = (".part", ".crdownload", ".download", ".partial")
PARADO = 120   # temporário sem receber dados há 2 min: abandonado, não é "baixando"


def estado():
    d = pasta_downloads()
    andamento, recentes = [], []
    agora = time.time()
    try:
        nomes = os.listdir(d)
    except OSError:
        nomes = []
    emAndamento = {n.rsplit(".", 1)[0] for n in nomes if n.endswith(TEMP)}
    for n in nomes:
        if n.startswith("."):
            continue
        c = os.path.join(d, n)
        try:
            st = os.stat(c)
        except OSError:
            continue
        if n.endswith(TEMP):
            if agora - st.st_mtime > PARADO:
                continue
            andamento.append({"nome": n.rsplit(".", 1)[0], "bytes": st.st_size})
        elif os.path.isfile(c) and n not in emAndamento and agora - st.st_mtime < 86400 and st.st_size > 0:
            recentes.append({"nome": n, "url": "file://" + urllib.parse.quote(c), "bytes": st.st_size, "quando": st.st_mtime})
    recentes.sort(key=lambda r: -r["quando"])
    return {"andamento": andamento, "recentes": recentes[:6]}


if __name__ == "__main__":
    print(json.dumps(estado(), ensure_ascii=False))
