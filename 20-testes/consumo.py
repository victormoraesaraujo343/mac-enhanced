#!/usr/bin/env python3
"""Consumo do macOS Enhanced (#47): memória real (PSS), CPU e GPU de cada peça residente num intervalo,
com o Plasma e o KWin como referência (a barra de cima roda dentro do plasmashell; vidro e cantos, no KWin).
  python3 consumo.py [segundos=60] [--json arquivo]
PSS divide as bibliotecas compartilhadas entre quem as usa (a soma não conta o Qt duas vezes).
GPU: tempo do motor gráfico por processo (fdinfo do amdgpu/i915/xe); sem isso, aparece "-"."""
import json, os, re, subprocess, sys, time

AQUI = os.path.dirname(os.path.abspath(__file__))
UNIDADES = os.path.join(AQUI, "..", "gerenciar", "unidades.conf")
REFERENCIA = {"plasma-plasmashell": "Plasma (com a barra de cima)", "plasma-kwin_wayland": "KWin (com vidro e cantos)"}


def unidades_do_tema():
    r = []
    for linha in open(UNIDADES):
        if linha.strip() and not linha.startswith("#"):
            c = linha.split(None, 3)
            r.append((c[0], c[3].strip() if len(c) > 3 else c[0]))
    return r


def pids(unidade):
    cg = subprocess.run(["systemctl", "--user", "show", "-p", "ControlGroup", "--value", unidade + ".service"],
                        capture_output=True, text=True).stdout.strip()
    try:
        return [int(p) for p in open(f"/sys/fs/cgroup{cg}/cgroup.procs").read().split()] if cg else []
    except OSError:
        return []


def pss_kb(pid):
    try:
        return int(re.search(r"^Pss:\s+(\d+)", open(f"/proc/{pid}/smaps_rollup").read(), re.M).group(1))
    except (OSError, AttributeError):
        return 0


def cpu_ticks(pid):
    try:
        c = open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()
        return int(c[11]) + int(c[12])
    except (OSError, IndexError):
        return 0


def gpu_ns(pid):
    """soma do tempo de motor gráfico dos clientes DRM do processo (cada cliente conta uma vez)"""
    total, vistos = 0, set()
    try:
        fds = os.listdir(f"/proc/{pid}/fdinfo")
    except OSError:
        return None
    achou = False
    for fd in fds:
        try:
            t = open(f"/proc/{pid}/fdinfo/{fd}").read()
        except OSError:
            continue
        cid = re.search(r"^drm-client-id:\s+(\d+)", t, re.M)
        if not cid or cid.group(1) in vistos:
            continue
        vistos.add(cid.group(1)); achou = True
        total += sum(int(n) for n in re.findall(r"^drm-engine-(?:gfx|render|compute)\S*:\s+(\d+) ns", t, re.M))
    return total if achou else None


def amostra(grupos):
    return {nome: ({p: cpu_ticks(p) for p in ps}, {p: gpu_ns(p) for p in ps}) for nome, ps in grupos.items()}


def main():
    seg = float(sys.argv[1]) if len(sys.argv) > 1 and not sys.argv[1].startswith("-") else 60
    saida = sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else None
    rotulos, grupos = {}, {}
    for u, desc in list(unidades_do_tema()) + list(REFERENCIA.items()):
        ps = pids(u)
        if ps:
            grupos[u], rotulos[u] = ps, desc
    hz = os.sysconf("SC_CLK_TCK")
    a = amostra(grupos); t0 = time.monotonic()
    time.sleep(seg)
    b = amostra(grupos); dt = time.monotonic() - t0
    linhas = []
    for u, ps in grupos.items():
        cpu = sum(b[u][0].get(p, 0) - a[u][0].get(p, 0) for p in ps) / hz / dt * 100
        g = [(b[u][1].get(p), a[u][1].get(p)) for p in ps]
        gpu = sum(x - y for x, y in g if x is not None and y is not None) / 1e9 / dt * 100 if any(x is not None for x, _ in g) else None
        linhas.append({"unidade": u, "nome": rotulos[u], "tema": u not in REFERENCIA, "processos": len(ps),
                       "pss_mb": round(sum(pss_kb(p) for p in ps) / 1024, 1), "cpu": round(cpu, 2),
                       "gpu": None if gpu is None else round(gpu, 2)})
    linhas.sort(key=lambda l: (not l["tema"], -l["pss_mb"]))
    print(f"intervalo {dt:.0f} s   (CPU em % de um núcleo; GPU em % do motor gráfico)")
    print(f"{'peça':44} {'proc':>4} {'memória':>9} {'CPU':>7} {'GPU':>7}")
    tot = {"pss_mb": 0, "cpu": 0, "gpu": 0}
    for l in linhas:
        if not l["tema"] and tot.get("_linha") is None:
            print(f"{'TOTAL DO TEMA':44} {'':>4} {tot['pss_mb']:7.0f}MB {tot['cpu']:6.2f}% {tot['gpu']:6.2f}%"); tot["_linha"] = 1
            print("referência:")
        gpu = "-" if l["gpu"] is None else f"{l['gpu']:.2f}%"
        print(f"{l['nome'][:44]:44} {l['processos']:>4} {l['pss_mb']:7.1f}MB {l['cpu']:6.2f}% {gpu:>7}")
        if l["tema"]:
            tot["pss_mb"] += l["pss_mb"]; tot["cpu"] += l["cpu"]; tot["gpu"] += l["gpu"] or 0
    if saida:
        json.dump({"segundos": dt, "pecas": linhas}, open(saida, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
