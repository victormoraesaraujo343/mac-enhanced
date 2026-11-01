#!/usr/bin/env python3
"""Envio pelo LocalSend (protocolo v2, aberto) a partir da Prateleira da ilha.
Uso: localsend.py descobrir                    -> JSON com os aparelhos na rede (nome, ip, porta, tipo)
     localsend.py enviar <ip> <porta> <arq…>   -> uma linha JSON por etapa: pedindo, enviando, ok/erro
O outro aparelho precisa aceitar (o LocalSend dele pergunta). Receber continua sendo com o app LocalSend."""
import concurrent.futures
import hashlib
import ipaddress
import json
import mimetypes
import os
import socket
import ssl
import struct
import subprocess
import sys
import time
import urllib.parse
import urllib.request

PORTA, GRUPO = 53317, "224.0.0.167"
# o LocalSend usa TLS mútuo com certificados próprios: geramos um na primeira vez; a identidade
# ("fingerprint") é o SHA-256 dele, como no protocolo
PASTA = os.path.expanduser("~/.local/share/redrix/localsend")
CERT, CHAVE = os.path.join(PASTA, "cert.pem"), os.path.join(PASTA, "chave.pem")
if not os.path.exists(CERT):
    os.makedirs(PASTA, exist_ok=True)
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "3650", "-subj", "/CN=Redrix",
                    "-keyout", CHAVE, "-out", CERT], check=True, capture_output=True)
    os.chmod(CHAVE, 0o600)
CTX = ssl.create_default_context()
CTX.check_hostname = False
CTX.verify_mode = ssl.CERT_NONE      # o certificado do outro lado também é próprio, sem autoridade
CTX.load_cert_chain(CERT, CHAVE)
IMPRESSAO = hashlib.sha256(ssl.PEM_cert_to_DER_cert(open(CERT).read())).hexdigest().upper()
EU = {"alias": socket.gethostname(), "version": "2.1", "deviceModel": "Redrix", "deviceType": "laptop",
      "fingerprint": IMPRESSAO, "port": PORTA, "protocol": "https", "download": False}


def pedir(url, dados=None, tempo=3, metodo=None, cab=None):
    req = urllib.request.Request(url, data=dados, method=metodo, headers=cab or {})
    with urllib.request.urlopen(req, timeout=tempo, context=CTX if url.startswith("https") else None) as r:
        corpo = r.read()
        return json.loads(corpo) if corpo else {}


def meus_ips():
    ips = set()
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.connect(("10.255.255.255", 1)); ips.add(s.getsockname()[0]); s.close()
    except OSError:
        pass
    return ips


def descobrir():
    achados = {}
    # 1) multicast: anuncia e escuta (quem recebe responde por multicast quando não alcança nosso HTTP)
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        if hasattr(socket, "SO_REUSEPORT"):
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
        s.bind(("", PORTA))
        s.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, struct.pack("4sl", socket.inet_aton(GRUPO), socket.INADDR_ANY))
        s.settimeout(0.3)
        s.sendto(json.dumps(dict(EU, announce=True)).encode(), (GRUPO, PORTA))
        fim = time.time() + 2.0
        while time.time() < fim:
            try:
                dados, (ip, _) = s.recvfrom(65535)
                d = json.loads(dados)
                if d.get("fingerprint") != EU["fingerprint"] and ip not in meus_ips():
                    achados[ip] = {"nome": d.get("alias", ip), "ip": ip, "porta": d.get("port", PORTA),
                                   "protocolo": d.get("protocol", "https"), "tipo": d.get("deviceType", "")}
            except (socket.timeout, ValueError):
                pass
        s.close()
    except OSError:
        pass
    # 2) varredura da rede /24 (para quem não respondeu ao multicast)
    for meu in meus_ips():
        rede = ipaddress.ip_network(meu + "/24", strict=False)

        def testa(ip):
            try:
                d = pedir("https://%s:%d/api/localsend/v2/info" % (ip, PORTA), tempo=0.8)
                return str(ip), d
            except Exception:
                return None
        with concurrent.futures.ThreadPoolExecutor(64) as ex:
            for r in ex.map(testa, [h for h in rede.hosts() if str(h) != meu]):
                if r and r[0] not in achados and r[1].get("fingerprint") != EU["fingerprint"]:
                    achados[r[0]] = {"nome": r[1].get("alias", r[0]), "ip": r[0], "porta": PORTA,
                                     "protocolo": "https", "tipo": r[1].get("deviceType", "")}
    return sorted(achados.values(), key=lambda a: a["nome"].lower())


def diga(**kw):
    print(json.dumps(kw, ensure_ascii=False), flush=True)


def enviar(ip, porta, arquivos):
    base = "https://%s:%s/api/localsend/v2" % (ip, porta)
    lista = {}
    for i, a in enumerate(arquivos):
        lista["f%d" % i] = {"id": "f%d" % i, "fileName": os.path.basename(a), "size": os.path.getsize(a),
                             "fileType": mimetypes.guess_type(a)[0] or "application/octet-stream"}
    diga(etapa="pedindo")
    try:
        r = pedir(base + "/prepare-upload", json.dumps({"info": EU, "files": lista}).encode(), tempo=60,
                  metodo="POST", cab={"Content-Type": "application/json"})
    except urllib.error.HTTPError as e:
        diga(etapa="erro", motivo="recusado" if e.code in (403, 409) else "erro %d" % e.code); return
    except Exception as e:
        diga(etapa="erro", motivo=str(e)[:80]); return
    sessao, fichas = r.get("sessionId"), r.get("files", {})
    for fid, ficha in fichas.items():
        a = arquivos[int(fid[1:])]
        diga(etapa="enviando", arquivo=os.path.basename(a))
        q = urllib.parse.urlencode({"sessionId": sessao, "fileId": fid, "token": ficha})
        with open(a, "rb") as f:
            try:
                pedir(base + "/upload?" + q, f, tempo=600, metodo="POST",
                      cab={"Content-Length": str(os.path.getsize(a)), "Content-Type": "application/octet-stream"})
            except Exception as e:
                diga(etapa="erro", motivo=str(e)[:80]); return
    diga(etapa="ok", quantos=len(fichas))


if len(sys.argv) > 1 and sys.argv[1] == "descobrir":
    print(json.dumps(descobrir(), ensure_ascii=False))
elif len(sys.argv) > 4 and sys.argv[1] == "enviar":
    enviar(sys.argv[2], sys.argv[3], [urllib.parse.unquote(a.replace("file://", "")) for a in sys.argv[4:]])
