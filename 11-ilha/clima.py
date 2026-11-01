#!/usr/bin/env python3
"""Clima para o cartão da pílula: Open-Meteo (sem conta, sem chave). Só roda depois que o Victor
escolhe a cidade no menu da pílula (o consentimento: a única coisa enviada é o nome da cidade, e
depois as coordenadas dela). Guarda 20 min em ~/.cache/redrix/clima.json.
Uso: clima.py "São Paulo"   ->  {"ok": true, "cidade": "São Paulo", "temp": 29, "icone": "sun", "texto": "Céu limpo"}"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

CACHE = os.path.expanduser("~/.cache/redrix/clima.json")
# códigos WMO do Open-Meteo -> (ícone Phosphor de dia, de noite, texto)
CODIGOS = [
    ((0,), "sun", "moon", "Céu limpo"),
    ((1,), "sun", "moon-stars", "Quase limpo"),
    ((2,), "cloud-sun", "cloud-moon", "Parcialmente nublado"),
    ((3,), "cloud", "cloud", "Nublado"),
    ((45, 48), "cloud-fog", "cloud-fog", "Neblina"),
    ((51, 53, 55, 56, 57), "cloud-rain", "cloud-rain", "Garoa"),
    ((61, 63, 65, 66, 67, 80, 81, 82), "cloud-rain", "cloud-rain", "Chuva"),
    ((71, 73, 75, 77, 85, 86), "cloud-snow", "cloud-snow", "Neve"),
    ((95, 96, 99), "cloud-lightning", "cloud-lightning", "Tempestade"),
]


def pegar(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "redrix-ilha"}), timeout=8) as r:
        return json.load(r)


def main():
    cidade = " ".join(sys.argv[1:]).strip()
    if not cidade:
        print(json.dumps({"ok": False, "erro": "sem cidade"})); return
    try:
        c = json.load(open(CACHE))
        if c.get("pedido") == cidade and time.time() - c.get("quando", 0) < 1200:
            print(json.dumps(c["dados"])); return
    except (OSError, ValueError):
        pass
    try:
        g = pegar("https://geocoding-api.open-meteo.com/v1/search?count=1&language=pt&name=" + urllib.parse.quote(cidade))
        if not g.get("results"):
            print(json.dumps({"ok": False, "erro": "cidade não encontrada"})); return
        lugar = g["results"][0]
        f = pegar("https://api.open-meteo.com/v1/forecast?current=temperature_2m,weather_code,is_day&timezone=auto"
                  f"&latitude={lugar['latitude']}&longitude={lugar['longitude']}")
        atual = f["current"]
        codigo, dia = int(atual["weather_code"]), bool(atual.get("is_day", 1))
        icone, texto = "cloud", "—"
        for cods, d, n, t in CODIGOS:
            if codigo in cods:
                icone, texto = (d if dia else n), t
        dados = {"ok": True, "cidade": lugar["name"], "temp": round(atual["temperature_2m"]), "icone": icone, "texto": texto}
    except Exception as e:  # sem rede, serviço fora: o cartão some até a próxima tentativa
        print(json.dumps({"ok": False, "erro": str(e)[:80]})); return
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    json.dump({"pedido": cidade, "quando": time.time(), "dados": dados}, open(CACHE, "w"))
    print(json.dumps(dados))


main()
