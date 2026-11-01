#!/usr/bin/env python3
"""Barra lateral do Dolphin como os Favoritos do Finder (macOS 27).
- Corrige os atalhos de sistema que apontavam para pastas em português (Documentos, Área de
  trabalho…) depois que as pastas da casa viraram Desktop/Documents/… (user-dirs.dirs).
- Ordem do Finder: Mesa, Documentos, Downloads, Projetos, Imagens, Casa; Música e Vídeos ficam
  ocultos (o Finder não os mostra por padrão; reaparecem com clique direito › Mostrar Tudo).
- "Locais Recentes" fica oculto (o Finder só tem Recentes).
Rodar com o Dolphin fechado (ele regrava o arquivo ao sair)."""
import os
import re
import xml.etree.ElementTree as ET
from urllib.parse import quote

CASA = os.path.expanduser("~")
ARQ = os.path.join(CASA, ".local/share/user-places.xbel")
NS = {"bookmark": "http://www.freedesktop.org/standards/desktop-bookmarks",
      "kdepriv": "http://www.kde.org/kdepriv", "mime": "http://www.freedesktop.org/standards/shared-mime-info"}
for p, u in NS.items():
    ET.register_namespace(p, u)


def xdg(chave, padrao):
    try:
        for l in open(os.path.join(CASA, ".config/user-dirs.dirs")):
            m = re.match(rf'XDG_{chave}_DIR="(.*)"', l.strip())
            if m:
                return m.group(1).replace("$HOME", CASA)
    except OSError:
        pass
    return os.path.join(CASA, padrao)


def url(caminho):
    return "file://" + quote(caminho)


PASTA_DO_ICONE = {"user-desktop": xdg("DESKTOP", "Desktop"), "folder-documents": xdg("DOCUMENTS", "Documents"),
                  "folder-music": xdg("MUSIC", "Music"), "folder-pictures": xdg("PICTURES", "Pictures"),
                  "folder-videos": xdg("VIDEOS", "Videos")}
OCULTOS = {"folder-music", "folder-videos"}
ORDEM = ["user-desktop", "folder-documents", "folder-downloads", "projetos", "folder-pictures", "user-home"]
PROJETOS = os.path.join(xdg("DOCUMENTS", "Documents"), "Projetos")

arv = ET.parse(ARQ)
raiz = arv.getroot()
marcas = raiz.findall("bookmark")


def icone(b):
    i = b.find(".//{%s}icon" % NS["bookmark"])
    return i.get("name") if i is not None else ""


def kde(b):
    for m in b.findall("./info/metadata"):
        if m.get("owner") == "http://www.kde.org":
            return m
    return None


def ocultar(b, sim):
    m = kde(b)
    for velho in m.findall("isHidden"):   # grafia errada de uma versão anterior deste script
        m.remove(velho)
    h = m.find("IsHidden")
    if h is None:
        h = ET.SubElement(m, "IsHidden")
    h.text = "true" if sim else "false"


for b in marcas:
    ic = icone(b)
    if ic in PASTA_DO_ICONE and kde(b) is not None and kde(b).findtext("isSystemItem") == "true":
        b.set("href", url(PASTA_DO_ICONE[ic]))
    if ic in OCULTOS:
        ocultar(b, True)
    if b.get("href") == "recentlyused:/locations":
        ocultar(b, True)

# Projetos (atalho do usuário, como um favorito arrastado para a barra do Finder)
if os.path.isdir(PROJETOS) and not any(b.get("href") == url(PROJETOS) for b in marcas):
    nova = ET.SubElement(raiz, "bookmark", href=url(PROJETOS))
    ET.SubElement(nova, "title").text = "Projetos"
    info = ET.SubElement(nova, "info")
    md = ET.SubElement(info, "metadata", owner="http://freedesktop.org")
    ET.SubElement(md, "{%s}icon" % NS["bookmark"], name="folder-development")
    mk = ET.SubElement(info, "metadata", owner="http://www.kde.org")
    ET.SubElement(mk, "ID").text = "redrix/projetos"

# reordena: os favoritos na ordem do Finder, o resto (Rede, Lixeira, Recentes…) depois, como estava
marcas = raiz.findall("bookmark")
chave = lambda b: "projetos" if b.get("href") == url(PROJETOS) else icone(b)
primeiro = sorted([b for b in marcas if chave(b) in ORDEM], key=lambda b: ORDEM.index(chave(b)))
resto = [b for b in marcas if chave(b) not in ORDEM]
for b in marcas:
    raiz.remove(b)
for b in primeiro + resto:
    raiz.append(b)

ET.indent(arv, " ")
texto = ET.tostring(raiz, encoding="unicode")
open(ARQ, "w").write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE xbel>\n' + texto + "\n")
print("lugares ajustados:", ", ".join(chave(b) or b.get("href") for b in primeiro + resto))
