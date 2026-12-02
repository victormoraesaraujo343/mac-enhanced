#!/usr/bin/env python3
"""Equalizador ao vivo da ilha (Vorssaint "live equalizer"): lê o som que está TOCANDO (o monitor
da saída padrão, nada é gravado nem sai do computador), separa 7 faixas com filtros simples e
manda os níveis (0..1) para a ilha 25 vezes por segundo pelo DBus (org.redrix.Ilha).
Roda como serviço só enquanto há música (a ilha liga e desliga)."""
import array
import math
import subprocess

import dbus

TAXA, PASSO = 8000, 320                        # 8 kHz, 40 ms → 25 quadros/s
CORTES = [90, 200, 400, 800, 1500, 2600]        # 7 faixas: abaixo, entre e acima dos cortes
alfas = [1 - math.exp(-2 * math.pi * f / TAXA) for f in CORTES]
filtros = [0.0] * len(CORTES)
pico = [1e-3] * 7                               # ganho automático por faixa
ilha = dbus.Interface(dbus.SessionBus().get_object("org.redrix.Ilha", "/Hud"), "org.redrix.Hud")
proc = subprocess.Popen(["parec", "--device=@DEFAULT_MONITOR@", "--format=s16le", f"--rate={TAXA}", "--channels=1",
                         "--latency-msec=40",
                         # o KDE ignora capturas com este id; sem ele, avisa "microfone em uso" a cada música
                         "--property=application.id=org.PulseAudio.pavucontrol"], stdout=subprocess.PIPE)
while True:
    bruto = proc.stdout.read(PASSO * 2)
    if not bruto:
        break
    amostras = array.array("h", bruto)
    energia = [0.0] * 7
    for x in amostras:
        v = x / 32768.0
        anterior = 0.0
        for i, a in enumerate(alfas):                # cascata de passa-baixas: faixa = diferença
            filtros[i] += a * (v - filtros[i])
            b = filtros[i] - anterior
            energia[i] += b * b
            anterior = filtros[i]
        r = v - anterior
        energia[6] += r * r
    niveis = []
    for i in range(7):
        rms = math.sqrt(energia[i] / len(amostras))
        pico[i] = max(rms, pico[i] * 0.995)        # o pico decai devagar (adapta ao volume)
        niveis.append(min(1.0, (rms / pico[i]) ** 0.7) if pico[i] > 2e-4 else 0.0)
    try:
        ilha.mostrar("eq", 0, ",".join(f"{n:.2f}" for n in niveis))
    except dbus.DBusException:
        pass
