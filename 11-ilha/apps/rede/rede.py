#!/usr/bin/env python3
"""Rede para o app Rede da ilha, em JSON: Wi-Fi (nome, sinal) e Tailscale (este aparelho e os
outros, ligado/desligado). A velocidade vem do sistema.py da ilha.
Uso: rede.py           -> estado
     rede.py ping <ip> -> latência pelo Tailscale (ms), ou -1"""
import json
import re
import subprocess
import sys


def rodar(*cmd, tempo=4):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=tempo).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


if len(sys.argv) > 2 and sys.argv[1] == "ping":
    m = re.search(r"in ([\d.]+)ms", rodar("tailscale", "ping", "-c", "1", "--timeout", "3s", sys.argv[2], tempo=5))
    print(json.dumps({"ip": sys.argv[2], "ms": round(float(m.group(1))) if m else -1}))
    sys.exit()

wifi = {}
for l in rodar("nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL", "dev", "wifi").splitlines():
    p = l.rsplit(":", 2)
    if len(p) == 3 and p[0] in ("sim", "yes"):
        wifi = {"nome": p[1].replace("\\:", ":"), "sinal": int(p[2] or 0)}
ts = {"ligado": False, "eu": "", "aparelhos": []}
try:
    d = json.loads(rodar("tailscale", "status", "--json") or "{}")
    ts["ligado"] = d.get("BackendState") == "Running"
    ts["eu"] = (d.get("Self") or {}).get("HostName", "")
    for p in (d.get("Peer") or {}).values():
        nome = (p.get("DNSName") or "").split(".")[0] or p.get("HostName", "")
        ts["aparelhos"].append({"nome": nome, "so": p.get("OS", ""), "online": bool(p.get("Online")),
                                "ip": (p.get("TailscaleIPs") or [""])[0]})
    ts["aparelhos"].sort(key=lambda a: (not a["online"], a["nome"]))
except ValueError:
    pass
cabo = any(l.startswith("ethernet:connected") for l in rodar("nmcli", "-t", "-f", "TYPE,STATE", "dev").splitlines())
print(json.dumps({"wifi": wifi, "cabo": cabo, "tailscale": ts}, ensure_ascii=False))
