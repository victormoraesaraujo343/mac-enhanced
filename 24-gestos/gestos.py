#!/usr/bin/env python3
"""Gestos do Mac que o KWin não tem, no touchscreen e no touchpad (lê os eventos sem capturar:
o KWin e os apps continuam recebendo tudo):
  pinça com 4+ dedos (polegar e três dedos se juntando)  -> Apps (o Launchpad do Mac)
  abrir 4+ dedos                                        -> mostrar a Mesa
  touchpad, 3 dedos para cima                           -> Mission Control (Visão Geral)
  touchpad, 3 dedos para baixo                          -> janelas do app ativo (App Exposé)
  touchscreen, 1 dedo subindo da borda de baixo         -> chama o Dock recolhido (como no iPad, #27)
  touchscreen, 1 dedo descendo do topo, à direita       -> Central de Controle, seguindo o dedo (#38)
  touchscreen, 1 dedo descendo do topo, no resto        -> Central de Notificações, seguindo o dedo (#39)
  touchscreen, 1 dedo descendo no meio da tela          -> Spotlight, seguindo o dedo; o próprio Spotlight
                                                           só aceita se o dedo começou na Mesa (#40)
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
TOPO = 0.03                     # ... acima disto (a barra de cima) puxa a Central ou as Notificações
DIREITA = 0.72                  # no topo, à direita disto (fração da largura) é a Central de Controle


class Aviso:
    """Avisa uma peça pelo DBus (<nome> /Hud org.redrix.Hud.mostrar(tipo, valor, texto)), sem esperar resposta.
    Valores em décimos de milésimo da altura da tela (os de fim: velocidade, por segundo).
    Dock: toque/toqueFim/toqueFora. Central, Notificações e Spotlight: puxar/puxarFim (texto = "x,y"
    de onde o dedo começou, em fração da tela).
    A mensagem vai sempre para o nome conhecido: um proxy do dbus-python guardaria o endereço do processo
    de quando foi criado, e depois de a peça reiniciar os avisos iriam para ninguém, sem erro."""
    bus = None

    def __init__(self, nome):
        self.nome = nome

    def mandar(self, tipo, valor, texto=""):
        # cada evento do dedo vai na hora (o touchscreen manda ~100 por segundo): com menos, o Dock andava
        # aos saltos, sem acompanhar o dedo (#37)
        try:
            import dbus, dbus.lowlevel
            if Aviso.bus is None:
                Aviso.bus = dbus.SessionBus()
            m = dbus.lowlevel.MethodCallMessage(self.nome, "/Hud", "org.redrix.Hud", "mostrar")
            m.append(tipo, int(valor), texto, signature="sis")
            m.set_no_reply(True)
            Aviso.bus.send_message(m)
        except Exception:          # sem DBus: tenta de novo no próximo
            Aviso.bus = None


DOCK = Aviso("org.redrix.Dock")
PAINEIS = {"central": Aviso("org.redrix.Central"), "notificacoes": Aviso("org.redrix.Notificacoes"),
           "meio": Aviso("org.redrix.Spotlight")}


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
        self.xmin, self.xmax = ix.min, ix.max
        self.novo = False         # um dedo acabou de encostar (vale até o próximo SYN_REPORT)
        self.zona = None          # onde o dedo único encostou: dock | central | notificacoes | meio | - (nada)
        self.ini = (0.0, 0.0)     # (x, y) em fração da tela, onde encostou
        self.rastro = []          # (tempo, altura) do dedo, para a velocidade ao soltar
        self.t = 0.0              # tempo do evento (do kernel) do quadro atual
        self.puxou = False        # o gesto começou de fato (daí em diante cada movimento vai à peça)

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
                self.um_dedo()
            if len(completos) >= 4 and len(completos) == len(self.pontos):
                s, c = self.espalhamento()
                if self.inicio is None:
                    self.inicio = (s, c)
                self.ultimo = (s, c)
            elif len(self.pontos) < 4 and self.inicio is not None:
                self.decidir()

    def altura(self, y):          # y guardado (escalado) -> fração 0..1 da altura do touchscreen
        return (y / self.sy - self.ymin) / max(1, self.ymax - self.ymin)

    def largura(self, x):         # x guardado (escalado) -> fração 0..1 da largura
        return (x / self.sx - self.xmin) / max(1, self.xmax - self.xmin)

    def velocidade(self):
        """Altura por segundo (para baixo) nos últimos ~60 ms do dedo; 0 se ele parou antes de soltar."""
        r = [(t, y) for t, y in self.rastro if self.t - t <= 0.06]
        if len(r) < 2 or self.t - r[-1][0] > 0.05:
            return 0.0
        (t0, y0), (t1, y1) = r[0], r[-1]
        return (y1 - y0) / max(0.008, t1 - t0)

    def soltar(self, parou=False):
        """Fim do gesto: avisa a peça com a velocidade do dedo (0 se outro dedo encostou)."""
        if not self.puxou:
            return
        v = 0.0 if parou else self.velocidade()
        if self.zona == "dock":
            DOCK.mandar("toqueFim", -v * 10000)
        elif self.zona in PAINEIS:
            PAINEIS[self.zona].mandar("puxarFim", v * 10000, "%.4f,%.4f" % self.ini)

    def um_dedo(self):
        # a altura decide quase tudo: o X pode nem chegar (o kernel não repete um valor igual ao do toque
        # anterior; ultima[] guarda o último de cada slot)
        n = len(self.pontos)
        if n == 0:
            self.soltar()
            self.zona = None; self.novo = False; self.rastro = []; self.puxou = False
            return
        if n > 1:                 # outro dedo: não é gesto de um dedo (solta o que estava puxando)
            if self.zona not in (None, "-"):
                self.soltar(parou=True)
                self.zona = "-"   # só recomeça quando todos soltarem
            return
        xx, yy = next(iter(self.pontos.values()))
        if yy is None:            # o dedo novo fica pendente até a altura chegar
            return
        y = self.altura(yy)
        x = self.largura(xx) if xx is not None else None
        if self.novo and self.zona is None:
            self.novo = False
            if y >= BORDA:
                self.zona = "dock"
            elif y <= TOPO:
                self.zona = "central" if x is not None and x >= DIREITA else "notificacoes"
            else:
                self.zona = "meio"
                DOCK.mandar("toqueFora", y * 10000)
            self.ini = (x if x is not None else 0.5, y); self.rastro = [(self.t, y)]
            return
        if self.zona in (None, "-") or (self.rastro and self.rastro[-1][1] == y):
            return
        self.rastro = self.rastro[-12:] + [(self.t, y)]
        d = y - self.ini[1]       # quanto desceu (negativo: subiu)
        if self.zona == "dock":
            if self.puxou or -d > 0.003:      # depois de começar, segue o dedo até voltando
                self.puxou = True
                DOCK.mandar("toque", max(0.0, -d) * 10000)
        elif self.zona in ("central", "notificacoes"):
            if self.puxou or d > 0.006:
                self.puxou = True
                PAINEIS[self.zona].mandar("puxar", max(0.0, d) * 10000, "%.4f,%.4f" % self.ini)
        elif self.zona == "meio":
            if not self.puxou:    # só um deslize claramente para baixo; para o lado ou para cima, desiste
                dx = abs(x - self.ini[0]) if x is not None else 0.0
                if d > 0.02 and dx < 0.6 * d:
                    self.puxou = True
                elif d < -0.02 or dx > 0.03:
                    self.zona = "-"
                    return
            if self.puxou:
                PAINEIS["meio"].mandar("puxar", max(0.0, d) * 10000, "%.4f,%.4f" % self.ini)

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
