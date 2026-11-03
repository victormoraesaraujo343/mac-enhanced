#!/usr/bin/env python3
"""Leituras do sistema para a página Sistema da ilha (como o monitor do Vorssaint), em JSON.
Contadores acumulados (CPU, rede) — a ilha calcula a taxa entre duas leituras."""
import glob
import json
import os
import socket


def ler(c, padrao=""):
    try:
        return open(c).read().strip()
    except OSError:
        return padrao


cpu = [int(x) for x in ler("/proc/stat").splitlines()[0].split()[1:]]
mem = {l.split(":")[0]: int(l.split()[1]) for l in ler("/proc/meminfo").splitlines() if l.split()[1:2]}
temps = []
for z in glob.glob("/sys/class/thermal/thermal_zone*"):
    t = ler(z + "/temp")
    if t.lstrip("-").isdigit() and ler(z + "/type") not in ("acpitz",):
        temps.append(int(t) / 1000)
bat = "/sys/class/power_supply/BAT0/"
# energy_* (Wh) ou charge_* (Ah), conforme o firmware; o Chromebook usa charge_*
cheia = ler(bat + "energy_full") or ler(bat + "charge_full") or "0"
projeto = ler(bat + "energy_full_design") or ler(bat + "charge_full_design") or "0"
potencia = int(ler(bat + "power_now") or 0) / 1e6 or int(ler(bat + "current_now") or 0) * int(ler(bat + "voltage_now") or 0) / 1e12
rx = tx = 0
iface = ""
for l in ler("/proc/net/dev").splitlines()[2:]:
    nome, dados = l.split(":", 1)
    nome = nome.strip()
    if nome == "lo" or nome.startswith(("docker", "veth", "virbr", "tailscale")):
        continue
    d = dados.split()
    if int(d[0]) + int(d[8]) > rx + tx:
        rx, tx, iface = int(d[0]), int(d[8]), nome
ip = ""
try:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.connect(("10.255.255.255", 1)); ip = s.getsockname()[0]; s.close()
except OSError:
    pass
disco = os.statvfs("/")
print(json.dumps({
    "tem_bateria": os.path.exists(bat),
    "cabo": iface.startswith(("en", "eth")),
    "disco_total": disco.f_blocks * disco.f_frsize, "disco_livre": disco.f_bavail * disco.f_frsize,
    "cpu_total": sum(cpu), "cpu_ocioso": cpu[3] + cpu[4],
    "mem_total": mem.get("MemTotal", 0) * 1024, "mem_livre": mem.get("MemAvailable", 0) * 1024,
    "temp": round(max(temps)) if temps else None,
    "bat_saude": round(int(cheia) * 100 / int(projeto)) if int(projeto or 0) else None,
    "bat_ciclos": int(ler(bat + "cycle_count", "0") or 0), "potencia": round(potencia, 1),
    "rx": rx, "tx": tx, "iface": iface, "ip": ip, "carga": os.getloadavg()[0]}))
