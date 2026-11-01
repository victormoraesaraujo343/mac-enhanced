#!/usr/bin/env python3
"""Letras sincronizadas para a ilha (como o NotchLyricsService do Vorssaint): consulta o LRCLIB
(lrclib.net, aberto e gratuito) com artista, título, álbum e duração, e guarda o resultado em
~/.cache/redrix-letras para não buscar de novo. Só roda depois que o Victor permite na ilha.
  letras.py <artista> <titulo> <album> <duracao_s>
  -> {"estado": "ok", "sincronizada": true, "linhas": [{"t": 12.3, "x": "..."}]} | {"estado": "nada"}"""
import hashlib
import json
import os
import re
import sys
import urllib.parse
import urllib.request

artista, titulo, album, duracao = (sys.argv[1:5] + ["", "", "", "0"])[:4]
cache = os.path.expanduser("~/.cache/redrix-letras")
os.makedirs(cache, exist_ok=True)
chave = hashlib.sha1(f"{artista}\n{titulo}\n{album}".lower().encode()).hexdigest()
arq = os.path.join(cache, chave + ".json")
if os.path.exists(arq):
    print(open(arq).read())
    sys.exit()


def pedir(caminho, params):
    url = "https://lrclib.net/api/" + caminho + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": "redrix-ilha/1.0 (github.com/victormoraesaraujo343)"})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            return json.load(r)
    except Exception:
        return None


def limpo(t):   # "Música (Remastered 2011) - Live" -> "Música"
    return re.sub(r"\s*[\(\[].*?[\)\]]|\s+-\s+.*$", "", t).strip()


achado = None
if artista and titulo:
    p = {"artist_name": artista, "track_name": titulo}
    if album:
        p["album_name"] = album
    if float(duracao or 0) > 0:
        p["duration"] = round(float(duracao))
    achado = pedir("get", p)
    if not achado or not (achado.get("syncedLyrics") or achado.get("plainLyrics")):
        busca = pedir("search", {"artist_name": artista, "track_name": limpo(titulo)}) or []
        achado = next((b for b in busca if b.get("syncedLyrics")), busca[0] if busca else None)

saida = {"estado": "nada"}
if achado and achado.get("syncedLyrics"):
    linhas = []
    for l in achado["syncedLyrics"].splitlines():
        m = re.match(r"\[(\d+):(\d+(?:\.\d+)?)\](.*)", l)
        if m:
            linhas.append({"t": int(m.group(1)) * 60 + float(m.group(2)), "x": m.group(3).strip()})
    saida = {"estado": "ok", "sincronizada": True, "linhas": linhas}
elif achado and achado.get("plainLyrics"):
    saida = {"estado": "ok", "sincronizada": False,
             "linhas": [{"t": 0, "x": l.strip()} for l in achado["plainLyrics"].splitlines()]}
texto = json.dumps(saida, ensure_ascii=False)
if artista and titulo and achado is not None:   # falha de rede não vai para o cache
    open(arq, "w").write(texto)
print(texto)
