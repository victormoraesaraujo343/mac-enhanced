#!/usr/bin/env python3
"""Lista os apps instalados para a janela Apps (JSON numa linha).

  apps:     [{id, nome, icone, categoria, arquivo, acoes}], em ordem alfabética
  recentes: ids dos mais usados (do histórico do KDE), até 7

As categorias seguem as do Apps do macOS 27, agrupando as categorias freedesktop.
"""
import configparser
import glob
import json
import locale
import os
import sqlite3

CASA = os.path.expanduser("~")
PASTAS = [
    os.path.join(CASA, ".local/share/applications"),
    os.path.join(CASA, ".local/share/flatpak/exports/share/applications"),
    "/var/lib/flatpak/exports/share/applications",
    "/usr/local/share/applications",
    "/usr/share/applications",
]

# categoria do Mac -> categorias freedesktop (a primeira que bater vence)
CATEGORIAS = [
    ("Produtividade e Finanças", {"Office", "Finance", "WordProcessor", "Spreadsheet", "Presentation", "ProjectManagement", "Calendar", "ContactManagement"}),
    ("Criatividade", {"Graphics", "2DGraphics", "3DGraphics", "Photography", "VectorGraphics", "RasterGraphics", "AudioVideoEditing", "Music"}),
    ("Redes Sociais", {"Chat", "InstantMessaging", "IRCClient", "VideoConference", "Email", "Telephony"}),
    ("Entretenimento", {"Game", "AudioVideo", "Video", "Audio", "Player", "TV"}),
    ("Informação e Leitura", {"Education", "Science", "Literature", "Dictionary", "News", "Viewer", "Documentation"}),
    ("Desenvolvimento", {"Development", "IDE", "Debugger", "TextEditor"}),
    ("Utilitários", {"Utility", "System", "Settings", "FileManager", "TerminalEmulator", "Network", "WebBrowser", "Monitor", "Archiving", "Security"}),
]

# ícones que o tema MacTahoe desenha (já vêm no formato "squircle" do Mac)
TEMA = set()
for pasta in glob.glob("/usr/share/icons/MacTahoe*/apps/*"):
    for f in os.listdir(pasta):
        TEMA.add(os.path.splitext(f)[0])

def icone_valido(nome):
    """Caminho de ícone sem extensão, ou num disco desmontado: acha o arquivo ou usa o genérico."""
    if not os.path.isabs(nome) or os.path.isfile(nome):
        return nome
    for ext in (".png", ".svg", ".ico", ".xpm", ".jpg"):
        if os.path.isfile(nome + ext):
            return nome + ext
    return "application-x-executable"


def arquivo_do_icone(nome):
    """PNG ou SVG do ícone fora do tema MacTahoe (o maior que existir)."""
    if os.path.isabs(nome):
        return nome if os.path.exists(nome) else None
    bases = [os.path.join(CASA, ".local/share/icons/hicolor"), "/var/lib/flatpak/exports/share/icons/hicolor",
             os.path.join(CASA, ".local/share/flatpak/exports/share/icons/hicolor"), "/usr/share/icons/hicolor"]
    achados = []
    for b in bases:
        achados += glob.glob(os.path.join(b, "*", "apps", nome + ".png")) + glob.glob(os.path.join(b, "scalable", "apps", nome + ".svg"))
    achados += glob.glob(f"/usr/share/pixmaps/{nome}.png") + glob.glob(f"/usr/share/pixmaps/{nome}.svg")
    def tam(c):
        t = c.split("/hicolor/")[-1].split("/")[0]
        return 10000 if t == "scalable" or c.endswith(".svg") else int(t.split("x")[0]) if "x" in t else 0
    return max(achados, key=tam) if achados else None


def ja_e_squircle(nome):
    """Cantos transparentes e meio das bordas cheio: o ícone já tem o formato de app do Mac."""
    caminho = arquivo_do_icone(nome)
    if not caminho:
        return False
    try:
        from PIL import Image
        if caminho.endswith(".svg"):
            import subprocess, tempfile
            tmp = tempfile.NamedTemporaryFile(suffix=".png", delete=False).name
            subprocess.run(["rsvg-convert", "-w", "64", "-h", "64", caminho, "-o", tmp], check=True, capture_output=True)
            caminho = tmp
        im = Image.open(caminho).convert("RGBA").resize((64, 64))
        a = lambda x, y: im.getpixel((x, y))[3]
        # o corpo pode ter margem (a grade da Apple usa ~80% do quadro): testa margens de 0 a 12 px
        for m in range(0, 13):
            cantos = (a(m + 1, m + 1) + a(62 - m, m + 1) + a(m + 1, 62 - m) + a(62 - m, 62 - m)) / 4
            bordas = (a(32, m + 3) + a(32, 60 - m) + a(m + 3, 32) + a(60 - m, 32)) / 4
            if cantos < 60 and bordas > 200:
                # corpo cheio: um squircle é opaco em quase toda a área interna
                corpo = [a(x, y) for x in range(m + 6, 58 - m, 2) for y in range(m + 6, 58 - m, 2)]
                return sum(v > 200 for v in corpo) / max(1, len(corpo)) > 0.92
        return False
    except Exception:
        return False


LINGUAS = []
try:
    lc = locale.getlocale()[0] or os.environ.get("LANG", "")
    lc = lc.split(".")[0]
    LINGUAS = [lc, lc.split("_")[0]] if lc else []
except Exception:
    pass


def ler(caminho):
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    try:
        cp.read(caminho, encoding="utf-8")
    except Exception:
        return None
    return cp["Desktop Entry"] if cp.has_section("Desktop Entry") else None


def acoes(e):
    """Ações do próprio app (Nova janela etc.), para o menu do botão direito."""
    saida = []
    for a in filter(None, e.get("Actions", "").split(";")):
        s = f"Desktop Action {a}"
        if e.parser.has_section(s) and e.parser[s].get("Exec"):
            saida.append({"id": a, "nome": traduzido(e.parser[s], "Name") or a})
    return saida


def traduzido(e, chave):
    for l in LINGUAS:
        v = e.get(f"{chave}[{l}]")
        if v:
            return v
    return e.get(chave, "")


def categoria(cats):
    for nome, conj in CATEGORIAS:
        if cats & conj:
            return nome
    return "Outros"


def apps():
    vistos, lista = set(), []
    for pasta in PASTAS:
        for caminho in sorted(glob.glob(os.path.join(pasta, "**", "*.desktop"), recursive=True)):
            ident = os.path.relpath(caminho, pasta).replace("/", "-")
            if ident in vistos:
                continue
            vistos.add(ident)
            e = ler(caminho)
            if not e or e.get("Type") != "Application":
                continue
            if e.get("NoDisplay", "").lower() == "true" or e.get("Hidden", "").lower() == "true":
                continue
            so = e.get("OnlyShowIn")
            if ident == "apps-mac.desktop":   # a própria janela
                continue
            if so and "KDE" not in so.split(";"):
                continue
            if "KDE" in e.get("NotShowIn", "").split(";"):
                continue
            nome = traduzido(e, "Name")
            if not nome:
                continue
            cats = set(filter(None, e.get("Categories", "").split(";")))
            lista.append({
                "id": ident,
                "nome": nome,
                "icone": icone_valido(e.get("Icon", "application-x-executable")),
                # sem ícone próprio no tema: o Apps põe na base cinza arredondada, como o macOS 26/27
                "base": e.get("Icon", "") not in TEMA and not ja_e_squircle(e.get("Icon", "")),
                "categoria": categoria(cats),
                "arquivo": caminho,
                "acoes": acoes(e),
            })
    # um app por nome (há .desktop duplicados, ex.: dois "Dolphin", dois "Configurações")
    unicos = {}
    for a in lista:
        unicos.setdefault(a["nome"].lower(), a)
    lista = sorted(unicos.values(), key=lambda a: locale.strxfrm(a["nome"].lower()))
    return lista


def recentes(ids, n=7):
    """Os apps mais usados, pelo banco de atividades do KDE."""
    banco = os.path.join(CASA, ".local/share/kactivitymanagerd/resources/database")
    if not os.path.exists(banco):
        return []
    try:
        con = sqlite3.connect(f"file:{banco}?mode=ro", uri=True)
        linhas = con.execute(
            "SELECT targettedResource, SUM(cachedScore) s FROM ResourceScoreCache "
            "WHERE targettedResource LIKE 'applications:%' GROUP BY targettedResource ORDER BY s DESC LIMIT 40"
        ).fetchall()
        con.close()
    except Exception:
        return []
    saida = []
    for (rec, _) in linhas:
        i = rec.split(":", 1)[1]
        if i in ids and i not in saida:
            saida.append(i)
        if len(saida) >= n:
            break
    return saida


if __name__ == "__main__":
    try:
        locale.setlocale(locale.LC_ALL, "")
    except locale.Error:
        pass
    a = apps()
    print(json.dumps({"apps": a, "recentes": recentes({x["id"] for x in a})}, ensure_ascii=False))
