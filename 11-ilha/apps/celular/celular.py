#!/usr/bin/env python3
"""Celular e acessórios para o app Celular da ilha, em JSON:
- aparelhos do KDE Connect pareados e ao alcance: nome, tipo, bateria, carregando, notificações;
- baterias do upower de fones, mouses, teclados e canetas (as que informam carga).
Uso: celular.py            -> lista
     celular.py tocar <id> -> faz o aparelho tocar (Encontrar aparelho)"""
import json
import sys

import dbus

bus = dbus.SessionBus()


def prop(obj, iface, nome, padrao=None):
    try:
        return obj.Get(iface, nome, dbus_interface="org.freedesktop.DBus.Properties")
    except dbus.DBusException:
        return padrao


def aparelhos():
    saida = []
    try:
        d = bus.get_object("org.kde.kdeconnect", "/modules/kdeconnect")
        ids = d.devices(True, True, dbus_interface="org.kde.kdeconnect.daemon")
    except dbus.DBusException:
        return saida
    for i in ids:
        base = "/modules/kdeconnect/devices/" + i
        dev = bus.get_object("org.kde.kdeconnect", base)
        item = {"id": str(i), "nome": str(prop(dev, "org.kde.kdeconnect.device", "name", "")),
                "tipo": str(prop(dev, "org.kde.kdeconnect.device", "type", "")), "bateria": None,
                "carregando": False, "notificacoes": [], "podeTocar": False}
        try:
            plugins = [str(p) for p in dev.loadedPlugins(dbus_interface="org.kde.kdeconnect.device")]
        except dbus.DBusException:
            plugins = []
        if "kdeconnect_battery" in plugins:
            b = bus.get_object("org.kde.kdeconnect", base + "/battery")
            item["bateria"] = int(prop(b, "org.kde.kdeconnect.device.battery", "charge", -1))
            item["carregando"] = bool(prop(b, "org.kde.kdeconnect.device.battery", "isCharging", False))
        if "kdeconnect_notifications" in plugins:
            try:
                n = bus.get_object("org.kde.kdeconnect", base + "/notifications")
                for nid in n.activeNotifications(dbus_interface="org.kde.kdeconnect.device.notifications")[:8]:
                    o = bus.get_object("org.kde.kdeconnect", base + "/notifications/" + nid)
                    p = "org.kde.kdeconnect.device.notifications.notification"
                    item["notificacoes"].append({"app": str(prop(o, p, "appName", "")), "titulo": str(prop(o, p, "title", "")),
                                                 "texto": str(prop(o, p, "text", ""))})
            except dbus.DBusException:
                pass
        item["podeTocar"] = "kdeconnect_findmyphone" in plugins
        saida.append(item)
    return saida


TIPOS = {5: "mouse", 6: "teclado", 17: "fone", 18: "fone", 13: "caneta", 15: "fone", 16: "fone", 7: "pda", 8: "celular"}


def acessorios():
    saida = []
    try:
        up = bus.get_object("org.freedesktop.UPower", "/org/freedesktop/UPower")
        caminhos = up.EnumerateDevices(dbus_interface="org.freedesktop.UPower")
    except dbus.DBusException:
        return saida
    for c in caminhos:
        o = bus.get_object("org.freedesktop.UPower", c)
        tipo = int(prop(o, "org.freedesktop.UPower.Device", "Type", 0))
        pct = float(prop(o, "org.freedesktop.UPower.Device", "Percentage", 0))
        if tipo in (1, 2) or pct <= 0:        # fonte de energia e a bateria do próprio notebook ficam de fora
            continue
        saida.append({"nome": str(prop(o, "org.freedesktop.UPower.Device", "Model", "")) or "Acessório",
                      "tipo": TIPOS.get(tipo, "acessorio"), "bateria": round(pct)})
    return saida


if len(sys.argv) > 2 and sys.argv[1] == "tocar":
    bus.get_object("org.kde.kdeconnect", "/modules/kdeconnect/devices/%s/findmyphone" % sys.argv[2]).ring(
        dbus_interface="org.kde.kdeconnect.device.findmyphone")
else:
    print(json.dumps({"aparelhos": aparelhos(), "acessorios": acessorios()}, ensure_ascii=False))
