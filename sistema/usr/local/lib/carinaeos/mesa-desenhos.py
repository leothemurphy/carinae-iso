#!/usr/bin/python3
# CarinaeOS — os desenhos que acompanham o rato quando se arrasta um ícone da área de trabalho.
# Recebe (no stdin) uma lista JSON [{"n": nome, "c": caminho, "i": ícone, "img": bool, "t": texto}],
# a largura e a altura do ícone nos argumentos, e escreve um PNG por ficheiro na cache
# (~/.cache/carinaeos/mesa-desenhos). Só refaz o que mudou. Responde com JSON {nome: png}.
import hashlib
import json
import os
import sys

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ.pop("WAYLAND_DISPLAY", None)
from PySide6.QtCore import QRectF, QSettings, Qt, QSize          # noqa: E402
from PySide6.QtGui import (QColor, QFont, QFontMetrics, QGuiApplication, QIcon, QImage,  # noqa: E402
                           QImageReader, QPainter, QPainterPath, QPen)

PASTA = os.path.expanduser("~/.cache/carinaeos/mesa-desenhos")


def tema():
    t = QIcon.themeName()
    if not t or t == "hicolor":
        kde = QSettings(os.path.expanduser("~/.config/kdeglobals"), QSettings.IniFormat)
        t = kde.value("Icons/Theme") or "WhiteSur-dark"
        QIcon.setThemeName(str(t))
    # se o tema não tiver o ícone, procura-se no Adwaita (vem com o sistema) e por fim no hicolor
    QIcon.setFallbackThemeName("Adwaita" if os.path.isdir("/usr/share/icons/Adwaita") else "hicolor")


def procurar(nome):
    """Último recurso: o ficheiro do ícone, procurado à mão nas pastas dos temas."""
    import glob
    temas = [QIcon.themeName(), "Adwaita", "hicolor"]
    bases = [os.path.expanduser("~/.local/share/icons"), os.path.expanduser("~/.icons"), "/usr/share/icons"]
    for t in temas:
        for b in bases:
            for n in (nome, nome + "-symbolic", "text-x-generic"):
                for f in sorted(glob.glob(f"{b}/{t}/**/{n}.svg", recursive=True) +
                                glob.glob(f"{b}/{t}/**/{n}.png", recursive=True), key=len):
                    ic = QIcon(f)
                    if not ic.isNull():
                        return ic
    return QIcon()


def miniatura(caminho, lado):
    r = QImageReader(caminho)
    r.setAutoTransform(True)
    tam = r.size()
    if tam.isValid() and tam.width() > 0 and tam.height() > 0:
        f = max(lado * 2 / tam.width(), lado * 2 / tam.height())   # o dobro, para ficar nítido
        if f < 1:
            r.setScaledSize(QSize(max(1, round(tam.width() * f)), max(1, round(tam.height() * f))))
    img = r.read()
    return None if img.isNull() else img


def desenhar(item, w, h, destino):
    img = QImage(w, h, QImage.Format_ARGB32_Premultiplied)
    img.fill(Qt.transparent)
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing)
    p.setRenderHint(QPainter.SmoothPixmapTransform)
    # o mesmo cartão do ícone escolhido na área de trabalho
    p.setPen(QPen(QColor(255, 255, 255, 153), 1))
    p.setBrush(QColor(124, 77, 255, 110))
    p.drawRoundedRect(QRectF(0.5, 0.5, w - 1, h - 1), 12, 12)
    feito = False
    if item.get("img"):
        mini = miniatura(item.get("c", ""), 60)
        if mini is not None:
            alvo = QRectF((w - 60) / 2, 8, 60, 60)
            # cortar ao centro (como o PreserveAspectCrop)
            ew, eh = mini.width(), mini.height()
            lado = min(ew, eh)
            fonte = QRectF((ew - lado) / 2, (eh - lado) / 2, lado, lado)
            p.drawImage(alvo, mini, fonte)
            feito = True
    if not feito:
        nome = item.get("i") or "text-x-generic"
        ic = QIcon(nome) if nome.startswith("/") else QIcon.fromTheme(nome)
        for alt in (nome + "-symbolic", "text-x-generic", "text-x-generic-symbolic"):
            if not ic.isNull():
                break
            ic = QIcon.fromTheme(alt)
        if ic.isNull():
            ic = procurar(nome)
        if not ic.isNull():
            p.drawPixmap((w - 64) // 2, 6, ic.pixmap(QSize(64, 64), 2.0).scaled(
                64, 64, Qt.KeepAspectRatio, Qt.SmoothTransformation))
    # o nome, branco com contorno (duas linhas no máximo)
    f = QFont()
    f.setPixelSize(12)
    f.setWeight(QFont.DemiBold)
    p.setFont(f)
    fm = QFontMetrics(f)
    texto = item.get("t") or item.get("n", "")
    largura = w - 6
    linhas, resto = [], texto
    while resto and len(linhas) < 2:
        if len(linhas) == 1:
            linhas.append(fm.elidedText(resto, Qt.ElideRight, largura))
            break
        corte = len(resto)
        while corte > 1 and fm.horizontalAdvance(resto[:corte]) > largura:
            corte -= 1
        linhas.append(resto[:corte])
        resto = resto[corte:]
    y = 74 + fm.ascent()
    for ln in linhas:
        x = (w - fm.horizontalAdvance(ln)) / 2
        caminho = QPainterPath()
        caminho.addText(x, y, f, ln)
        p.setPen(QPen(QColor(0, 0, 0, 150), 2.5))
        p.setBrush(Qt.NoBrush)
        p.drawPath(caminho)
        p.setPen(Qt.NoPen)
        p.setBrush(Qt.white)
        p.drawPath(caminho)
        y += fm.height()
    p.end()
    tmp = destino + ".tmp.png"
    if img.save(tmp, "PNG"):
        os.replace(tmp, destino)
        return True
    return False


def main():
    w = int(sys.argv[1]) if len(sys.argv) > 1 else 104
    h = int(sys.argv[2]) if len(sys.argv) > 2 else 112
    try:
        itens = json.loads(sys.stdin.read() or "[]")
    except ValueError:
        itens = []
    os.makedirs(PASTA, exist_ok=True)
    app = QGuiApplication(sys.argv[:1])   # noqa: F841 (o Qt precisa dele para desenhar)
    tema()
    feitos, usados = {}, set()
    for it in itens:
        try:
            st = os.stat(it.get("c", ""))
            marca = f"{it.get('c')}|{st.st_mtime_ns}|{st.st_size}|{w}x{h}|{it.get('i')}|{it.get('t')}|1"
        except OSError:
            continue
        png = os.path.join(PASTA, hashlib.md5(marca.encode()).hexdigest() + ".png")
        if os.path.exists(png) or desenhar(it, w, h, png):
            feitos[it.get("n", "")] = png
            usados.add(os.path.basename(png))
    # arrumar: os desenhos de ficheiros que já não estão na mesa saem (só os desta mesa, por ecrã,
    # não se apagam os dos outros; ficam no máximo 400)
    try:
        todos = sorted((os.path.join(PASTA, f) for f in os.listdir(PASTA) if f.endswith(".png")),
                       key=os.path.getmtime)
        for f in todos[:-400]:
            if os.path.basename(f) not in usados:
                os.remove(f)
    except OSError:
        pass
    print(json.dumps(feitos))


main()
