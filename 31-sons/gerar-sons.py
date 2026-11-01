#!/usr/bin/env python3
"""Sons do sistema do Redrix, sintetizados aqui (nada copiado da Apple), no espírito dos do Mac:
- desktop-login: acorde de Fá♯ maior largo e macio (o "chime" de início);
- message-new-instant / dialog-information / bell: um "ping" de vidro curto;
- audio-volume-change: um "pop" seco, como o retorno de volume do Mac;
- complete / trash-empty: um toque duplo descendente, leve.
Gera WAV e converte para .oga (Vorbis) com ffmpeg. Uso: gerar-sons.py <pasta de saída>"""
import math
import os
import struct
import subprocess
import sys
import wave

TAXA = 48000


def nota(f, dur, amp=1.0, ataque=0.005, queda=4.0, parciais=((1, 1.0),), inicio=0.0):
    n = int(TAXA * (inicio + dur))
    s = [0.0] * n
    for i in range(int(TAXA * inicio), n):
        t = i / TAXA - inicio
        env = min(1.0, t / ataque) * math.exp(-queda * t)
        v = sum(a * math.sin(2 * math.pi * f * k * t) for k, a in parciais)
        s[i] = amp * env * v
    return s


def mistura(*sons):
    n = max(len(x) for x in sons)
    out = [0.0] * n
    for x in sons:
        for i, v in enumerate(x):
            out[i] += v
    pico = max(1e-9, max(abs(v) for v in out))
    return [v / pico * 0.8 for v in out]


def gravar(nome, amostras, pasta):
    wav = os.path.join(pasta, nome + ".wav")
    with wave.open(wav, "w") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(TAXA)
        w.writeframes(b"".join(struct.pack("<hh", int(v * 32767), int(v * 32767)) for v in amostras))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(pasta, nome + ".oga")], check=True)
    os.remove(wav)


def main():
    pasta = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(pasta, exist_ok=True)
    sino = ((1, 1.0), (2, 0.35), (3, 0.12), (4.2, 0.05))     # parciais de um sino suave
    # Fá♯ maior aberto (F#2, C#3, F#3, A#3, C#4, F#4), cada nota entrando 8 ms depois da anterior
    acorde = [92.5, 138.59, 185.0, 233.08, 277.18, 369.99]
    gravar("desktop-login", mistura(*[nota(f, 3.6, 1.0 / (1 + i * 0.25), ataque=0.03, queda=1.1,
                                          parciais=sino, inicio=i * 0.008) for i, f in enumerate(acorde)]), pasta)
    vidro = mistura(nota(1567.98, 0.7, 1.0, queda=7, parciais=((1, 1.0), (2.76, 0.25))),
                    nota(2093.0, 0.5, 0.45, queda=9, parciais=((1, 1.0),), inicio=0.04))
    for nome in ("message-new-instant", "dialog-information", "bell", "bell-window-system"):
        gravar(nome, vidro, pasta)
    gravar("audio-volume-change", mistura(nota(880, 0.07, 1.0, ataque=0.001, queda=60, parciais=((1, 1.0), (2, 0.2)))), pasta)
    gravar("complete", mistura(nota(1318.5, 0.35, 1.0, queda=10, parciais=sino),
                               nota(987.77, 0.45, 0.9, queda=8, parciais=sino, inicio=0.09)), pasta)
    gravar("trash-empty", mistura(nota(659.25, 0.3, 1.0, queda=12, parciais=sino),
                                  nota(493.88, 0.4, 0.8, queda=9, parciais=sino, inicio=0.08)), pasta)


main()
