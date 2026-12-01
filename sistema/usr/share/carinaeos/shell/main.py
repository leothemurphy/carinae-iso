#!/usr/bin/python3
"""CarinaeOS Shell — arranque do compositor (protótipo)."""
import os
import sys

import subprocess
import threading
import time

from PySide6.QtCore import (Property, QAbstractListModel, QModelIndex, QObject, Qt,
                            QUrl, Signal, Slot)
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))

PAPEL_PADRAO = "/usr/share/wallpapers/CarinaeOS-Ardosia/contents/images/1920x1080.jpg"


def preparar_papel(caminho, larg, alt):
    """Guarda uma cópia em PNG no tamanho do ecrã (imagens grandes/JPEG
    dão texturas pretas com OpenGL no NVIDIA quando carregadas assíncronas)."""
    import hashlib
    from PySide6.QtGui import QImage
    pasta = os.path.expanduser("~/.cache/carinaeos/wall")
    os.makedirs(pasta, exist_ok=True)
    h = hashlib.md5((caminho + str(larg) + str(alt)).encode()).hexdigest()[:10]
    destino = os.path.join(pasta, "wall-" + h + ".png")
    if os.path.isfile(destino):
        return destino
    im = QImage(caminho)
    if im.isNull():
        return caminho
    im2 = im.scaled(larg, alt,
                    Qt.AspectRatioMode.KeepAspectRatioByExpanding,
                    Qt.TransformationMode.SmoothTransformation)
    im2.save(destino, "PNG")
    return destino


def caminho_icone_fn(nome):
    from PySide6.QtGui import QIcon
    pasta = os.path.expanduser("~/.cache/carinaeos/shell-icons")
    os.makedirs(pasta, exist_ok=True)
    destino = os.path.join(pasta, "tema-" + nome.replace("/", "_") + ".png")
    if os.path.isfile(destino):
        return destino
    icone = QIcon.fromTheme(nome)
    if icone.isNull():
        return ""
    icone.pixmap(64, 64).save(destino, "PNG")
    return destino

class Sistema(QObject):
    palavra = Signal()
    def __init__(self):
        super().__init__()
        self._papel = preparar_papel(self._ler_papel(), 1920, 1080)
        self._papel2 = preparar_papel(self._ler_papel2(), 1440, 900)
        self._ambientes = self._ler_ambientes()

    def _ler_papel(self):
        try:
            import json
            with open(os.path.expanduser("~/.config/carinaeos-shell.json"), encoding="utf-8") as f:
                d = json.load(f)
                p = d.get("papel")
                if p and os.path.isfile(p):
                    return p
        except Exception:
            pass
        return PAPEL_PADRAO

    def _ler_papel2(self):
        try:
            import json
            with open(os.path.expanduser("~/.config/carinaeos-shell.json"), encoding="utf-8") as f:
                p = json.load(f).get("papel2")
                if p and os.path.isfile(p):
                    return p
        except Exception:
            pass
        return "/usr/share/wallpapers/CarinaeOS-Areia/contents/images/1920x1080.jpg"

    @Property(str, notify=palavra)
    def papel(self):
        return self._papel

    @Property(str, notify=palavra)
    def papel2(self):
        return self._papel2

    def _ler_ambientes(self):
        import json
        self._apps = {}
        try:
            d = json.load(open(os.path.expanduser("~/.config/carinaeos-cartoes.json"), encoding="utf-8"))
        except Exception:
            return []
        colocar = d.get("colocar") or {}
        nomes = d.get("nomes") or {}
        cores = d.get("cores") or {}
        ocultos = set(d.get("ocultos") or [])
        ordem = d.get("ordem") or []
        paleta = ["#a9673f", "#8e3f68", "#7a3f8e", "#3f6a8e", "#3f5a8e", "#a06a3f",
                  "#5b3f8e", "#3f8e5b", "#3f8e8e", "#8e8e3f", "#8e3f3f", "#4f8e3f"]
        por = {}
        for ficheiro, ambiente in colocar.items():
            if ambiente in ocultos:
                continue
            por.setdefault(ambiente, []).append(ficheiro)
        chaves = list(por.keys())
        for n in nomes.keys():
            if n not in chaves:
                chaves.append(n)
                por.setdefault(n, [])
        chaves.sort(key=lambda n: ordem.index(n) if n in ordem else 99)
        icones = d.get("icones") or {}
        lista = []
        for i, nome in enumerate(chaves):
            valor = cores.get(nome, i)
            if isinstance(valor, str) and valor.startswith("#"):
                cor = valor
            else:
                try:
                    cor = paleta[int(valor) % len(paleta)]
                except Exception:
                    cor = paleta[i % len(paleta)]
            lista.append({"nome": nomes.get(nome, nome),
                          "cor": cor,
                          "icone": icones.get(nome, ""),
                          "n": len(por[nome]),
                          "chave": nome})
            self._apps[nome] = por[nome]
        return lista

    @Property("QVariantList", notify=palavra)
    def ambientes(self):
        return self._ambientes

    def _icone(self, ficheiro, nome):
        pasta = os.path.expanduser("~/.cache/carinaeos/shell-icons")
        os.makedirs(pasta, exist_ok=True)
        destino = os.path.join(pasta, ficheiro.replace("/", "_") + ".png")
        if os.path.isfile(destino):
            return destino
        caminho = None
        for base in ("/usr/share/applications", os.path.expanduser("~/.local/share/applications")):
            f = os.path.join(base, ficheiro)
            if not os.path.isfile(f):
                continue
            try:
                for linha in open(f, encoding="utf-8", errors="replace"):
                    if linha.startswith("Icon="):
                        caminho = linha.split("=", 1)[1].strip()
                        break
            except Exception:
                pass
            break
        icone = QIcon.fromTheme(caminho) if caminho else QIcon()
        if icone.isNull():
            return ""
        pix = icone.pixmap(64, 64)
        pix.save(destino, "PNG")
        return destino

    @Slot(str, result="QVariantList")
    def appsDe(self, ambiente):
        r = []
        for f in getattr(self, "_apps", {}).get(ambiente, []):
            nome = f.replace(".desktop", "").split(".")[-1]
            r.append({"ficheiro": f, "nome": nome[:1].upper() + nome[1:],
                      "icone": self._icone(f, nome)})
        return sorted(r, key=lambda x: x["nome"])

    def _guardar(self, d):
        import json
        with open(os.path.expanduser("~/.config/carinaeos-cartoes.json"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False)
        self._ambientes = self._ler_ambientes()
        self.palavra.emit()

    def _ler_json(self):
        import json
        try:
            return json.load(open(os.path.expanduser("~/.config/carinaeos-cartoes.json"), encoding="utf-8"))
        except Exception:
            return {}

    @Slot(str, str, str)
    def criarAmbiente(self, nome, cor, icone):
        nome = nome.strip()
        if not nome:
            return
        d = self._ler_json()
        nomes = d.get("nomes") or {}
        cores = d.get("cores") or {}
        icones = d.get("icones") or {}
        ordem = d.get("ordem") or []
        nomes[nome] = nome
        if cor:
            cores[nome] = cor
        if icone:
            icones[nome] = icone
        if nome not in ordem:
            ordem.append(nome)
        d["nomes"], d["cores"], d["icones"], d["ordem"] = nomes, cores, icones, ordem
        self._guardar(d)

    @Slot(str, float)
    def guardarLauncher(self, cor, opacidade):
        import json
        caminho = os.path.expanduser("~/.config/carinaeos-shell.json")
        try:
            d = json.load(open(caminho, encoding="utf-8"))
        except Exception:
            d = {}
        d["launcherFundo"] = cor
        d["launcherOpacidade"] = float(opacidade)
        with open(caminho, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False)
        self._papel = self._ler_papel()

    @Slot(str, str, str)
    def definirCor(self, chave, cor, icone):
        d = self._ler_json()
        cores = d.get("cores") or {}
        icones = d.get("icones") or {}
        if cor:
            cores[chave] = cor
        if icone:
            icones[chave] = icone
        d["cores"], d["icones"] = cores, icones
        self._guardar(d)

    @Slot(str, str)
    def renomear(self, chave, novo):
        novo = novo.strip()
        if not novo:
            return
        d = self._ler_json()
        nomes = d.get("nomes") or {}
        nomes[chave] = novo
        d["nomes"] = nomes
        self._guardar(d)

    @Slot(str)
    def colocarPrimeiro(self, chave):
        d = self._ler_json()
        ordem = [x for x in (d.get("ordem") or []) if x != chave]
        ordem.insert(0, chave)
        d["ordem"] = ordem
        self._guardar(d)

    @Slot(str)
    def esconderAmbiente(self, chave):
        d = self._ler_json()
        oc = d.get("ocultos") or []
        if chave not in oc:
            oc.append(chave)
        d["ocultos"] = oc
        self._guardar(d)

    @Slot(str)
    def apagarAmbiente(self, chave):
        d = self._ler_json()
        for k in ("nomes", "cores", "icones"):
            m = d.get(k) or {}
            m.pop(chave, None)
            d[k] = m
        ordem = [x for x in (d.get("ordem") or []) if x != chave]
        d["ordem"] = ordem
        colocar = d.get("colocar") or {}
        for f in [f for f, a in colocar.items() if a == chave]:
            del colocar[f]
        d["colocar"] = colocar
        self._guardar(d)

    @Slot(str)
    def _antigo_criar(self, nome):
        import json
        nome = nome.strip()
        if not nome:
            return
        caminho = os.path.expanduser("~/.config/carinaeos-cartoes.json")
        try:
            d = json.load(open(caminho, encoding="utf-8"))
        except Exception:
            d = {}
        nomes = d.get("nomes") or {}
        ordem = d.get("ordem") or []
        nomes[nome] = nome
        if nome not in ordem:
            ordem.append(nome)
        d["nomes"] = nomes
        d["ordem"] = ordem
        with open(caminho, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False)
        self._ambientes = self._ler_ambientes()
        self.palavra.emit()

    @Property(str, notify=palavra)
    def launcherFundo(self):
        try:
            import json
            with open(os.path.expanduser("~/.config/carinaeos-shell.json"), encoding="utf-8") as f:
                return json.load(f).get("launcherFundo", "#141020")
        except Exception:
            return "#141020"

    @Property(float, notify=palavra)
    def launcherOpacidade(self):
        try:
            import json
            with open(os.path.expanduser("~/.config/carinaeos-shell.json"), encoding="utf-8") as f:
                return float(json.load(f).get("launcherOpacidade", 0.92))
        except Exception:
            return 0.92

    @Property(str, notify=palavra)
    def dockEstilo(self):
        try:
            import json
            with open(os.path.expanduser("~/.config/carinaeos-shell.json"), encoding="utf-8") as f:
                return json.load(f).get("dockEstilo", "windows")
        except Exception:
            return "windows"

    @Slot(result=str)
    def caminhoPrint(self):
        pasta = os.path.expanduser("~/Imagens")
        os.makedirs(pasta, exist_ok=True)
        return os.path.join(pasta, "carinaeos-shell-%s.png"
                            % time.strftime("%Y%m%d-%H%M%S"))

    @Slot(result="QVariantList")
    def ecras(self):
        from PySide6.QtGui import QGuiApplication
        r = []
        for i, t in enumerate(QGuiApplication.screens()):
            g = t.geometry()
            # sem o objeto QScreen: só dados simples, para o QML receber
            r.append({"indice": i, "x": g.x(), "y": g.y(),
                      "largura": g.width(), "altura": g.height(),
                      "principal": t is QGuiApplication.primaryScreen()})
        return r

    @Slot(result="QVariantMap")
    def estadoSistema(self):
        def correr(args):
            try:
                return subprocess.run(args, capture_output=True, text=True, timeout=3).stdout.strip()
            except Exception:
                return ""
        vol, mudo = 0.0, False
        saida = correr(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
        if saida:
            try:
                vol = float(saida.split(":", 1)[1].split()[0].replace(",", "."))
            except Exception:
                pass
            mudo = "MUTED" in saida.upper()
        nm = correr(["nmcli", "-t", "-f", "TYPE,STATE", "device", "status"])
        tipo = "ethernet"
        for linha in nm.splitlines():
            if "wifi" in linha and "connected" in linha:
                tipo = "wifi"
                break
        bat = ""
        for pasta in ("/sys/class/power_supply/BAT0", "/sys/class/power_supply/BAT1"):
            try:
                bat = open(os.path.join(pasta, "capacity")).read().strip() + "%"
                break
            except Exception:
                pass
        return {"volume": round(vol, 2), "mudo": mudo, "tipo": tipo, "bateria": bat}

    @Slot(result="QVariantList")
    def appsDock(self):
        fixos = [
            "carinaeos-arquivos.desktop",
            "carinaeos-configuracoes.desktop",
            "carinaeos-musica.desktop",
            "org.kde.konsole.desktop",
            "com.google.Chrome.desktop",
            "carinaeos-casa.desktop",
        ]
        import glob
        if "com.google.Chrome.desktop" in fixos and not os.path.isfile(
                os.path.expanduser("~/.local/share/applications/com.google.Chrome.desktop")):
            cand = sorted(glob.glob(os.path.expanduser(
                "~/.local/share/applications/com.google.Chrome*.desktop")))
            if cand:
                fixos[fixos.index("com.google.Chrome.desktop")] = os.path.basename(cand[0])
        r = []
        for f in fixos:
            for base in ("/usr/share/applications", os.path.expanduser("~/.local/share/applications")):
                caminho = os.path.join(base, f)
                if os.path.isfile(caminho):
                    txt = open(caminho, encoding="utf-8", errors="replace").read()
                    nome, icone = f[:-8], ""
                    for linha in txt.splitlines():
                        if linha.startswith("Name=") and not icone:
                            nome = linha.split("=", 1)[1].strip()
                        if linha.startswith("Icon="):
                            icone = linha.split("=", 1)[1].strip()
                    r.append({"ficheiro": f, "nome": nome,
                              "icone": self.caminhoIcone(icone)})
                    break
        return r

    @Slot()
    def tela(self):
        subprocess.Popen(["systemsettings", "kcm_kscreen"])

    @Slot()
    def forcarEncerramento(self):
        subprocess.Popen(["pkill", "-9", "-f", "carinaeos-shell"])

    @Slot()
    def criarNovo(self):
        import os as _os
        base = _os.path.expanduser("~/Documentos")
        nome = "Nova pasta"
        alvo = _os.path.join(base, nome)
        i = 1
        while _os.path.exists(alvo):
            alvo = _os.path.join(base, "%s %d" % (nome, i))
            i += 1
        _os.makedirs(alvo, exist_ok=True)

    @Slot()
    def suspender(self):
        subprocess.Popen(["systemctl", "suspend"])

    @Slot()
    def bloquear(self):
        subprocess.Popen(["loginctl", "lock-session"])

    @Slot()
    def comando(self):
        self.abrir("org.kde.konsole.desktop")

    @Slot()
    def mudo(self):
        subprocess.Popen(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])

    @Slot()
    def alternarWifi(self):
        try:
            atual = subprocess.run(["nmcli", "-t", "-f", "WIFI", "radio"],
                                   capture_output=True, text=True, timeout=3).stdout.strip()
        except Exception:
            return
        subprocess.Popen(["nmcli", "radio", "wifi", "off" if atual == "enabled" else "on"])

    @Slot(result="QVariantList")
    def papeis(self):
        import glob
        r = []
        for f in sorted(glob.glob("/usr/share/wallpapers/*/contents/images/1920x1080.jpg")):
            nome = f.split("/")[4]
            r.append({"nome": nome.replace("CarinaeOS-", ""), "imagem": f})
        return r

    @Slot(str, int)
    def definirPapel(self, caminho, ecra):
        import json
        caminho = caminho.replace("file://", "")
        if not caminho or not os.path.isfile(caminho):
            return
        conf = os.path.expanduser("~/.config/carinaeos-shell.json")
        try:
            d = json.load(open(conf, encoding="utf-8"))
        except Exception:
            d = {}
        if ecra == 1:
            d["papel2"] = caminho
            self._papel2 = preparar_papel(caminho, 1440, 900)
        else:
            d["papel"] = caminho
            self._papel = preparar_papel(caminho, 1920, 1080)
        json.dump(d, open(conf, "w", encoding="utf-8"), ensure_ascii=False)
        self.palavra.emit()

    @Slot()
    def proximoPapel(self):
        import glob, json
        lista = sorted(glob.glob("/usr/share/wallpapers/*/contents/images/1920x1080.jpg"))
        if not lista:
            lista = sorted(glob.glob("/usr/share/wallpapers/*/contents/images/1600x1200.jpg"))
        if not lista:
            return
        atual = self._papel
        idx = lista.index(atual) if atual in lista else -1
        novo = lista[(idx + 1) % len(lista)]
        caminho = os.path.expanduser("~/.config/carinaeos-shell.json")
        try:
            d = json.load(open(caminho, encoding="utf-8"))
        except Exception:
            d = {}
        d["papel"] = novo
        json.dump(d, open(caminho, "w", encoding="utf-8"), ensure_ascii=False)
        self._papel = novo
        self.palavra.emit()

    @Slot(str, result=str)
    def icone(self, nome):
        return self.caminhoIcone(nome)

    @Slot(str, "QJSValue")
    def exec(self, comando, retorno):
        def correr():
            try:
                r = subprocess.run(["/bin/sh", "-c", comando], capture_output=True, text=True, timeout=30)
                retorno.call([r.stdout or "", r.returncode])
            except Exception as e:
                retorno.call(["", 1])
        threading.Thread(target=correr, daemon=True).start()

    @Slot(str, result=str)
    def caminhoIcone(self, nome):
        if not nome:
            return ""
        pasta = os.path.expanduser("~/.cache/carinaeos/shell-icons")
        os.makedirs(pasta, exist_ok=True)
        destino = os.path.join(pasta, "tema-" + nome.replace("/", "_") + ".png")
        if os.path.isfile(destino):
            return destino
        icone = QIcon.fromTheme(nome)
        if icone.isNull():
            return ""
        icone.pixmap(64, 64).save(destino, "PNG")
        return destino

    @Slot(str, result="QVariantList")
    def miniaturas(self, ambiente):
        r = []
        for f in getattr(self, "_apps", {}).get(ambiente, [])[:4]:
            n = f.replace(".desktop", "").split(".")[-1]
            i = self._icone(f, n)
            if i:
                r.append({"icone": i, "nome": n[:1].upper() + n[1:]})
        return r

    @Slot(str, result="QVariantList")
    def procurar(self, texto):
        t = texto.strip().lower()
        if not t:
            return []
        r = []
        vistos = set()
        for nome, lista in getattr(self, "_apps", {}).items():
            for f in lista:
                if t in f.lower() and f not in vistos:
                    vistos.add(f)
                    n = f.replace(".desktop", "").split(".")[-1]
                    r.append({"ficheiro": f, "nome": n[:1].upper() + n[1:], "icone": self._icone(f, n)})
        return sorted(r, key=lambda x: x["nome"])

    @Slot(str)
    def abrir(self, ficheiro):
        env = dict(os.environ)
        env["WAYLAND_DISPLAY"] = "carinaeos-0"
        env["QT_QPA_PLATFORM"] = "wayland"
        # apps Electron (ArtCraft) e GTK: obrigar Wayland para entrarem no
        # nosso compositor com a moldura (senão caem no X sem botões)
        env["ELECTRON_OZONE_PLATFORM_HINT"] = "wayland"
        env["GDK_BACKEND"] = "wayland"
        # o gio precisa do caminho completo do .desktop (não do nome)
        if not ficheiro.startswith("/"):
            for base in ("/usr/share/applications", "/usr/local/share/applications",
                         os.path.expanduser("~/.local/share/applications")):
                caminho = os.path.join(base, ficheiro)
                if os.path.isfile(caminho):
                    ficheiro = caminho
                    break
        try:
            subprocess.Popen(["gio", "launch", ficheiro], env=env, start_new_session=True)
        except Exception as e:
            print("erro ao abrir", ficheiro, e)

    @Slot()
    def terminar_sessao(self):
        # o loginctl pode ser bloqueado por polkit; matar o próprio compositor
        # é imediato e o SDDM repõe o ecrã de login assim que o processo morre
        subprocess.Popen(["/usr/bin/pkill", "-TERM", "-f", "carinaeos-shell"])
        def _sair():
            time.sleep(1.5)
            os._exit(0)
        threading.Thread(target=_sair, daemon=True).start()

    @Slot()
    def desligar(self):
        subprocess.Popen(["systemctl", "poweroff"])

    @Slot()
    def reiniciar(self):
        subprocess.Popen(["systemctl", "reboot"])
    @Slot(str)
    def lancar(self, comando):
        env = dict(os.environ)
        env["WAYLAND_DISPLAY"] = "carinaeos-0"
        env["QT_QPA_PLATFORM"] = "wayland"
        # apps Electron (ArtCraft) e GTK: obrigar Wayland para entrarem no
        # nosso compositor com a moldura (senão caem no X sem botões)
        env["ELECTRON_OZONE_PLATFORM_HINT"] = "wayland"
        env["GDK_BACKEND"] = "wayland"
        try:
            subprocess.Popen(comando.split(), env=env, start_new_session=True)
        except Exception as e:
            print("erro ao lançar", comando, e)


class Janelas(QAbstractListModel):
    """Lista das janelas abertas — no Python, para a remoção ser fiável."""
    mudou = Signal()

    def __init__(self):
        super().__init__()
        self._itens = []

    @Property(int, notify=mudou)
    def quantas(self):
        return len(self._itens)

    @Property(str, notify=mudou)
    def primeiroTitulo(self):
        return self._itens[0]["titulo"] if self._itens else ""

    def roleNames(self):
        return {Qt.UserRole + 1: b"cargo", Qt.UserRole + 2: b"tl",
                Qt.UserRole + 3: b"titulo", Qt.UserRole + 4: b"icone"}

    def rowCount(self, parent=None):
        return len(self._itens)

    def data(self, indice, papel=Qt.DisplayRole):
        if not indice.isValid() or indice.row() >= len(self._itens):
            return None
        it = self._itens[indice.row()]
        return {Qt.UserRole + 1: it["cargo"], Qt.UserRole + 2: it["tl"],
                Qt.UserRole + 3: it["titulo"], Qt.UserRole + 4: it.get("icone", "")}.get(papel)

    def _icone_por_nome(self, titulo):
        t = (titulo or "").lower()
        if not t:
            return ""
        for base in ("/usr/share/applications", os.path.expanduser("~/.local/share/applications")):
            if not os.path.isdir(base):
                continue
            for f in os.listdir(base):
                if not f.endswith(".desktop"):
                    continue
                caminho = os.path.join(base, f)
                try:
                    nome, icone = None, ""
                    for linha in open(caminho, encoding="utf-8", errors="replace"):
                        if linha.startswith("Name=") and nome is None:
                            nome = linha.split("=", 1)[1].strip()
                        if linha.startswith("Icon="):
                            icone = linha.split("=", 1)[1].strip()
                    if nome and (nome.lower() in t or t in nome.lower()):
                        if icone:
                            return caminho_icone_fn(icone)
                except Exception:
                    continue
        return ""

    def _icone_app(self, app_id):
        nome = (app_id or "").split(".")[-1] if app_id else ""
        for f in os.listdir("/usr/share/applications"):
            if f.lower() == nome.lower() + ".desktop" or f.lower().endswith(nome.lower() + ".desktop") or nome.lower() in f.lower():
                caminho = os.path.join("/usr/share/applications", f)
                try:
                    for linha in open(caminho, encoding="utf-8", errors="replace"):
                        if linha.startswith("Icon="):
                            icone = linha.split("=", 1)[1].strip()
                            if icone:
                                return caminho_icone_fn(icone)
                except Exception:
                    pass
                break
        return ""

    @Slot("QVariant", "QVariant", str, str)
    def adicionar(self, cargo, tl, titulo, app_id):
        icone = self._icone_app(app_id)
        self.beginInsertRows(QModelIndex(), len(self._itens), len(self._itens))
        if not icone:
            icone = self._icone_por_nome(titulo)
        sys.stderr.write("JANELA: titulo=%r appId=%r icone=%r\n" % (titulo, app_id, icone))
        sys.stderr.flush()
        self._itens.append({"cargo": cargo, "tl": tl, "titulo": titulo, "icone": icone})
        self.endInsertRows()
        self.mudou.emit()
        def _saiu(*_):
            self.remover(tl)
        try:
            tl.destroyed.connect(_saiu)
        except Exception:
            pass

    def remover(self, tl):
        for i, it in enumerate(self._itens):
            if it["tl"] is tl:
                self.beginRemoveRows(QModelIndex(), i, i)
                del self._itens[i]
                self.endRemoveRows()
                self.mudou.emit()
                return

    @Slot(int)
    @Slot("QVariant")
    def fecharPorTl(self, tl):
        """Fecha a janela cujo tl corresponde; seguro contra índices desatualizados."""
        for i, j in enumerate(self._itens):
            if j.get("tl") is tl:
                self.remover(tl)
                return

    def fechar(self, indice):
        if 0 <= indice < len(self._itens):
            it = self._itens[indice]
            try:
                it["tl"].sendClose()
            except Exception:
                self.remover(it["tl"])

    @Slot(int)
    def subir(self, indice):
        pass


class ModeloDock(QObject):
    mudou = Signal()

    @Property("QVariantList", notify=mudou)
    def launcherList(self):
        return []

    @Slot(str)
    def requestAddLauncher(self, ident):
        pass

    @Slot(str)
    def requestRemoveLauncher(self, ident):
        pass


class DockShim(QObject):
    def __init__(self):
        super().__init__()
        self.modelo = ModeloDock()


class Apps(QAbstractListModel):
    """Lista de aplicativos (substitui Kicker.RootModel)."""
    def __init__(self, pastas=None):
        super().__init__()
        self._itens = []
        self.carregar()

    def carregar(self):
        pastas = ["/usr/share/applications", "/usr/local/share/applications",
                  os.path.expanduser("~/.local/share/applications")]
        vistos, itens = set(), []
        for pasta in pastas:
            if not os.path.isdir(pasta):
                continue
            for nome in sorted(os.listdir(pasta)):
                if not nome.endswith(".desktop") or nome in vistos:
                    continue
                vistos.add(nome)
                caminho = os.path.join(pasta, nome)
                try:
                    txt = open(caminho, encoding="utf-8", errors="replace").read()
                except Exception:
                    continue
                d = {}
                for linha in txt.splitlines():
                    if "=" in linha and not linha.startswith("["):
                        k, v = linha.split("=", 1)
                        d.setdefault(k, v)
                if d.get("NoDisplay", "").lower() == "true" or d.get("Hidden", "").lower() == "true":
                    continue
                itens.append({
                    "display": d.get("Name", nome[:-8]),
                    "icon": d.get("Icon", ""),
                    "description": d.get("Comment", ""),
                    "url": caminho,
                    "favoriteId": "applications:" + nome,
                    "categories": d.get("Categories", ""),
                })
        self.beginResetModel()
        self._itens = itens
        self.endResetModel()

    def roleNames(self):
        return {Qt.UserRole + 1: b"display", Qt.UserRole + 2: b"decoration", Qt.UserRole + 3: b"description",
                Qt.UserRole + 4: b"url", Qt.UserRole + 5: b"favoriteId", Qt.UserRole + 6: b"actionList",
                Qt.UserRole + 7: b"hasActionList", Qt.UserRole + 8: b"categories"}

    def rowCount(self, parent=None):
        return len(self._itens)

    def data(self, indice, papel=Qt.DisplayRole):
        if not indice.isValid():
            return None
        it = self._itens[indice.row()]
        mapa = {Qt.UserRole + 1: it["display"], Qt.UserRole + 2: sis.caminhoIcone(it["icon"]),
                Qt.UserRole + 3: it["description"], Qt.UserRole + 4: it["url"],
                Qt.UserRole + 5: it["favoriteId"], Qt.UserRole + 6: [], Qt.UserRole + 7: False,
                Qt.UserRole + 8: it["categories"]}
        return mapa.get(papel, it["display"])


app = QGuiApplication(sys.argv)
app.setApplicationName("CarinaeOS Shell")

eng = QQmlApplicationEngine()
sis = Sistema()
sys.stderr.write("CarinaeOS: ambientes=%d papel=%s\n" % (len(sis.ambientes), sis.papel))
for _i, _t in enumerate(QGuiApplication.screens()):
    _g = _t.geometry()
    sys.stderr.write("CarinaeOS: ecra %d -> %dx%d em %d,%d (principal=%s)\n"
                     % (_i, _g.width(), _g.height(), _g.x(), _g.y(),
                        _t is QGuiApplication.primaryScreen()))
sys.stderr.flush()
eng.rootContext().setContextProperty("sistema", sis)
dockShim = DockShim()
eng.rootContext().setContextProperty("dockShim", dockShim)
eng.rootContext().setContextProperty("apps", Apps())
janelas = Janelas()
eng.rootContext().setContextProperty("janelas", janelas)
eng.load(QUrl.fromLocalFile(os.path.join(AQUI, "compositor.qml")))
if not eng.rootObjects():
    sys.exit("não consegui carregar o compositor")

# a geometria da janela é acertada pelo Python quando o Qt já conhece os ecrãs
from PySide6.QtCore import QTimer
from PySide6.QtGui import QWindow

def ajeitarGeometria():
    telas = QGuiApplication.screens()
    if not telas:
        return
    x0 = min(t.geometry().x() for t in telas)
    y0 = min(t.geometry().y() for t in telas)
    larg = max(t.geometry().x() + t.geometry().width() for t in telas) - x0
    alt = max(t.geometry().y() + t.geometry().height() for t in telas) - y0
    # a janela do compositor está na lista global de janelas
    for j in QGuiApplication.topLevelWindows():
        if "CarinaeOS Shell" in (j.title() or ""):
            j.setX(x0)
            j.setY(y0)
            j.resize(larg, alt)

# modo estável: sem redimensionamento em tempo de execução
QTimer.singleShot(1200, ajeitarGeometria)
sys.exit(app.exec())
