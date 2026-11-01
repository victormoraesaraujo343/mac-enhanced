#!/usr/bin/env python3
"""Lê um log com linhas "quadro <ms>" (opção --perf da Central/Dock) e resume a fluidez.
60 Hz = 16,7 ms por quadro; acima de ~20 ms é um quadro perdido (engasgo visível)."""
import re
import statistics
import sys

v = [float(m) for m in re.findall(r"quadro ([\d.]+)", open(sys.argv[1]).read())]
v = [x for x in v if x < 200]   # pausas entre animações (nada mudando na tela) não contam
if not v:
    sys.exit("nenhum quadro registrado")
v.sort()
perdidos = sum(x > 20 for x in v)
print(f"{len(v)} quadros, média {statistics.mean(v):.1f} ms, p95 {v[int(len(v) * .95)]:.1f}, "
      f"máx {v[-1]:.1f}, perdidos {perdidos} ({100 * perdidos / len(v):.0f}%)")
