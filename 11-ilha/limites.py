#!/usr/bin/env python3
"""Limites de uso do Claude (sessão de 5 h e semana), como a página de agentes do Vorssaint:
pergunta ao próprio Claude Code pelo protocolo de controle (`get_usage`, o mesmo do /usage).
Nenhuma mensagem é enviada a modelo, nenhuma ferramenta/MCP/hook roda e o login é do Claude Code.
Imprime JSON: {"ok": true, "janelas": [{"id","nome","uso","reinicia"}]} ou {"ok": false, "erro": ...}"""
import json
import os
import select
import shutil
import subprocess
import sys
import time

NOMES = {"five_hour": "Sessão (5 h)", "seven_day": "Semana", "seven_day_opus": "Semana · Opus", "seven_day_sonnet": "Semana · Sonnet"}
cli = shutil.which("claude") or os.path.expanduser("~/.local/bin/claude")
if not os.path.exists(cli):
    print(json.dumps({"ok": False, "erro": "sem Claude Code"})); sys.exit()
amb = {k: v for k, v in os.environ.items() if not (k.startswith("CLAUDE") or k.startswith("ANTHROPIC_"))}
amb["DISABLE_AUTOUPDATER"] = "1"
args = [cli, "--print", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
        "--no-session-persistence", "--tools", "", "--strict-mcp-config", "--mcp-config", '{"mcpServers":{}}',
        "--setting-sources", "", "--settings", '{"disableAllHooks":true}']
p = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=amb, text=True, bufsize=1)


def pedir(ident, req, prazo=25):
    p.stdin.write(json.dumps({"type": "control_request", "request_id": ident, "request": req}) + "\n"); p.stdin.flush()
    fim = time.time() + prazo
    while time.time() < fim:
        if not select.select([p.stdout], [], [], fim - time.time())[0]:
            break
        linha = p.stdout.readline()
        if not linha:
            break
        try:
            m = json.loads(linha)
        except ValueError:
            continue
        r = m.get("response", {})
        if m.get("type") == "control_response" and r.get("request_id") == ident:
            return r
    return None


saida = {"ok": False, "erro": "sem resposta"}
try:
    if pedir("initialize", {"subtype": "initialize"}):
        r = pedir("usage", {"subtype": "get_usage", "skip_behaviors": True})
        if r and r.get("subtype") == "success":
            res = r.get("response", {})
            if res.get("rate_limits_available"):
                jan = []
                for k, nome in NOMES.items():
                    w = (res.get("rate_limits") or {}).get(k)
                    if isinstance(w, dict) and w.get("utilization") is not None:
                        jan.append({"id": k, "nome": nome, "uso": round(float(w["utilization"])), "reinicia": w.get("resets_at")})
                saida = {"ok": True, "janelas": jan}
            else:
                saida = {"ok": False, "erro": "limites indisponíveis (conta sem plano ou sem login)"}
        elif r:
            saida = {"ok": False, "erro": r.get("error") or "Claude Code antigo"}
finally:
    p.kill()
print(json.dumps(saida, ensure_ascii=False))
