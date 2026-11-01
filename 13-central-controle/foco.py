#!/usr/bin/env python3
"""Foco (Não Perturbe) da Central de Controle: segura uma inibição de notificações enquanto roda.
O serviço de notificações do Plasma solta a inibição quando este processo termina, então ligar o
Foco = iniciar o serviço foco.service; desligar = parar."""
import signal
from gi.repository import Gio, GLib

bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.call_sync("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
              "org.freedesktop.Notifications", "Inhibit",
              GLib.Variant("(ssa{sv})", ("central-controle", "Foco", {})),
              GLib.VariantType("(u)"), Gio.DBusCallFlags.NONE, -1, None)
laco = GLib.MainLoop()
signal.signal(signal.SIGTERM, lambda *a: laco.quit())
laco.run()
