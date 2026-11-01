#!/usr/bin/env python3
"""Informações de um arquivo para a Visualização Rápida (olhar.qml), em JSON numa linha:
tipo (imagem, video, audio, pdf, texto, pasta, outro), mime, tamanho legível, data, ícone,
app padrão (nome) e, para PDF, o caminho de uma prévia PNG da 1ª página (pdftoppm, em cache)."""
import hashlib
import json
import mimetypes
import os
import subprocess
import sys
import time

caminho = sys.argv[1]
st = os.stat(caminho)
mime = subprocess.run(["xdg-mime", "query", "filetype", caminho], capture_output=True, text=True).stdout.strip() \
    or (mimetypes.guess_type(caminho)[0] or "application/octet-stream")
if os.path.isdir(caminho):
    tipo, mime = "pasta", "inode/directory"
elif mime.startswith("image/"):
    tipo = "imagem"
elif mime.startswith("video/"):
    tipo = "video"
elif mime.startswith("audio/"):
    tipo = "audio"
elif mime == "application/pdf":
    tipo = "pdf"
elif mime.startswith("text/") or mime in ("application/json", "application/x-shellscript", "application/xml", "application/javascript", "application/x-yaml"):
    tipo = "texto"
else:
    tipo = "outro"


def legivel(n):
    for u in ("bytes", "KB", "MB", "GB", "TB"):
        if n < 1000 or u == "TB":
            return f"{n:.0f} {u}" if u == "bytes" else f"{n:.1f} {u}".replace(".", ",")
        n /= 1000


saida = {"tipo": tipo, "mime": mime, "nome": os.path.basename(caminho.rstrip("/")) or caminho,
         "tamanho": "" if tipo == "pasta" else legivel(st.st_size),
         "data": time.strftime("%d/%m/%Y %H:%M", time.localtime(st.st_mtime)),
         "icone": mime.replace("/", "-"), "app": "", "previa": "", "texto": ""}
if tipo == "pasta":
    try:
        saida["tamanho"] = f"{len(os.listdir(caminho))} itens"
    except OSError:
        pass
app = subprocess.run(["xdg-mime", "query", "default", mime], capture_output=True, text=True).stdout.strip()
if app:
    for d in (os.path.expanduser("~/.local/share/applications"), "/usr/share/applications", "/var/lib/flatpak/exports/share/applications"):
        f = os.path.join(d, app)
        if os.path.exists(f):
            for l in open(f, encoding="utf-8", errors="ignore"):
                if l.startswith("Name[pt_BR]=") or (l.startswith("Name=") and not saida["app"]):
                    saida["app"] = l.split("=", 1)[1].strip()
            break
if tipo == "pdf":
    cache = os.path.expanduser("~/.cache/redrix-olhar")
    os.makedirs(cache, exist_ok=True)
    base = os.path.join(cache, hashlib.sha1(f"{caminho}{st.st_mtime}".encode()).hexdigest())
    if not os.path.exists(base + ".png"):
        subprocess.run(["pdftoppm", "-png", "-r", "110", "-f", "1", "-l", "1", "-singlefile", caminho, base],
                       capture_output=True, timeout=20)
    if os.path.exists(base + ".png"):
        saida["previa"] = base + ".png"
if tipo == "texto":
    try:
        with open(caminho, encoding="utf-8", errors="replace") as f:
            saida["texto"] = f.read(20000)
    except OSError:
        pass
print(json.dumps(saida, ensure_ascii=False))
