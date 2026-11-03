#!/usr/bin/env python3
"""Tela touch virtual para os testes (uinput, roda como root só durante o teste).
O KWin vê um touchscreen de verdade (INPUT_PROP_DIRECT) e mapeia na tela inteira.
Lê comandos de um FIFO (um por linha), em px lógicos da tela (1556×1037):
  toque X Y                  toque rápido
  segurar X Y MS             toque longo
  arrastar X1 Y1 X2 Y2 MS    arrastar com um dedo
  pinca X Y D1 D2 MS         dois dedos afastando/aproximando (D = distância entre eles)
  varrer N X Y DX DY MS      N dedos (1–5, lado a lado a 60 px) deslizando juntos DX,DY
  pinca4 X Y D1 D2 MS        4 dedos em círculo de diâmetro D1 → D2 (pinça/abrir com a mão)
  tp_varrer N DX DY MS       touchpad virtual (100×66 mm): N dedos deslizando DX,DY mm
  tp_pinca4 D1 D2 MS         touchpad virtual: 4 dedos de D1 a D2 mm de diâmetro
  deslizar DX DY MS          mouse virtual: move DX,DY em MS ms, um passo a cada 8 ms (125 Hz),
                             movimento contínuo de verdade para medir a fluidez (o ydotool cria
                             um processo por movimento e não passa de ~30 Hz)
  roda N [h]                 mouse virtual: N passos da roda (positivo = para cima / para a
                             esquerda com h), um a cada 60 ms, com o valor de alta resolução (120)
"""
import os
import sys
import time

from evdev import AbsInfo, UInput, ecodes as e

# tamanho lógico da tela: mouse.sh informa; sem ele, o do notebook
LARG, ALT, MAX = int(os.environ.get("TELA_L", 1556)), int(os.environ.get("TELA_A", 1037)), 10000
FIFO = sys.argv[1] if len(sys.argv) > 1 else "/tmp/dedo.fifo"
DONO = int(sys.argv[2]) if len(sys.argv) > 2 else 1000

cap = {
    e.EV_KEY: [e.BTN_TOUCH, e.BTN_TOOL_FINGER, e.BTN_TOOL_DOUBLETAP, e.BTN_TOOL_TRIPLETAP, e.BTN_TOOL_QUADTAP, e.BTN_TOOL_QUINTTAP],
    e.EV_ABS: [
        (e.ABS_X, AbsInfo(0, 0, MAX, 0, 0, 40)), (e.ABS_Y, AbsInfo(0, 0, MAX, 0, 0, 40)),
        (e.ABS_MT_SLOT, AbsInfo(0, 0, 9, 0, 0, 0)), (e.ABS_MT_TRACKING_ID, AbsInfo(0, 0, 65535, 0, 0, 0)),
        (e.ABS_MT_POSITION_X, AbsInfo(0, 0, MAX, 0, 0, 40)), (e.ABS_MT_POSITION_Y, AbsInfo(0, 0, MAX, 0, 0, 40)),
    ],
}
# id próprio: o padrão 0001:0001 é o do teclado interno, e o keyd capturaria o aparelho
ui = UInput(cap, name="redrix dedo de teste", vendor=0x7272, product=0x0001, input_props=[e.INPUT_PROP_DIRECT])
ident = 100
# touchpad virtual: o libinput exige resolução (unidades por mm) e as propriedades de touchpad
RES = 12
tp = UInput({
    e.EV_KEY: [e.BTN_LEFT, e.BTN_TOUCH, e.BTN_TOOL_FINGER, e.BTN_TOOL_DOUBLETAP, e.BTN_TOOL_TRIPLETAP,
               e.BTN_TOOL_QUADTAP, e.BTN_TOOL_QUINTTAP],
    e.EV_ABS: [(e.ABS_X, AbsInfo(0, 0, 1200, 0, 0, RES)), (e.ABS_Y, AbsInfo(0, 0, 800, 0, 0, RES)),
               (e.ABS_MT_SLOT, AbsInfo(0, 0, 4, 0, 0, 0)), (e.ABS_MT_TRACKING_ID, AbsInfo(0, 0, 65535, 0, 0, 0)),
               (e.ABS_MT_POSITION_X, AbsInfo(0, 0, 1200, 0, 0, RES)), (e.ABS_MT_POSITION_Y, AbsInfo(0, 0, 800, 0, 0, RES))]},
    name="redrix touchpad de teste", vendor=0x7272, product=0x0003,
    input_props=[e.INPUT_PROP_POINTER, e.INPUT_PROP_BUTTONPAD])
tp_id = 5000


def tp_quadro(pts, n=None, novos=False):
    """pts: [(slot, x_mm, y_mm)] ou [(slot, None)]"""
    global tp_id
    for p in pts:
        tp.write(e.EV_ABS, e.ABS_MT_SLOT, p[0])
        if p[1] is None:
            tp.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, -1); continue
        if novos:
            tp_id += 1; tp.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, tp_id)
        tp.write(e.EV_ABS, e.ABS_MT_POSITION_X, int(p[1] * RES)); tp.write(e.EV_ABS, e.ABS_MT_POSITION_Y, int(p[2] * RES))
        if p[0] == 0:
            tp.write(e.EV_ABS, e.ABS_X, int(p[1] * RES)); tp.write(e.EV_ABS, e.ABS_Y, int(p[2] * RES))
    if n is not None:
        tp.write(e.EV_KEY, e.BTN_TOUCH, 1 if n else 0)
        for k, cod in enumerate([e.BTN_TOOL_FINGER, e.BTN_TOOL_DOUBLETAP, e.BTN_TOOL_TRIPLETAP, e.BTN_TOOL_QUADTAP, e.BTN_TOOL_QUINTTAP], 1):
            tp.write(e.EV_KEY, cod, 1 if n == k else 0)
    tp.syn()


mouse = UInput({e.EV_REL: [e.REL_X, e.REL_Y, e.REL_WHEEL, e.REL_HWHEEL, e.REL_WHEEL_HI_RES, e.REL_HWHEEL_HI_RES], e.EV_KEY: [e.BTN_LEFT, e.BTN_RIGHT]},
               name="redrix mouse de teste", vendor=0x7272, product=0x0002)


def px(x, y):
    return int(float(x) * MAX / LARG), int(float(y) * MAX / ALT)


def dedos(pontos, n=None):
    """n vai até 5: BTN_TOOL_* do número de dedos"""
    """pontos: (slot, x, y) move/encosta, (slot, None) levanta; n = dedos na tela depois do quadro.
    Tudo num quadro só (um SYN), como um touchscreen de verdade manda."""
    global ident
    for p in pontos:
        ui.write(e.EV_ABS, e.ABS_MT_SLOT, p[0])
        if p[1] is None:
            ui.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, -1)
            continue
        if len(p) > 3:   # encostando agora
            ident += 1
            ui.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, ident)
        x, y = px(p[1], p[2])
        ui.write(e.EV_ABS, e.ABS_MT_POSITION_X, x)
        ui.write(e.EV_ABS, e.ABS_MT_POSITION_Y, y)
        if p[0] == 0:
            ui.write(e.EV_ABS, e.ABS_X, x)
            ui.write(e.EV_ABS, e.ABS_Y, y)
    if n is not None:
        ui.write(e.EV_KEY, e.BTN_TOUCH, 1 if n else 0)
        ui.write(e.EV_KEY, e.BTN_TOOL_FINGER, 1 if n == 1 else 0)
        ui.write(e.EV_KEY, e.BTN_TOOL_DOUBLETAP, 1 if n == 2 else 0)
        ui.write(e.EV_KEY, e.BTN_TOOL_TRIPLETAP, 1 if n == 3 else 0)
        ui.write(e.EV_KEY, e.BTN_TOOL_QUADTAP, 1 if n == 4 else 0)
        ui.write(e.EV_KEY, e.BTN_TOOL_QUINTTAP, 1 if n >= 5 else 0)
    ui.syn()


def passos(ms):
    n = max(2, int(float(ms) / 12))
    return n, float(ms) / 1000 / n


def executar(c):
    if c[0] == "toque":
        dedos([(0, c[1], c[2], "novo")], 1); time.sleep(0.06)
        dedos([(0, None)], 0)
    elif c[0] == "segurar":
        dedos([(0, c[1], c[2], "novo")], 1); time.sleep(float(c[3]) / 1000)
        dedos([(0, None)], 0)
    elif c[0] == "arrastar":
        x1, y1, x2, y2 = map(float, c[1:5]); n, dt = passos(c[5])
        dedos([(0, x1, y1, "novo")], 1)
        for i in range(1, n + 1):
            time.sleep(dt); dedos([(0, x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n)])
        time.sleep(0.03); dedos([(0, None)], 0)
    elif c[0] == "varrer":
        n = int(c[1]); x, y, dx, dy = map(float, c[2:6]); k, dt = passos(c[6])
        base = [(i, x + (i - (n - 1) / 2) * 60, y) for i in range(n)]
        dedos([(i, bx, by, "novo") for i, bx, by in base], n)
        for j in range(1, k + 1):
            time.sleep(dt); dedos([(i, bx + dx * j / k, by + dy * j / k) for i, bx, by in base])
        time.sleep(0.03); dedos([(i, None) for i in range(n)], 0)
    elif c[0] == "pinca4":
        import math
        x, y, d1, d2 = map(float, c[1:5]); k, dt = passos(c[5])
        ang = [math.pi / 4 + i * math.pi / 2 for i in range(4)]
        pos = lambda d: [(i, x + math.cos(a) * d / 2, y + math.sin(a) * d / 2) for i, a in enumerate(ang)]
        dedos([p + ("novo",) for p in pos(d1)], 4)
        for j in range(1, k + 1):
            time.sleep(dt); dedos(pos(d1 + (d2 - d1) * j / k))
        time.sleep(0.03); dedos([(i, None) for i in range(4)], 0)
    elif c[0] == "tp_varrer":
        n = int(c[1]); dx, dy = float(c[2]), float(c[3]); k, dt = passos(c[4])
        base = [(i, 50 + (i - (n - 1) / 2) * 14, 33) for i in range(n)]
        tp_quadro(base, n, novos=True)
        for j in range(1, k + 1):
            time.sleep(dt); tp_quadro([(i, bx + dx * j / k, by + dy * j / k) for i, bx, by in base])
        time.sleep(0.03); tp_quadro([(i, None) for i in range(n)], 0)
    elif c[0] == "tp_pinca4":
        import math
        d1, d2 = float(c[1]), float(c[2]); k, dt = passos(c[3])
        ang = [math.pi / 4 + i * math.pi / 2 for i in range(4)]
        pos = lambda d: [(i, 50 + math.cos(a) * d / 2, 33 + math.sin(a) * d / 2) for i, a in enumerate(ang)]
        tp_quadro(pos(d1), 4, novos=True)
        for j in range(1, k + 1):
            time.sleep(dt); tp_quadro(pos(d1 + (d2 - d1) * j / k))
        time.sleep(0.03); tp_quadro([(i, None) for i in range(4)], 0)
    elif c[0] == "deslizar":
        dx, dy, ms = float(c[1]), float(c[2]), float(c[3])
        n = max(1, int(ms / 8)); ax = ay = 0.0
        for i in range(1, n + 1):
            tx, ty = dx * i / n, dy * i / n
            mx, my = int(round(tx - ax)), int(round(ty - ay)); ax += mx; ay += my
            if mx: mouse.write(e.EV_REL, e.REL_X, mx)
            if my: mouse.write(e.EV_REL, e.REL_Y, my)
            mouse.syn(); time.sleep(0.008)
    elif c[0] == "roda":
        n = int(c[1]); h = len(c) > 2 and c[2] == "h"
        lo, hi = (e.REL_HWHEEL, e.REL_HWHEEL_HI_RES) if h else (e.REL_WHEEL, e.REL_WHEEL_HI_RES)
        s = 1 if n > 0 else -1
        if h: s = -s   # REL_HWHEEL positivo é para a direita
        for _ in range(abs(n)):
            mouse.write(e.EV_REL, lo, s); mouse.write(e.EV_REL, hi, 120 * s); mouse.syn(); time.sleep(0.06)
    elif c[0] == "pinca":
        x, y, d1, d2 = map(float, c[1:5]); n, dt = passos(c[5])
        dedos([(0, x - d1 / 2, y, "novo"), (1, x + d1 / 2, y, "novo")], 2)
        for i in range(1, n + 1):
            d = d1 + (d2 - d1) * i / n
            time.sleep(dt); dedos([(0, x - d / 2, y), (1, x + d / 2, y)])
        dedos([(0, None), (1, None)], 0)


if os.path.exists(FIFO):
    os.remove(FIFO)
os.mkfifo(FIFO, 0o600)
os.chown(FIFO, DONO, DONO)
while True:
    with open(FIFO) as f:
        for linha in f:
            c = linha.split()
            if c and c[0] == "sair":
                ui.close(); mouse.close(); tp.close(); os.remove(FIFO); sys.exit(0)
            if c:
                print("cmd", c, flush=True)
                executar(c)
