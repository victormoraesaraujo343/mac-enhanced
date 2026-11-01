#!/usr/bin/env python3
"""Serviço da ilha (ilha-dados.service): downloads e agentes (Claude Code, Codex) sem rodar nada
de tempos em tempos. Fica parado até o kernel avisar que algo mudou (inotify) e manda o resultado
para a ilha pelo DBus (org.redrix.Ilha: mostrar("downloads"|"agentes", 0, json)).
- downloads: a pasta Downloads; com algo baixando, a cada 1 s (a ilha calcula a velocidade);
- agentes: as pastas de log; "trabalhando" vira "parado" 45 s depois da última escrita, então
  enquanto algum agente trabalha há uma conferência a cada 15 s.
Ao iniciar, a ilha manda SIGHUP e recebe tudo de novo."""
import ctypes
import json
import os
import select
import signal
import struct
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import agentes      # noqa: E402
import downloads    # noqa: E402
import dbus         # noqa: E402

libc = ctypes.CDLL("libc.so.6", use_errno=True)
IN_MODIFY, IN_CLOSE_WRITE, IN_MOVED_FROM, IN_MOVED_TO, IN_CREATE, IN_DELETE, IN_ISDIR = 0x2, 0x8, 0x40, 0x80, 0x100, 0x200, 0x40000000
MASCARA = IN_MODIFY | IN_CLOSE_WRITE | IN_MOVED_FROM | IN_MOVED_TO | IN_CREATE | IN_DELETE
fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
vigias = {}      # wd -> (tipo, caminho)


def vigiar(caminho, tipo, recursivo=False):
    if not os.path.isdir(caminho):
        return
    wd = libc.inotify_add_watch(fd, caminho.encode(), MASCARA)
    if wd >= 0:
        vigias[wd] = (tipo, caminho)
    if recursivo:
        for raiz, dirs, _ in os.walk(caminho):
            for d in dirs:
                c = os.path.join(raiz, d)
                w = libc.inotify_add_watch(fd, c.encode(), MASCARA)
                if w >= 0:
                    vigias[w] = (tipo, c)


CASA = os.path.expanduser("~")
vigiar(downloads.pasta_downloads(), "downloads")
vigiar(os.path.join(CASA, ".claude/projects"), "agentes", recursivo=True)
vigiar(os.path.join(CASA, ".codex/sessions"), "agentes", recursivo=True)

ilha = None


def enviar(tipo, dados):
    global ilha
    texto = json.dumps(dados, ensure_ascii=False)
    for _ in range(2):
        try:
            if ilha is None:
                ilha = dbus.Interface(dbus.SessionBus().get_object("org.redrix.Ilha", "/Hud"), "org.redrix.Hud")
            ilha.mostrar(tipo, 0, texto)
            return True
        except dbus.DBusException:
            ilha = None     # a ilha reiniciou (ou ainda está subindo): pega de novo
    return False


def estado_agentes():
    return {"claude": agentes.claude(), "codex": agentes.codex(), "hora": int(time.time())}


ultimo = {"downloads": None, "agentes": None}
reenviar = False


def ao_hup(*_):
    """A ilha (re)abriu e pede tudo de novo (ela manda SIGHUP ao iniciar)."""
    global reenviar
    reenviar = True


signal.signal(signal.SIGHUP, ao_hup)
# o Python refaz o select sozinho depois de um sinal (PEP 475); este cano acorda o select de verdade
acordar_r, acordar_w = os.pipe()
os.set_blocking(acordar_r, False); os.set_blocking(acordar_w, False)
signal.set_wakeup_fd(acordar_w)
pendente = {"downloads": True, "agentes": True}
ultima_vez = {"downloads": 0.0, "agentes": 0.0}
while True:
    agora = time.time()
    if reenviar:
        reenviar = False
        for t in ("downloads", "agentes"):
            pendente[t], ultimo[t + "_cmp"], ultima_vez[t] = True, None, 0.0
    baixando = bool(ultimo["downloads"] and ultimo["downloads"]["andamento"])
    trabalhando = bool(ultimo["agentes"] and any((ultimo["agentes"].get(k) or {}).get("estado") == "trabalhando" for k in ("claude", "codex")))
    if baixando and agora - ultima_vez["downloads"] >= 1:
        pendente["downloads"] = True
    if trabalhando and agora - ultima_vez["agentes"] >= 15:
        pendente["agentes"] = True
    if agora - ultima_vez["agentes"] >= 300:        # limites do Codex e "hoje" mudam sem escrita nova
        pendente["agentes"] = True
    falhou = False
    for tipo, fn in (("downloads", downloads.estado), ("agentes", estado_agentes)):
        # agentes no máximo a cada 2 s (os logs são escritos várias vezes por segundo)
        if pendente[tipo] and (tipo == "downloads" or agora - ultima_vez[tipo] >= 2):
            pendente[tipo] = False
            ultima_vez[tipo] = agora
            try:
                d = fn()
            except Exception:
                continue
            comparavel = {k: v for k, v in d.items() if k != "hora"} if tipo == "agentes" else d
            if comparavel != ultimo.get(tipo + "_cmp") or tipo == "downloads" and d["andamento"]:
                ultimo[tipo] = d
                if enviar(tipo, d):
                    ultimo[tipo + "_cmp"] = comparavel
                else:                       # a ilha ainda não está no DBus: tenta de novo em 1 s
                    pendente[tipo], ultima_vez[tipo], falhou = True, 0.0, True
    espera = 1.0 if baixando or falhou else (2.0 if pendente["agentes"] else (15.0 if trabalhando else 300.0))
    r, _, _ = select.select([fd, acordar_r], [], [], espera)
    if acordar_r in r:
        try:
            os.read(acordar_r, 512)
        except BlockingIOError:
            pass
    if fd in r:
        try:
            dados = os.read(fd, 65536)
        except BlockingIOError:
            dados = b""
        i = 0
        while i + 16 <= len(dados):
            wd, masc, _, tam = struct.unpack_from("iIII", dados, i)
            nome = dados[i + 16:i + 16 + tam].rstrip(b"\0").decode(errors="ignore")
            i += 16 + tam
            tipo, caminho = vigias.get(wd, (None, None))
            if not tipo:
                continue
            pendente[tipo] = True
            if masc & IN_ISDIR and masc & (IN_CREATE | IN_MOVED_TO) and tipo == "agentes":
                vigiar(os.path.join(caminho, nome), "agentes", recursivo=True)
