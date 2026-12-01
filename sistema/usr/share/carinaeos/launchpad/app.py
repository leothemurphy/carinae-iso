#!/usr/bin/python3
"""CarinaeOS Launchpad — app autónoma (lê ~/.config/carinaeos-cartoes.json)."""
import json
import os
import subprocess
import sys

from PySide6.QtCore import QObject, Property, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

CARTOES = os.path.expanduser("~/.config/carinaeos-cartoes.json")

PALETA = ["#a9673f", "#8e3f68", "#7a3f8e", "#3f6a8e", "#3f5a8e", "#a06a3f",
          "#5b3f8e", "#3f8e5b", "#3f8e8e", "#8e8e3f", "#8e3f3f", "#4f8e3f"]


class Modelo(QObject):
    mudou = Signal()

    def __init__(self):
        super().__init__()
        self._ambientes = []
        self._apps = {}
        self.carregar()

    def carregar(self):
        try:
            d = json.load(open(CARTOES, encoding="utf-8"))
        except Exception:
            d = {}
        colocar = d.get("colocar") or {}
        nomes = d.get("nomes") or {}
        cores = d.get("cores") or {}
        ocultos = set(d.get("ocultos") or [])
        ordem = d.get("ordem") or []

        por_ambiente = {}
        for ficheiro, ambiente in colocar.items():
            if ambiente in ocultos:
                continue
            por_ambiente.setdefault(ambiente, []).append(ficheiro)

        nomes_amb = [n for n in por_ambiente.keys()]
        if ordem:
            nomes_amb.sort(key=lambda n: ordem.index(n) if n in ordem else 99)
        else:
            nomes_amb.sort()

        lista, apps = [], {}
        for i, nome in enumerate(nomes_amb):
            cor = PALETA[cores.get(nome, i) % len(PALETA)]
            lista.append({
                "nome": nomes.get(nome, nome),
                "cor": cor,
                "n": len(por_ambiente[nome]),
            })
            apps[nome] = por_ambiente[nome]
        self._ambientes = lista
        self._apps = apps
        self.mudou.emit()

    @Property("QVariantList", notify=mudou)
    def ambientes(self):
        return self._ambientes

    @Slot(str, result="QVariantList")
    def appsDe(self, ambiente):
        r = []
        for f in self._apps.get(ambiente, []):
            nom = f.replace(".desktop", "").split(".")[-1]
            r.append({"ficheiro": f, "nome": nom.capitalize()})
        return sorted(r, key=lambda x: x["nome"])

    @Slot(str)
    def abrir(self, ficheiro):
        try:
            subprocess.Popen(["gio", "launch", ficheiro], start_new_session=True)
        except Exception as e:
            print("erro:", e)


app = QGuiApplication(sys.argv)
modelo = Modelo()
eng = QQmlApplicationEngine()
eng.rootContext().setContextProperty("modelo", modelo)
eng.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "launchpad.qml"))
sys.exit(app.exec())
