#!/usr/bin/env python3
"""Gestos do Mac que o KWin não tem, no touchscreen e no touchpad (lê os eventos sem capturar:
o KWin e os apps continuam recebendo tudo):
  pinça com 4+ dedos (polegar e três dedos se juntando)  -> Apps (o Launchpad do Mac)
  abrir 4+ dedos                                        -> mostrar a Mesa
  touchpad, 3 dedos para cima                           -> Mission Control (Visão Geral)
  touchpad, 3 dedos para baixo                          -> janelas do app ativo (App Exposé)
  touchscreen, 1 dedo subindo da borda de baixo         -> chama o Dock recolhido (como no iPad, #27)
No touchscreen, os de 3 dedos o KWin já faz; no touchpad ele só usa 4 (o Mac usa 3). Acesso aos aparelhos: regra de udev
(71-redrix-gestos.rules) que dá ao usuário logado leitura só de touchscreen e touchpad."""
import array
import fcntl
import math
import os
import selectors
import subprocess
import time

from evdev import InputDevice, ecodes as e, list_devices

APPS = os.path.expanduser("~/.local/bin/apps-mac")
ACOES = {
    "pinca": [APPS],
    "abrir": ["qdbus6", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component.invokeShortcut", "Show Desktop"],
}
AQUI = os.path.dirname(os.path.abspath(__file__))
ACOES["cima3"] = ["qdbus6", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component.invokeShortcut", "Overview"]
ACOES["baixo3"] = "expose"     # feito em Python (expose_app)
FECHA, ABRE = 0.62, 1.55        # razão do espalhamento final/inicial para contar como pinça/abertura
BORDA = 0.97                    # dedo que encosta abaixo disto (fração da altura) puxa o Dock


class Dock:
    """Avisa o Dock pelo DBus (org.redrix.Dock /Hud mostrar): toque/toqueFim/toqueFora, sem esperar resposta.
    Valores em décimos de milésimo da altura da tela (toqueFim: velocidade para cima, por segundo).
    A mensagem vai sempre para o nome conhecido: um proxy do dbus-python guardaria o endereço do processo
    do Dock de quando foi criado, e depois de o Dock reiniciar os avisos iriam para ninguém, sem erro."""
    def __init__(self):
        self.bus = None

    def mandar(self, tipo, valor):
        # cada evento do dedo vai na hora (o touchscreen manda ~100 por segundo): com menos, o Dock andava
        # aos saltos, sem acompanhar o dedo (#37)
        try:
            import dbus, dbus.lowlevel
            if self.bus is None:
                self.bus = dbus.SessionBus()
            m = dbus.lowlevel.MethodCallMessage("org.redrix.Dock", "/Hud", "org.redrix.Hud", "mostrar")
            m.append(tipo, int(valor), "", signature="sis")
            m.set_no_reply(True)
            self.bus.send_message(m)
        except Exception:          # sem DBus: tenta de novo no próximo
            self.bus = None


DOCK = Dock()


def expose_app():
    """Janelas do app da frente no efeito Window View (App Exposé)."""
    q = ["qdbus6", "org.kde.KWin"]
    nome = f"redrix-expose-{os.getpid()}-{int(time.time() * 1000)}"
    num = subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.loadScript", os.path.join(AQUI, "janelas-do-app.js"), nome],
                         capture_output=True, text=True).stdout.strip()
    subprocess.run(q + [f"/Scripting/Script{num}", "org.kde.kwin.Script.run"])
    ids = None
    for _ in range(10):
        time.sleep(0.05)
        log = subprocess.run(["journalctl", "--user", "-n", "40", "-o", "cat", "--since", "-5s"], capture_output=True, text=True).stdout
        linhas = [l for l in log.splitlines() if "REDRIX-EXPOSE" in l]
        if linhas:
            ids = linhas[-1].split("REDRIX-EXPOSE", 1)[1].split()
            break
    subprocess.run(q + ["/Scripting", "org.kde.kwin.Scripting.unloadScript", nome])
    if ids:
        subprocess.run(q + ["/org/kde/KWin/Effect/WindowView1", "org.kde.KWin.Effect.WindowView1.activate", ",".join(ids)])


def slots_do_kernel(dev, codigo, n):
    """EVIOCGMTSLOTS: o valor atual de `codigo` em cada slot (o kernel só manda mudanças, então um
    dedo que encosta onde outro saiu não reenvia a coordenada igual)."""
    buf = array.array("i", [codigo] + [0] * n)
    req = (2 << 30) | ((4 * (n + 1)) << 16) | (ord("E") << 8) | 0x0A
    try:
        fcntl.ioctl(dev.fd, req, buf)
        return list(buf[1:])
    except OSError:
        return [None] * n


class Aparelho:
    def __init__(self, dev):
        self.dev = dev
        self.slot = 0
        self.ultima = {}          # slot -> última [x, y] (o kernel não repete um valor igual ao anterior)
        self.pontos = {}          # slot -> [x, y] normalizados 0..1 (em mm no touchpad: mesma escala nos 2 eixos)
        abs_ = dict(dev.capabilities().get(e.EV_ABS, []))
        ix, iy = abs_[e.ABS_MT_POSITION_X], abs_[e.ABS_MT_POSITION_Y]
        # escala igual nos dois eixos (usa a resolução se houver, senão o maior lado)
        self.sx = 1 / (ix.resolution or 1) if ix.resolution else 1 / max(ix.max, iy.max)
        self.sy = 1 / (iy.resolution or 1) if iy.resolution else 1 / max(ix.max, iy.max)
        self.inicio = None        # (espalhamento, centro) quando chegou a 4 dedos
        self.ultimo = None
        self.touchpad = e.INPUT_PROP_POINTER in dev.input_props()
        nslots = abs_[e.ABS_MT_SLOT].max + 1 if e.ABS_MT_SLOT in abs_ else 1
        xs = slots_do_kernel(dev, e.ABS_MT_POSITION_X, nslots)
        ys = slots_do_kernel(dev, e.ABS_MT_POSITION_Y, nslots)
        for k in range(nslots):
            if xs[k] is not None and ys[k] is not None:
                self.ultima[k] = [xs[k] * self.sx, ys[k] * self.sy]
        self.tres = None          # [centro inicial, centro atual] de um gesto de exatamente 3 dedos
        self.mais = False         # o gesto passou de 3 dedos (aí não é o de 3)
        self.ymin, self.ymax = iy.min, iy.max
        self.novo = False         # um dedo acabou de encostar (vale até o próximo SYN_REPORT)
        self.puxa = None          # altura (0..1) em que o dedo encostou na borda de baixo
        self.rastro = []          # (tempo, altura) do dedo que puxa o Dock, para a velocidade ao soltar
        self.t = 0.0              # tempo do evento (do kernel) do quadro atual
        self.puxou = False        # o dedo já saiu da borda (daí em diante cada movimento vai ao Dock)

    def espalhamento(self):
        p = list(self.pontos.values())
        cx = sum(a[0] for a in p) / len(p); cy = sum(a[1] for a in p) / len(p)
        return sum(math.hypot(a[0] - cx, a[1] - cy) for a in p) / len(p), (cx, cy)

    def evento(self, ev):
        if ev.type == e.EV_ABS:
            if ev.code == e.ABS_MT_SLOT:
                self.slot = ev.value
            elif ev.code == e.ABS_MT_TRACKING_ID:
                if ev.value < 0:
                    self.pontos.pop(self.slot, None)
                else:   # dedo novo: começa da última posição conhecida do slot
                    self.pontos[self.slot] = list(self.ultima.get(self.slot, [None, None]))
                    self.novo = True
            elif ev.code in (e.ABS_MT_POSITION_X, e.ABS_MT_POSITION_Y) and self.slot in self.pontos:
                i = 0 if ev.code == e.ABS_MT_POSITION_X else 1
                self.pontos[self.slot][i] = ev.value * (self.sx if i == 0 else self.sy)
                self.ultima[self.slot] = list(self.pontos[self.slot])
        elif ev.type == e.EV_SYN and ev.code == e.SYN_REPORT:
            self.t = ev.timestamp()
            completos = {k: v for k, v in self.pontos.items() if None not in v}
            if self.touchpad:
                self.gesto3(completos)
                self.novo = False
            else:
                self.puxar_dock()
            if len(completos) >= 4 and len(completos) == len(self.pontos):
                s, c = self.espalhamento()
                if self.inicio is None:
                    self.inicio = (s, c)
                self.ultimo = (s, c)
            elif len(self.pontos) < 4 and self.inicio is not None:
                self.decidir()

    def altura(self, y):          # y guardado (escalado) -> fração 0..1 da altura do touchscreen
        return (y / self.sy - self.ymin) / max(1, self.ymax - self.ymin)

    def velocidade(self):
        """Altura por segundo (para cima) nos últimos ~60 ms do dedo; 0 se ele parou antes de soltar."""
        r = [(t, y) for t, y in self.rastro if self.t - t <= 0.06]
        if len(r) < 2 or self.t - r[-1][0] > 0.05:
            return 0.0
        (t0, y0), (t1, y1) = r[0], r[-1]
        return (y0 - y1) / max(0.008, t1 - t0)

    def soltar_dock(self):
        if self.puxa is not None and self.puxa >= 0 and self.puxou:
            DOCK.mandar("toqueFim", self.velocidade() * 10000)

    def puxar_dock(self):
        # só a altura importa: o X pode nem chegar (o kernel não repete um valor igual ao do toque anterior)
        n = len(self.pontos)
        if n == 0:
            self.soltar_dock()
            self.puxa = None; self.novo = False; self.rastro = []; self.puxou = False
            return
        if n > 1:                 # outro dedo: não é o gesto do Dock (solta o que estava puxando)
            if self.puxa is not None:
                self.soltar_dock()
                self.puxa = -1    # só recomeça quando todos soltarem
            return
        yy = next(iter(self.pontos.values()))[1]
        if yy is None:            # o dedo novo fica pendente até a altura chegar
            return
        y = self.altura(yy)
        if self.novo and self.puxa is None:
            self.novo = False
            if y >= BORDA:
                self.puxa = y; self.rastro = [(self.t, y)]
            else:
                DOCK.mandar("toqueFora", y * 10000)
        elif self.puxa is not None and self.puxa >= 0:
            if not self.rastro or self.rastro[-1][1] != y:
                self.rastro = self.rastro[-12:] + [(self.t, y)]
                if self.puxou or self.puxa - y > 0.003:   # depois de começar, segue o dedo até voltando
                    self.puxou = True
                    DOCK.mandar("toque", max(0.0, self.puxa - y) * 10000)

    def gesto3(self, completos):
        n = len(self.pontos)
        if n == 0:
            if self.tres and not self.mais:
                (x0, y0), (x1, y1) = self.tres
                dx, dy = x1 - x0, y1 - y0           # em mm (escala pela resolução do touchpad)
                if abs(dy) > 15 and abs(dy) > 2 * abs(dx):
                    g = "cima3" if dy < 0 else "baixo3"
                    print(f"gesto: {g} ({self.dev.name}, {dy:.0f} mm)", flush=True)
                    if ACOES[g] == "expose":
                        expose_app()
                    else:
                        subprocess.Popen(ACOES[g], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.tres = None; self.mais = False
            return
        if n > 3:
            self.mais = True
        if n == 3 and len(completos) == 3 and not self.mais:
            c = (sum(v[0] for v in completos.values()) / 3, sum(v[1] for v in completos.values()) / 3)
            self.tres = [c, c] if self.tres is None else [self.tres[0], c]

    def decidir(self):
        (s0, c0), (s1, c1) = self.inicio, self.ultimo
        self.inicio = self.ultimo = None
        if s0 <= 0:
            return
        r = s1 / s0
        andou = math.hypot(c1[0] - c0[0], c1[1] - c0[1])
        if andou > max(s0, s1):      # a mão deslizou: é um varrer, não pinça
            return
        gesto = "pinca" if r < FECHA else "abrir" if r > ABRE else None
        if gesto:
            print(f"gesto: {gesto} ({self.dev.name}, razão {r:.2f})", flush=True)
            subprocess.Popen(ACOES[gesto], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def eh_toque(dev):
    caps = dev.capabilities()
    abs_ = [c for c, _ in caps.get(e.EV_ABS, [])]
    if e.ABS_MT_POSITION_X not in abs_:
        return False
    props = dev.input_props()
    return e.INPUT_PROP_DIRECT in props or (e.INPUT_PROP_POINTER in props and e.BTN_TOOL_QUADTAP in caps.get(e.EV_KEY, []))


sel = selectors.DefaultSelector()
abertos = {}
proxima_busca = 0
while True:
    if time.time() >= proxima_busca:      # aparelhos novos (ou que voltaram depois do repouso)
        for caminho in list_devices():
            if caminho in abertos:
                continue
            try:
                d = InputDevice(caminho)
            except OSError:
                continue
            if eh_toque(d):
                abertos[caminho] = Aparelho(d)
                sel.register(d, selectors.EVENT_READ, abertos[caminho])
                print("lendo:", d.name, flush=True)
            else:
                d.close()
        proxima_busca = time.time() + 10
    for chave, _ in sel.select(timeout=2):
        ap = chave.data
        try:
            for ev in ap.dev.read():
                ap.evento(ev)
        except OSError:    # aparelho sumiu
            sel.unregister(ap.dev)
            abertos.pop(ap.dev.path, None)
