#!/usr/bin/env python3
"""Ajudante do Dock.
  dock.py acoes <arquivo.desktop>        -> JSON [{id, nome}] das ações do app (Nova Janela etc.)
  dock.py rodar <arquivo.desktop> <id>   -> executa a ação
  dock.py downloads                      -> JSON dos 24 arquivos mais recentes de ~/Downloads
  dock.py lixo                           -> "cheio" ou "vazio"
  dock.py janela fechar|minimizar <ids>  -> pede ao KWin (script) para fechar/minimizar essas janelas
"""
import configparser
import json
import locale
import mimetypes
import os
import pathlib
import shlex
import subprocess
import sys

CASA = os.path.expanduser("~")


def ler(caminho):
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    cp.read(caminho, encoding="utf-8")
    return cp


def traduzido(sec, chave):
    lc = (locale.getlocale()[0] or os.environ.get("LANG", "")).split(".")[0]
    for l in (lc, lc.split("_")[0]):
        if l and sec.get(f"{chave}[{l}]"):
            return sec.get(f"{chave}[{l}]")
    return sec.get(chave, "")


PASTAS = [os.path.join(CASA, ".local/share/applications"), "/var/lib/flatpak/exports/share/applications",
          os.path.join(CASA, ".local/share/flatpak/exports/share/applications"), "/usr/local/share/applications",
          "/usr/share/applications"]


def caminho(arquivo):
    """'applications:x.desktop', 'x.desktop' ou caminho -> caminho absoluto do .desktop"""
    a = arquivo.split(":", 1)[1] if arquivo.startswith("applications:") else arquivo
    a = a[7:] if a.startswith("file://") else a
    if os.path.isabs(a):
        return a
    for p in PASTAS:
        c = os.path.join(p, a)
        if os.path.exists(c):
            return c
    return a


def acoes(arquivo):
    cp = ler(caminho(arquivo))
    if not cp.has_section("Desktop Entry"):
        return []
    ids = [a for a in cp["Desktop Entry"].get("Actions", "").split(";") if a]
    saida = []
    for a in ids:
        s = f"Desktop Action {a}"
        if cp.has_section(s) and cp[s].get("Exec"):
            saida.append({"id": a, "nome": traduzido(cp[s], "Name")})
    return saida


def rodar(arquivo, ident):
    cp = ler(caminho(arquivo))
    cmd = cp[f"Desktop Action {ident}"]["Exec"]
    # tira os códigos de campo (%u %f %U %F %i %c %k)
    partes = [p for p in shlex.split(cmd) if not (len(p) == 2 and p.startswith("%"))]
    subprocess.Popen(partes, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def icone_do_tipo(caminho):
    if os.path.isdir(caminho):
        return "folder"
    tipo, _ = mimetypes.guess_type(caminho)
    return (tipo or "application/octet-stream").replace("/", "-")


def downloads():
    pasta = os.path.join(CASA, "Downloads")
    try:
        nomes = [n for n in os.listdir(pasta) if not n.startswith(".")]
    except FileNotFoundError:
        return []
    itens = sorted(nomes, key=lambda n: os.path.getmtime(os.path.join(pasta, n)), reverse=True)[:24]
    saida = []
    for n in itens:
        c = os.path.join(pasta, n)
        tipo, _ = mimetypes.guess_type(c)
        # uri: o endereço com os caracteres especiais codificados (arrastar para outro app, #1)
        saida.append({"nome": n, "url": "file://" + c, "uri": pathlib.Path(c).as_uri(), "icone": icone_do_tipo(c),
                      "imagem": bool(tipo and tipo.startswith("image/"))})
    return saida


def lixo():
    return "cheio" if os.listdir(os.path.join(CASA, ".local/share/Trash/files")) else "vazio"


def janela(acao, ids):
    """O pedido de fechar pelo protocolo de janelas do Plasma é ignorado por alguns apps (VLC);
    o closeWindow() do próprio KWin funciona com todos (nativos e Xwayland)."""
    import tempfile
    lista = json.dumps([i if i.startswith("{") else "{" + i + "}" for i in ids])
    corpo = {"fechar": "w.closeWindow()", "minimizar": "w.minimized = true"}[acao]
    js = f"const ids = {lista};\nfor (const w of workspace.windowList()) if (ids.includes(w.internalId.toString())) {corpo};\n"
    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
        f.write(js)
    nome = f"dock-{os.getpid()}"
    q = ["qdbus6", "org.kde.KWin"]
    num = subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.loadScript", f.name, nome],
                         capture_output=True, text=True).stdout.strip()
    subprocess.run(q + [f"/Scripting/Script{num}", "org.kde.kwin.Script.run"])
    subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.unloadScript", nome])
    os.unlink(f.name)


if __name__ == "__main__":
    try:
        locale.setlocale(locale.LC_ALL, "")
    except locale.Error:
        pass
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "acoes":
        print(json.dumps(acoes(sys.argv[2]), ensure_ascii=False))
    elif cmd == "rodar":
        rodar(sys.argv[2], sys.argv[3])
    elif cmd == "caminho":
        print(caminho(sys.argv[2]))
    elif cmd == "autostart":
        import shutil
        os.makedirs(os.path.join(CASA, ".config/autostart"), exist_ok=True)
        shutil.copy(caminho(sys.argv[2]), os.path.join(CASA, ".config/autostart"))
    elif cmd == "mostrar":
        subprocess.Popen(["dolphin", "--select", caminho(sys.argv[2])], start_new_session=True)
    elif cmd == "downloads":
        print(json.dumps(downloads(), ensure_ascii=False))
    elif cmd == "janela":
        janela(sys.argv[2], sys.argv[3:])
    elif cmd == "lixo":
        try:
            print(lixo())
        except FileNotFoundError:
            print("vazio")
