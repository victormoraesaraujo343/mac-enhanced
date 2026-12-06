#!/usr/bin/env python3
"""O que o menu do botão direito do Apps faz (#59). Sempre responde JSON numa linha.

  acoes.py info   <arquivo.desktop>            tipo do app e o que já está marcado (Dock, Mesa, início)
  acoes.py previa <arquivo.desktop>            o que a desinstalação leva junto, para a confirmação
  acoes.py desinstalar <arquivo.desktop> [--dados]
  acoes.py dock|mesa|inicio <arquivo.desktop> 0|1
  acoes.py mostrar <arquivo.desktop>           seleciona o app no Dolphin
  acoes.py rodar <arquivo.desktop> <ação>      "Nova janela" e afins

Tipos: flatpak, appimage, pacote (pacman/AUR), steam, atalho (só o .desktop é removido) e sistema
(não sai: o Plasma e o que o macOS Enhanced usa). O que está na pasta pessoal vai para o Lixo;
pacotes saem pelo pacman com a senha pedida pelo polkit.
"""
import glob
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time

AQUI = os.path.dirname(os.path.realpath(__file__))
sys.path[:0] = [AQUI, os.path.join(AQUI, "../19-dock")]
import apps as lista_apps  # noqa: E402
import dock  # noqa: E402

CASA = os.path.expanduser("~")
APPS_USUARIO = os.path.join(CASA, ".local/share/applications")
AUTOSTART = os.path.join(CASA, ".config/autostart")
FLATPAK = {"user": os.path.join(CASA, ".local/share/flatpak"), "system": "/var/lib/flatpak"}

# o sistema e o que as peças do macOS Enhanced abrem (00-dependencias): sem "Desinstalar"
PROTEGIDOS = {
    "dolphin", "systemsettings", "konsole", "spectacle", "kcalc", "plasma-systemmonitor", "kinfocenter", "kmenuedit",
    "kwin", "plasma-desktop", "plasma-workspace", "plasma-integration", "polkit-kde-agent", "kscreen", "powerdevil",
    "kwalletmanager", "kvantum", "layer-shell-qt", "libplasma", "plasma5support", "kirigami", "kirigami-addons",
    "kdeplasma-addons", "kwindowsystem", "milou", "qt6-tools", "qt6-declarative", "qt6-multimedia", "qt6-5compat",
    "python", "python-dbus", "python-pillow", "python-gobject", "flatpak", "pacman", "glib2", "kde-cli-tools", "sddm",
}


class Falha(Exception):
    """Mensagem pronta para a tela."""


class Cancelado(Exception):
    """A pessoa fechou o pedido de senha: não é erro."""


def rodar(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, env={**os.environ, "LC_ALL": "C"})


# ---- de onde o app veio ------------------------------------------------------------------------------
def comando(linha):
    """Exec -> (programa com caminho completo ou None, argumentos sem os códigos %u, %F…)"""
    try:
        p = shlex.split(linha)
    except ValueError:
        p = linha.split()
    if p and os.path.basename(p[0]) == "env":
        p = p[1:]
        while p and (p[0].startswith("-") or re.match(r"[A-Za-z_]\w*=", p[0])):
            p = p[2:] if p[0] in ("-u", "--unset", "-C", "--chdir") else p[1:]
    if not p:
        return None, []
    prog = p[0] if os.path.isabs(p[0]) else shutil.which(p[0])
    return (prog if prog and os.path.exists(prog) else None), [a for a in p[1:] if not re.fullmatch(r"%[a-zA-Z]", a)]


def e_appimage(caminho):
    if not caminho or not os.path.isfile(caminho):
        return False
    if caminho.lower().endswith(".appimage"):
        return True
    try:
        with open(caminho, "rb") as f:
            return f.read(11)[8:10] == b"AI"
    except OSError:
        return False


def dono(caminho):
    """Pacote que instalou o arquivo, ou None."""
    if not shutil.which("pacman"):
        return None
    r = rodar("pacman", "-Qoq", "--", caminho)
    return r.stdout.split()[0] if r.returncode == 0 and r.stdout.strip() else None


def arquivos(pacotes):
    r = rodar("pacman", "-Qlq", "--", *pacotes)
    return {l for l in r.stdout.splitlines() if not l.endswith("/")}


def visivel(e):
    return e.get("NoDisplay", "").lower() != "true" and e.get("Hidden", "").lower() != "true"


def principal(e, args):
    """Quanto este .desktop parece ser o do próprio AppImage, e não o de algo que ele abre
    (um launcher com "--game nome"): 2 integrado por um gerenciador, 1 sem argumentos, 0 atalho."""
    if e.get("X-AppImage-Name") or e.get("X-AppImage-Version") or e.get("TryExec"):
        return 2
    return 0 if any(not a.startswith("-") for a in args) else 1


def do_mesmo_appimage(programa):
    """Todos os .desktop do usuário que abrem este AppImage: [(caminho, entrada, nota)]"""
    real, saida = os.path.realpath(programa), []
    for c in glob.glob(os.path.join(APPS_USUARIO, "**", "*.desktop"), recursive=True):
        e = lista_apps.ler(c)
        if e is None:
            continue
        p, args = comando(e.get("Exec", ""))
        if p and os.path.realpath(p) == real:
            saida.append((c, e, principal(e, args)))
    return saida


def jogo_steam(ident):
    """O jogo está instalado em alguma biblioteca da Steam?"""
    for raiz in (".steam/steam", ".local/share/Steam"):
        vdf = os.path.join(CASA, raiz, "steamapps/libraryfolders.vdf")
        if os.path.exists(vdf):
            with open(vdf, encoding="utf-8", errors="replace") as f:
                pastas = re.findall(r'"path"\s+"([^"]+)"', f.read())
            return any(os.path.exists(os.path.join(p, "steamapps", f"appmanifest_{ident}.acf")) for p in pastas)
    return False


def analisar(arquivo):
    e = lista_apps.ler(arquivo)
    if e is None:
        raise Falha("O aplicativo não está mais instalado.")
    d = {"arquivo": arquivo, "entrada": e, "nome": lista_apps.traduzido(e, "Name") or os.path.basename(arquivo)}
    programa, args = comando(e.get("Exec", ""))
    d["programa"] = programa
    na_casa = os.path.realpath(arquivo).startswith(CASA + "/")

    ident = e.get("X-Flatpak", "").strip()
    if not ident and "/flatpak/exports/" in arquivo:
        ident = os.path.basename(arquivo)[:-len(".desktop")]
    if ident:
        ordem = ["system", "user"] if arquivo.startswith(FLATPAK["system"]) else ["user", "system"]
        for onde in ordem:
            if os.path.isdir(os.path.join(FLATPAK[onde], "app", ident)):
                return {**d, "tipo": "flatpak", "id": ident, "onde": onde}

    pacote = None if na_casa else dono(arquivo)
    jogo = re.search(r"steam://rungameid/(\d+)", e.get("Exec", ""))
    if not pacote and jogo:
        return {**d, "tipo": "steam", "jogo": jogo[1]} if jogo_steam(jogo[1]) else {**d, "tipo": "atalho"}

    if not pacote and programa:
        # peça do macOS Enhanced (links em ~/.local/bin para a versão instalada)
        real = os.path.realpath(programa)
        if real.startswith((os.path.join(CASA, ".local/share/macos-enhanced/"), os.path.dirname(AQUI) + "/")):
            return {**d, "tipo": "sistema"}
        if e_appimage(real) and not dono(real):
            mesmos = do_mesmo_appimage(real)
            nota = principal(e, args)
            outros = [m for m in mesmos if os.path.realpath(m[0]) != os.path.realpath(arquivo)]
            if nota == 0 or any(visivel(m[1]) and m[2] > nota for m in outros):
                return {**d, "tipo": "atalho"}
            return {**d, "tipo": "appimage", "appimage": real, "mesmos": outros}
        # cópia pessoal do .desktop de um pacote (mesmo nome de arquivo): é o app do pacote
        if na_casa:
            for p in ("/usr/share/applications", "/usr/local/share/applications"):
                c = os.path.join(p, os.path.basename(arquivo))
                if os.path.exists(c):
                    pacote = dono(c)
                    break
    if pacote:
        return {**d, "tipo": "sistema" if pacote in PROTEGIDOS else "pacote", "pacote": pacote}
    # .desktop solto: na pasta pessoal dá para tirar o atalho; fora dela, só quem instalou sabe
    return {**d, "tipo": "atalho" if na_casa else "sistema"}


# ---- Dock, Mesa e início da sessão ---------------------------------------------------------------------
def ident(arquivo):
    return os.path.basename(arquivo)


def dock_dbus(metodo, *args):
    return rodar("qdbus6", "org.redrix.Dock", "/Hud", "org.redrix.Hud." + metodo, *args)


def endereco(arquivo):
    """Como o Dock guarda um app: applications:x.desktop, ou o caminho se estiver numa subpasta."""
    return ("applications:" + ident(arquivo)) if os.path.dirname(arquivo) in lista_apps.PASTAS else "file://" + arquivo


def no_dock(arquivo):
    """Endereço com que o app está fixo no Dock, ou None."""
    from urllib.parse import unquote
    try:
        fixos = json.loads(dock_dbus("estado").stdout).get("fixos", [])
    except ValueError:
        return None
    alvo = endereco(arquivo)
    return next((f for f in fixos if unquote(f).split("?")[0] == alvo), None)


def por_no_dock(arquivo, sim):
    atual = no_dock(arquivo)
    if sim and not atual:
        dock_dbus("mostrar", "fixar", "1", endereco(arquivo))
    elif not sim and atual:
        dock_dbus("mostrar", "fixar", "0", atual)


def pasta_mesa():
    p = rodar("xdg-user-dir", "DESKTOP").stdout.strip()
    return p if p and os.path.realpath(p) != os.path.realpath(CASA) else os.path.join(CASA, "Desktop")


def na_mesa(arquivo):
    """Atalhos deste app na Mesa: o link que o Apps põe ou uma cópia com o mesmo nome."""
    return [c for c in glob.glob(os.path.join(glob.escape(pasta_mesa()), "*.desktop"))
            if ident(c) == ident(arquivo) or os.path.realpath(c) == os.path.realpath(arquivo)]


def por_na_mesa(arquivo, sim):
    atuais = na_mesa(arquivo)
    if sim and not atuais:
        # link, não cópia: acompanha as atualizações do app, e o Plasma abre sem perguntar
        os.makedirs(pasta_mesa(), exist_ok=True)
        os.symlink(arquivo, os.path.join(pasta_mesa(), ident(arquivo)))
    elif not sim:
        for c in atuais:
            os.unlink(c) if os.path.islink(c) else lixo(c)


def no_inicio(arquivo):
    c = os.path.join(AUTOSTART, ident(arquivo))
    if not os.path.exists(c):
        return False
    e = lista_apps.ler(c)
    return e is not None and e.get("Hidden", "").lower() != "true"


def por_no_inicio(arquivo, sim):
    c = os.path.join(AUTOSTART, ident(arquivo))
    if sim:
        os.makedirs(AUTOSTART, exist_ok=True)
        if os.path.lexists(c):
            os.unlink(c)
        shutil.copyfile(arquivo, c)
    elif os.path.lexists(c):
        os.unlink(c)


# ---- app aberto ------------------------------------------------------------------------------------------
def processos(d):
    """PIDs do app."""
    if d["tipo"] == "pacote":
        meus = arquivos([d["pacote"]])
    elif d["tipo"] not in ("flatpak", "appimage"):
        return []
    saida = []
    for p in os.listdir("/proc"):
        if not p.isdigit() or int(p) == os.getpid():
            continue
        try:
            if d["tipo"] == "flatpak":
                with open(f"/proc/{p}/cgroup") as f:
                    sim = f"/app-flatpak-{d['id']}-" in f.read()
            else:
                exe = os.readlink(f"/proc/{p}/exe").removesuffix(" (deleted)")
                if d["tipo"] == "pacote":
                    sim = exe in meus
                else:
                    sim = exe == d["appimage"]
                    if not sim and "/.mount_" in exe:   # o programa de dentro, montado em /tmp/.mount_xxx
                        with open(f"/proc/{p}/environ", "rb") as f:
                            amb = f.read().split(b"\0")
                        sim = b"APPIMAGE=" + d["appimage"].encode() in amb
            if sim:
                saida.append(int(p))
        except OSError:
            pass
    return saida


def fechar_janelas(pids):
    """Pede ao KWin para fechar as janelas desses processos (o app pode perguntar se salva) e
    espera. Devolve True se não sobrou nenhuma."""
    import tempfile
    import dbus
    import dbus.mainloop.glib
    import dbus.service
    from gi.repository import GLib
    bus = dbus.SessionBus(mainloop=dbus.mainloop.glib.DBusGMainLoop())
    laco, ids = GLib.MainLoop(), []

    class Resposta(dbus.service.Object):      # o script do KWin responde por aqui
        @dbus.service.method("org.redrix.Janelas", in_signature="s")
        def ids(self, s):
            ids.extend(i for i in s.split(",") if i)
            laco.quit()
    Resposta(bus, "/Janelas")

    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as f:
        f.write(f"const p = {json.dumps(pids)};\n"
                "const js = workspace.windowList().filter(w => (w.normalWindow || w.dialog) && p.includes(w.pid));\n"
                f"callDBus('{bus.get_unique_name()}', '/Janelas', 'org.redrix.Janelas', 'ids', js.map(w => w.internalId.toString()).join(','));\n"
                "for (const w of js) w.closeWindow();\n")
    q, nome = ["qdbus6", "org.kde.KWin"], f"apps-{os.getpid()}"
    num = rodar(*q, "/Scripting", "org.kde.kwin.Scripting.loadScript", f.name, nome).stdout.strip()
    rodar(*q, f"/Scripting/Script{num}", "org.kde.kwin.Script.run")
    GLib.timeout_add(3000, laco.quit)
    laco.run()
    rodar(*q, "/Scripting", "org.kde.kwin.Scripting.unloadScript", nome)
    os.unlink(f.name)
    for _ in range(100):       # ~30 s: o app pode estar perguntando se salva
        ids = [i for i in ids if rodar(*q, "/KWin", "org.kde.KWin.getWindowInfo", i).stdout.strip()]
        if not ids:
            return True
        time.sleep(0.3)
    return False


def encerrar(d):
    pids = processos(d)
    if not pids:
        return
    if not fechar_janelas(pids):
        raise Falha(f"{d['nome']} ainda está aberto.")
    # sem janelas: o que sobrou é o app na bandeja ou terminando
    for sinal, vezes in ((None, 10), (signal.SIGTERM, 25)):
        for p in processos(d) if sinal else []:
            try:
                os.kill(p, sinal)
            except OSError:
                pass
        for _ in range(vezes):
            if not processos(d):
                return
            time.sleep(0.2)
    raise Falha(f"{d['nome']} ainda está aberto.")


# ---- desinstalar -------------------------------------------------------------------------------------------
def lixo(caminho):
    r = rodar("gio", "trash", "--", caminho)
    if r.returncode != 0:
        raise Falha(f"Não deu para mover {os.path.basename(caminho)} para o Lixo.")


def icones(e, saem):
    """Ícones na pasta pessoal que eram só deste app (nenhum .desktop que fica usa o mesmo)."""
    nome = e.get("Icon", "")
    if not nome:
        return []
    for c in glob.glob(os.path.join(APPS_USUARIO, "**", "*.desktop"), recursive=True):
        if c not in saem:
            o = lista_apps.ler(c)
            if o is not None and o.get("Icon", "") == nome:
                return []
    if os.path.isabs(nome):
        return [c for c in [nome] + [nome + x for x in (".png", ".svg", ".xpm", ".ico")]
                if os.path.isfile(c) and c.startswith(CASA + "/")]
    base = glob.escape(os.path.join(CASA, ".local/share/icons/hicolor"))
    return glob.glob(os.path.join(base, "*/apps", glob.escape(nome) + ".*"))


def retirada(pacote):
    """O que o pacman tira junto: (pacotes que saem, pacotes que precisam dele)."""
    r = rodar("pacman", "-Rsp", "--print-format", "%n", "--", pacote)
    presos = re.findall(r"required by (\S+)", r.stdout + r.stderr)
    if r.returncode != 0 and not presos:
        raise Falha("O pacman não conseguiu preparar a desinstalação.")
    return ([] if r.returncode else r.stdout.split()), sorted(set(presos))


def tamanho(b):
    for u in ("bytes", "KB", "MB"):
        if b < 1000:
            break
        b /= 1000
    else:
        u = "GB"
    return (f"{b:.1f}".replace(".", ",") if u == "GB" else f"{b:.0f}") + " " + u


def nomes_dos_apps(caminhos, menos):
    """Nomes dos apps visíveis entre esses .desktop, sem repetir e sem o próprio."""
    nomes = []
    for c in sorted(caminhos):
        e = lista_apps.ler(c)
        if e is not None and e.get("Type") == "Application" and visivel(e):
            n = lista_apps.traduzido(e, "Name")
            if n and n != menos and n not in nomes:
                nomes.append(n)
    return nomes


def previa(d):
    t = d["tipo"]
    s = {"tipo": t, "nome": d["nome"], "origem": "", "apps": [], "pacotes": [], "usadoPor": [], "dados": False, "senha": False,
         "aberto": bool(processos(d))}
    if t == "flatpak":
        r = rodar("flatpak", "info", "--" + d["onde"], "--show-size", d["id"])
        n = re.sub(r"\D", "", r.stdout)
        s["origem"] = "Flatpak" + (" · " + tamanho(int(n)) if n else "")
        s["dados"] = os.path.isdir(os.path.join(CASA, ".var/app", d["id"]))
        s["senha"] = d["onde"] == "system" and rodar("pkcheck", "--action-id", "org.freedesktop.Flatpak.app-uninstall",
                                                     "--process", str(os.getpid())).returncode != 0
    elif t == "appimage":
        s["origem"] = "AppImage · " + tamanho(os.path.getsize(d["appimage"]))
        s["apps"] = nomes_dos_apps([m[0] for m in d["mesmos"]], d["nome"])
    elif t == "pacote":
        saem, presos = retirada(d["pacote"])
        protegidos = [p for p in saem if p in PROTEGIDOS]
        s["usadoPor"] = presos or (["o sistema"] if protegidos else [])
        s["senha"] = True
        if saem:
            r = rodar("pacman", "-Rsp", "--print-format", "%s", "--", d["pacote"])
            s["origem"] = "Pacote · " + tamanho(sum(int(x) for x in r.stdout.split() if x.isdigit()))
            s["apps"] = nomes_dos_apps([c for c in arquivos(saem) if re.fullmatch(r"/usr/share/applications/.*\.desktop", c)], d["nome"])
            s["pacotes"] = [p for p in saem if p != d["pacote"]]
        else:
            s["origem"] = "Pacote"
    elif t == "steam":
        s["origem"] = "Steam"
    return s


def limpar(arquivo, endereco_dock):
    """Tira o app do Dock, da Mesa e do início da sessão."""
    if endereco_dock:
        dock_dbus("mostrar", "fixar", "0", endereco_dock)
    por_na_mesa(arquivo, False)
    por_no_inicio(arquivo, False)


def desinstalar(d, dados):
    t = d["tipo"]
    if t == "sistema":
        raise Falha("Este aplicativo faz parte do sistema.")
    if t == "steam":
        # a própria Steam confirma e desinstala
        subprocess.Popen(["steam", f"steam://uninstall/{d['jogo']}"], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    if t == "pacote":
        saem, presos = retirada(d["pacote"])
        if presos or any(p in PROTEGIDOS for p in saem):
            raise Falha("Outros programas precisam dele.")
    # os .desktop que vão sair, e como cada um está no Dock (depois de removidos não dá mais para saber)
    saem = [d["arquivo"]] + ([m[0] for m in d["mesmos"]] if t == "appimage" else [])
    if t == "pacote":
        saem += [c for c in arquivos(retirada(d["pacote"])[0]) if c.startswith("/usr/share/applications/") and c not in saem]
    no = {c: no_dock(c) for c in saem}
    encerrar(d)

    if t == "flatpak":
        r = rodar("flatpak", "uninstall", "-y", "--" + d["onde"], d["id"])
        if r.returncode != 0:
            erro = (r.stderr or r.stdout).strip()
            if re.search(r"not allowed|dismissed|not authorized|cancel", erro, re.I):
                raise Cancelado
            raise Falha(erro.splitlines()[-1] if erro else "O Flatpak não conseguiu desinstalar.")
    elif t == "pacote":
        r = rodar("pkexec", "pacman", "-Rs", "--noconfirm", "--", d["pacote"])
        if r.returncode == 126:
            raise Cancelado
        if r.returncode == 127:
            raise Falha("Sem autorização para desinstalar.")
        if r.returncode != 0:
            erro = (r.stderr or r.stdout).strip()
            if "lock database" in erro:
                raise Falha("Outra instalação está em andamento.")
            raise Falha(erro.splitlines()[-1] if erro else "O pacman não conseguiu desinstalar.")
    elif t == "appimage":
        ics = icones(d["entrada"], saem)
        lixo(d["appimage"])          # primeiro: se falhar, o resto fica como estava
        for c in ics:
            lixo(c)

    for c in saem:
        # na pasta pessoal: o atalho, os do AppImage ou a cópia pessoal do .desktop do pacote/Flatpak
        if c.startswith(APPS_USUARIO + "/") and os.path.lexists(c):
            lixo(c)
        limpar(c, no[c])
    if t == "flatpak" and dados and os.path.isdir(os.path.join(CASA, ".var/app", d["id"])):
        lixo(os.path.join(CASA, ".var/app", d["id"]))
    rodar("update-desktop-database", APPS_USUARIO)


def main(args):
    cmd, arquivo = args[0], args[1]
    if cmd == "rodar":
        dock.rodar(arquivo, args[2])
        return {}
    if cmd in ("dock", "mesa", "inicio"):
        {"dock": por_no_dock, "mesa": por_na_mesa, "inicio": por_no_inicio}[cmd](arquivo, args[2] == "1")
        return {}
    d = analisar(arquivo)
    if cmd == "info":
        return {"tipo": d["tipo"], "noDock": bool(no_dock(arquivo)), "naMesa": bool(na_mesa(arquivo)), "noInicio": no_inicio(arquivo)}
    if cmd == "mostrar":
        subprocess.Popen(["dolphin", "--new-window", "--select", d.get("appimage") or arquivo], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {}
    if cmd == "previa":
        return previa(d)
    if cmd == "desinstalar":
        desinstalar(d, "--dados" in args)
        return {}
    raise SystemExit(__doc__)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    try:
        lista_apps.locale.setlocale(lista_apps.locale.LC_ALL, "")
    except lista_apps.locale.Error:
        pass
    try:
        s = {"ok": True, **main(sys.argv[1:])}
    except Cancelado:
        s = {"ok": False, "cancelado": True}
    except Falha as f:
        s = {"ok": False, "erro": str(f)}
    except Exception as x:
        print(repr(x), file=sys.stderr)
        s = {"ok": False, "erro": "Algo deu errado.", "detalhe": repr(x)}
    print(json.dumps(s, ensure_ascii=False))
