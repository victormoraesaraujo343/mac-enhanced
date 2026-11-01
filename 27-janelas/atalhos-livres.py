#!/usr/bin/env python3
"""Libera Meta+Q e Meta+W para o ⌘Q/⌘W do Mac (redrix-janelas) e põe o Mission Control onde o
Mac põe: Ctrl+↑ (Visão Geral). Usa a API do kglobalaccel (a mesma das Configurações).
  atalhos-livres.py         aplica     |   atalhos-livres.py desfazer   volta ao padrão do KDE"""
import sys

import dbus

META, CTRL = 0x10000000, 0x04000000
Q, W, UP = 0x51, 0x57, 0x01000013
ALT, GRAVE, F19 = 0x08000000, 0x60, 0x01000042   # no layout "us intl" a crase é tecla morta
bus = dbus.SessionBus()
ga = dbus.Interface(bus.get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")


def definir(componente, acao, nome_comp, nome_acao, teclas):
    ident = dbus.Array([componente, acao, nome_comp, nome_acao], signature="s")
    ga.doRegister(ident)
    # a(ai): cada sequência de teclas é uma estrutura com a lista de acordes (aqui, um só)
    seq = dbus.Array([dbus.Struct((dbus.Array([k], signature="i"),), signature="(ai)") for k in teclas], signature="(ai)")
    ga.setShortcutKeys(ident, seq, dbus.UInt32(0x2 | 0x4))   # SetPresent | NoAutoloading


desfazer = sys.argv[1:2] == ["desfazer"]
definir("plasmashell", "manage activities", "plasmashell", "Mostrar seletor de atividade", [META | Q] if desfazer else [])
definir("kwin", "Overview", "KWin", "Alternar para visão geral", [META | W] if desfazer else [CTRL | UP])
# ⌘` (janelas do mesmo app): no layout internacional a crase é tecla morta, e o atalho com ela
# não sobrevive ao reinício (o nome da tecla se corrompe no arquivo). O keyd faz Pesquisa+`
# mandar Meta+F19 (02-teclado-keyd), que fica ligado aqui.
definir("kwin", "Walk Through Windows of Current Application", "KWin", "Passear pelas janelas do aplicativo atual",
        [ALT | GRAVE, META | GRAVE] + ([] if desfazer else [META | F19]))
# ⌘I, ⌘↑ e ⌘⌫ ficam para o Finder (Dolphin): no Mac não são globais. Saem do KDE:
# Meta+I (abrir Configurações; continua na tecla Tools e no menu da maçã), Meta+↑ (encaixar a
# janela em cima) e Meta+⌫ (restaurar janela) — no Mac isso fica no botão verde.
I, BACKSPACE, TOOLS = 0x49, 0x01000003, 0x010000b5
definir("systemsettings.desktop", "_launch", "Configurações do sistema", "Configurações do sistema",
        [TOOLS, META | I] if desfazer else [TOOLS])
definir("kwin", "Window Quick Tile Top", "KWin", "Colocar a janela lado a lado parte superior", [META | UP] if desfazer else [])
definir("kwin", "Window Restore", "KWin", "Restaurar janela", [META | BACKSPACE] if desfazer else [])
print("padrão do KDE" if desfazer else "Meta+Q e Meta+W livres; Visão Geral em Ctrl+↑")
