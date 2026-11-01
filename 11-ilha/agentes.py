#!/usr/bin/env python3
"""Resumo do Claude Code e do Codex para a Ilha, lido só dos registros locais.

Imprime um JSON numa linha:
  claude: projeto e estado da sessão mais recente, tokens de saída de hoje
  codex:  projeto e estado da sessão mais recente, limites (5 h e semanal) com horário do reset

Não fala com nenhum servidor: o Codex grava os limites no próprio log; do Claude, sem a CLI
logada, dá para saber a atividade e o consumo, não os limites do plano.
"""
import glob
import json
import os
import time
from datetime import datetime, timezone

CASA = os.path.expanduser("~")
ATIVO_SEG = 45          # gravou no log há menos disso = trabalhando
HOJE = datetime.now().astimezone().date()


def mais_recente(padrao):
    arquivos = glob.glob(padrao, recursive=True)
    return max(arquivos, key=os.path.getmtime) if arquivos else None


def ultimas_linhas(caminho, limite=400_000):
    """Lê só o fim do arquivo (os logs passam de dezenas de MB)."""
    with open(caminho, "rb") as f:
        f.seek(0, os.SEEK_END)
        tam = f.tell()
        f.seek(max(0, tam - limite))
        bruto = f.read()
    linhas = bruto.split(b"\n")
    if tam > limite:
        linhas = linhas[1:]  # a primeira provavelmente veio cortada
    for l in reversed(linhas):
        if l.strip():
            try:
                yield json.loads(l)
            except ValueError:
                continue


def nome_projeto(cwd):
    return os.path.basename(cwd.rstrip("/")) if cwd else ""


def estado(caminho):
    idade = time.time() - os.path.getmtime(caminho)
    return ("trabalhando" if idade < ATIVO_SEG else "parado"), int(idade)


def claude():
    raiz = os.path.join(CASA, ".claude", "projects")
    atual = mais_recente(os.path.join(raiz, "*", "*.jsonl"))
    if not atual:
        return None
    est, idade = estado(atual)
    projeto = ""
    for d in ultimas_linhas(atual, 200_000):
        if d.get("cwd"):
            projeto = nome_projeto(d["cwd"])
            break
    # tokens de saída de hoje, em todos os logs mexidos hoje
    saida = 0
    meia_noite = datetime.combine(HOJE, datetime.min.time()).timestamp()
    for arq in glob.glob(os.path.join(raiz, "*", "*.jsonl")):
        if os.path.getmtime(arq) < meia_noite:
            continue
        for d in ultimas_linhas(arq, 4_000_000):
            ts = d.get("timestamp", "")
            if ts and datetime.fromisoformat(ts.replace("Z", "+00:00")).astimezone().date() != HOJE:
                break
            uso = (d.get("message") or {}).get("usage") if isinstance(d.get("message"), dict) else None
            if uso:
                saida += int(uso.get("output_tokens") or 0)
    return {"projeto": projeto, "estado": est, "idade": idade, "tokensHoje": saida}


def codex():
    atual = mais_recente(os.path.join(CASA, ".codex", "sessions", "**", "rollout-*.jsonl"))
    if not atual:
        return None
    est, idade = estado(atual)
    res = {"projeto": "", "estado": est, "idade": idade, "limites": []}
    with open(atual, "rb") as f:  # o cwd fica no session_meta, a primeira linha
        try:
            res["projeto"] = nome_projeto((json.loads(f.readline()).get("payload") or {}).get("cwd"))
        except ValueError:
            pass
    for d in ultimas_linhas(atual):
        p = d.get("payload") or {}
        if not res["projeto"] and p.get("cwd"):
            res["projeto"] = nome_projeto(p["cwd"])
        if not res["limites"] and p.get("type") == "token_count" and p.get("rate_limits"):
            for chave, rotulo in (("primary", "5 h"), ("secondary", "semana")):
                j = p["rate_limits"].get(chave)
                if not j:
                    continue
                reset = j.get("resets_at")
                passou = reset is not None and reset < time.time()
                res["limites"].append({
                    "rotulo": rotulo if j.get("window_minutes") in (300, 10080) else f"{j.get('window_minutes')} min",
                    "usado": 0 if passou else round(j.get("used_percent") or 0),
                    "reset": "" if passou or not reset else
                             datetime.fromtimestamp(reset, timezone.utc).astimezone().strftime("%a %H:%M"),
                })
        if res["projeto"] and res["limites"]:
            break
    return res


if __name__ == "__main__":
    print(json.dumps({"claude": claude(), "codex": codex(), "hora": int(time.time())}, ensure_ascii=False))
