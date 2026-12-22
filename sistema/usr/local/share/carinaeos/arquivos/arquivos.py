#!/usr/bin/python3
# CarinaeOS - Carinae Arquivos ("Documentos"): o gestor de ficheiros do sistema.
#
# Visual do Explorador de Ficheiros do Windows 11 (separadores, barra de comandos,
# Início, Este computador com as unidades, Rede com partilhas SMB), mas feito em
# casa: cada pixel e cada comportamento são nossos. Não usa nada do KDE.
#
#   carinaeos-arquivos            abre em ~
#   carinaeos-arquivos /caminho   abre nessa pasta
#   carinaeos-arquivos --religar  liga as partilhas de rede marcadas "voltar a ligar" (ao entrar na sessão)
#
# Este ficheiro e o "motor": lista pastas, abre ficheiros, move para a lixeira,
# renomeia, cria pastas e copia/cola. O desenho esta no Main.qml ao lado.

import errno
import fnmatch
import hashlib
import itertools
import json
import mimetypes
import os
import re
import struct
import shutil
import stat
import subprocess
import sys
import threading
import time
import urllib.parse



def correr(cmd, espera=True):
    """Corre um comando; devolve (código, saída). Nunca levanta exceção."""
    try:
        if not espera:
            subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            return 0, ''
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
        return r.returncode, r.stdout.strip()
    except Exception as e:
        return 1, str(e)


from PySide6.QtCore import (Property, Q_ARG, QMetaObject, QObject, QSize, Qt,  # noqa: E402
                            Signal, Slot)
from PySide6.QtCore import QFileSystemWatcher, QMimeData, QPointF, QRectF, QTimer, QUrl  # noqa: E402
from PySide6.QtGui import (QColor, QGuiApplication, QIcon, QImage, QImageReader,  # noqa: E402
                           QLinearGradient, QPainter, QPainterPath, QPen, QPixmap)
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickImageProvider  # noqa: E402

AQUI = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser('~')


def _ler_estilo():
    """O aspeto da janela: 'carinae' (Carinae.qml, o de teste: dois painéis e ver o ficheiro ao lado),
    'finder' (Finder.qml) ou 'windows' (Main.qml, o de antes).
    Escolhe-se em ~/.config/carinaeos/arquivos-estilo ou com CARINAE_ARQUIVOS_ESTILO=windows."""
    e = os.environ.get('CARINAE_ARQUIVOS_ESTILO', '').strip().lower()
    if not e:
        try:
            with open(os.path.join(HOME, '.config/carinaeos/arquivos-estilo'), encoding='utf-8') as f:
                e = f.read().strip().lower()
        except OSError:
            e = ''
    if e in ('carinae', 'novo'):
        return 'carinae'
    return 'windows' if e in ('windows', 'win', 'classico', 'clássico', 'main') else 'finder'


ESTILO = _ler_estilo()

# ---- modo "escolher": a janela de Abrir/Salvar dos outros programas (pelo portal do CarinaeOS) --------------
# O carinaeos-portal põe o pedido em CARINAEOS_ESCOLHER (JSON): modo ("abrir", "salvar" ou "salvar-varios"),
# titulo, botao, multiplos, pastas, filtros [[nome, [[tipo, padrão]]]], filtro, pasta, nome, ficheiros e
# resposta (o ficheiro onde se escreve o que foi escolhido). Fechar a janela sem escolher = cancelar.
try:
    ESCOLHER = json.loads(os.environ.pop('CARINAEOS_ESCOLHER', '') or 'null')
except ValueError:
    ESCOLHER = None
if not isinstance(ESCOLHER, dict) or ESCOLHER.get('modo') not in ('abrir', 'salvar', 'salvar-varios'):
    ESCOLHER = None
ULTIMA_ESCOLHA = os.path.join(HOME, '.config/carinaeos/escolher-ultima-pasta')
# a Lixeira (a do freedesktop, a mesma do "gio trash"): os ficheiros e, à parte, de onde vieram
LIXO = os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.join(HOME, '.local/share'), 'Trash')
LIXO_F = os.path.join(LIXO, 'files')


# ---- pastas de rede: NUNCA perguntar ao servidor só para desenhar a janela ----------------------------
# Um os.path.isdir()/os.stat() numa partilha SMB (gvfs) ou num disco de rede (cifs/nfs) vai à rede: com o servidor
# lento, a dormir ou com o disco parado, a janela inteira ficava presa à espera (os Documentos "demoravam uma
# eternidade" a abrir). Aqui só se olha para a lista local de partilhas montadas, que responde logo.
GVFS = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/run/user/%d' % os.getuid()), 'gvfs')
FS_REDE = ('cifs', 'smb3', 'smbfs', 'nfs', 'nfs4', 'fuse.sshfs', 'fuse.rclone', 'davfs', 'fuse.gvfsd-fuse')


def montagens_rede():
    """Os pontos de montagem de rede (de /proc/mounts: não toca em nenhum deles)."""
    saida = []
    try:
        with open('/proc/mounts', encoding='utf-8', errors='replace') as f:
            for linha in f:
                c = linha.split()
                if len(c) >= 3 and c[2] in FS_REDE:
                    saida.append(c[1].replace('\\040', ' '))
    except OSError:
        pass
    return saida


def e_rede(caminho):
    """Verdadeiro se o caminho está numa partilha de rede (sem lá ir)."""
    if not caminho:
        return False
    if caminho == GVFS or caminho.startswith(GVFS + '/'):
        return True
    return any(caminho == m or caminho.startswith(m.rstrip('/') + '/') for m in montagens_rede())


# 17/12: perguntas que se fazem na janela — numa pasta de rede confia-se e quem trabalha à parte logo vê
def existe(c):
    return bool(c) and (e_rede(c) or os.path.exists(c))


def e_pasta(c):
    return bool(c) and (e_rede(c) or os.path.isdir(c))


def verdadeiro(c):
    return os.path.normpath(c) if e_rede(c) else os.path.realpath(c)


def disco_de(c):
    """O disco (ou a partilha) onde está, sem perguntar ao servidor."""
    if c == GVFS or c.startswith(GVFS + '/'):
        return GVFS
    pontos = [m for m in montagens_rede() if c == m or c.startswith(m.rstrip('/') + '/')]
    return max(pontos, key=len) if pontos else os.lstat(c).st_dev


TRANCAS_REDE = {}           # uma operação de cada vez em cada partilha, pela ordem em que foram pedidas


def gvfs_ligado(ponto):
    """A partilha está montada? Vê-se pelo nome na lista do gvfs, sem perguntar ao servidor."""
    if not ponto:
        return False
    if not ponto.startswith(GVFS + '/'):
        return os.path.ismount(ponto)       # 17/12: um disco ou pen acabado de montar (antes chamava-se a si mesma)
    try:
        return os.path.basename(ponto.rstrip('/')) in os.listdir(GVFS)
    except OSError:
        return False
LIXO_I = os.path.join(LIXO, 'info')


def ler_pasta_rede(caminho, no_cofre, trancado_de):
    """17/12: lê uma pasta de rede fora da janela: [(nome, é pasta, stat, trancado)]. Uma pergunta por ficheiro."""
    saida = []
    with os.scandir(caminho) as ps:
        for e in ps:
            try:
                st = e.stat()
            except OSError:
                continue
            pasta = stat.S_ISDIR(st.st_mode)
            trancado = trancado_de(e.path, ler=e.path in no_cofre)
            if trancado and not pasta:
                try:
                    with open(e.path, 'rb') as f:
                        pasta = f.read(16).startswith(CAB_PASTA)
                except OSError:
                    pass
            saida.append((e.name, pasta, st, trancado))
    return saida


def na_lixeira(caminho):
    if e_rede(caminho):
        return False                    # (o realpath ia perguntar ao servidor)
    try:
        return os.path.realpath(os.path.dirname(caminho)) == os.path.realpath(LIXO_F)
    except (OSError, ValueError):
        return False


def apagar_da_lixeira(caminho):
    """Apaga de vez um item da Lixeira (e a ficha de onde ele veio)."""
    if os.path.isdir(caminho) and not os.path.islink(caminho):
        shutil.rmtree(caminho)
    else:
        os.remove(caminho)
    try:
        os.remove(os.path.join(LIXO_I, os.path.basename(caminho) + '.trashinfo'))
    except OSError:
        pass


def origem_na_lixeira(caminho):
    """De onde veio um item da Lixeira (o Path= do .trashinfo), ou ''."""
    import urllib.parse
    try:
        for linha in open(os.path.join(LIXO_I, os.path.basename(caminho) + '.trashinfo'), encoding='utf-8'):
            if linha.startswith('Path='):
                return urllib.parse.unquote(linha[5:].strip())
    except OSError:
        pass
    return ''

IMAGENS = {'.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.avif', '.svg', '.tif', '.tiff'}
VIDEOS = {'.mp4', '.mkv', '.webm', '.avi', '.mov', '.m4v', '.wmv', '.flv'}

# cores das etiquetas (as mesmas que o carinaeos-etiquetas usa)
CORES_ETQ = {'Vermelho': 'red', 'Laranja': 'orange', 'Amarelo': 'yellow',
             'Verde': 'green', 'Azul': 'blue', 'Roxo': 'violet', 'Cinzento': 'grey'}

ICONES_EXT = {
    '.pdf': 'application-pdf', '.txt': 'text-plain', '.md': 'text-x-markdown',
    '.jpg': 'image-jpeg', '.jpeg': 'image-jpeg', '.png': 'image-png',
    '.gif': 'image-gif', '.webp': 'image-webp', '.svg': 'image-svg+xml',
    '.mp3': 'audio-mpeg', '.flac': 'audio-x-flac', '.wav': 'audio-x-wav',
    '.mp4': 'video-mp4', '.mkv': 'video-x-matroska', '.webm': 'video-webm',
    '.zip': 'application-zip', '.rar': 'application-x-rar', '.7z': 'application-x-7z-compressed',
    '.deb': 'application-x-deb', '.iso': 'application-x-cd-image',
    '.doc': 'x-office-document', '.docx': 'x-office-document',
    '.odt': 'x-office-document', '.xls': 'x-office-spreadsheet',
    '.xlsx': 'x-office-spreadsheet', '.ods': 'x-office-spreadsheet',
    '.ppt': 'x-office-presentation', '.pptx': 'x-office-presentation',
    '.py': 'text-x-python', '.sh': 'text-x-shellscript',
    '.json': 'application-json', '.html': 'text-html', '.css': 'text-css',
}


def ler_juntos():
    """Os discos juntos (Juntar discos): /etc/carinaeos/juntos.json."""
    try:
        with open('/etc/carinaeos/juntos.json', encoding='utf-8') as f:
            j = json.load(f)
        return j if isinstance(j, list) else []
    except (OSError, ValueError):
        return []


def uso_de(ponto):
    """(ocupado de 0 a 1, «X livres de Y») de um disco montado; (-1, '') se não se sabe."""
    try:
        st = os.statvfs(ponto)
        total, livre = st.f_blocks * st.f_frsize, st.f_bavail * st.f_frsize
        if not total:
            return -1, ''
        return round(1 - livre / total, 2), '%s livres de %s' % (tamanho_legivel(livre), tamanho_legivel(total))
    except OSError:
        return -1, ''


def par_tamanhos(usado, total):
    """«212 / 480 GB» (como o mosaico do disco): a unidade só uma vez quando é a mesma."""
    a, b = tamanho_legivel(usado), tamanho_legivel(total)
    ua, ub = a.split(' ')[-1], b.split(' ')[-1]
    return '%s / %s' % (a.rsplit(' ', 1)[0] if ua == ub else a, b)


def curto_de(ponto):
    """«212 / 480 GB» de um disco montado ('' se não se sabe)."""
    try:
        st = os.statvfs(ponto)
        total = st.f_blocks * st.f_frsize
        return par_tamanhos(total - st.f_bfree * st.f_frsize, total) if total else ''
    except OSError:
        return ''


def parte_de_junto(ponto):
    """Uma partição que faz parte de um disco junto (aparece o disco junto, não ela sozinha)."""
    ponto = ponto or ''
    return ponto.startswith('/mnt/carinaeos-discos/') or ponto.startswith('/media/juntos/')


def tamanho_legivel(n):
    """1234567 -> '1,2 MB' (como o Explorador)."""
    if n is None:
        return ""
    if n < 1024:
        return "%d B" % n
    for unidade in ('KB', 'MB', 'GB', 'TB'):
        n /= 1024.0
        if n < 1024 or unidade == 'TB':
            return ("%.0f %s" if n >= 100 else "%.1f %s") % (n, unidade)


def nome_tipo(caminho, pasta):
    if pasta:
        return "Pasta de ficheiros"
    ext = os.path.splitext(caminho)[1].lower()
    if not ext:
        return "Ficheiro"
    return "Ficheiro %s" % ext.lstrip('.').upper()


PASTAS_ESPECIAIS = {}     # caminho -> "win:pasta-xxx" (preenchido no arranque)
# as pastas do Documentos -> os ícones do tema (CarinaeOS: as pastas do Ubuntu em cinza-escuro e roxo)
PASTAS_DO_TEMA = {'win:pasta': 'folder', 'win:pasta-documentos': 'folder-documents',
                  'win:pasta-imagens': 'folder-pictures', 'win:pasta-transferencias': 'folder-download',
                  'win:pasta-musica': 'folder-music', 'win:pasta-videos': 'folder-videos',
                  'win:pasta-trabalho': 'user-desktop', 'win:pasta-rede': 'folder-remote'}


def icone_de(caminho, pasta):
    if pasta:
        return PASTAS_ESPECIAIS.get(caminho, 'win:pasta')
    return ICONES_EXT.get(os.path.splitext(caminho)[1].lower(), 'text-x-generic')


class Icones(QQuickImageProvider):
    """Serve os icones do tema para o QML (image://icones/folder).

    O tema da sessão é escuro (ícones brancos); nesta janela o fundo é branco, por
    isso um ícone claro é escurecido aqui — assim fica sempre visível, seja qual
    for o tema, sem mexer no tema do sistema.
    """
    # cor com que os ícones claros são pintados (muda com o modo claro/escuro)
    TINTA = '#3a3a3a'

    def __init__(self):
        super().__init__(QQuickImageProvider.Image)

    @staticmethod
    def _escuro_demais(img):
        """Verdadeiro se o ícone é claro e sem cor (ícone simbólico do tema escuro).

        Os ícones coloridos (pastas das etiquetas, o vermelho do .deb) nunca são
        tocados: só os que são claros e acinzentados é que desapareceriam no branco.
        """
        luz = sat = n = 0
        for y in range(0, img.height(), 3):
            for x in range(0, img.width(), 3):
                c = img.pixelColor(x, y)
                if c.alpha() < 40:
                    continue
                h, s, v, a = c.getHsvF()
                luz += 0.299 * c.red() + 0.587 * c.green() + 0.114 * c.blue()
                sat += 0 if h < 0 else s
                n += 1
        if not n:
            return False
        return (luz / n) > 200 and (sat / n) < 0.15

    @staticmethod
    def _cadeado(lado=24, cor='#c9a227'):
        """Cadeado desenhado aqui: os temas não têm um ícone de cadeado fiável."""
        img = QImage(lado, lado, QImage.Format_ARGB32)
        img.fill(Qt.transparent)
        p = QPainter(img)
        p.setRenderHint(QPainter.Antialiasing, True)
        c = QColor(cor)
        # corpo
        p.setPen(Qt.NoPen)
        p.setBrush(c)
        p.drawRoundedRect(QRectF(lado * 0.22, lado * 0.46, lado * 0.56, lado * 0.42),
                          lado * 0.08, lado * 0.08)
        # arco
        pena = QPen(c)
        pena.setWidthF(lado * 0.11)
        pena.setCapStyle(Qt.RoundCap)
        p.setPen(pena)
        p.setBrush(Qt.NoBrush)
        p.drawArc(QRectF(lado * 0.30, lado * 0.18, lado * 0.40, lado * 0.44), 0, 180 * 16)
        # buraco da fechadura
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(0, 0, 0, 140))
        p.drawEllipse(QPointF(lado * 0.5, lado * 0.66), lado * 0.07, lado * 0.07)
        p.end()
        return img

    @staticmethod
    def _ponto(cor, lado=24):
        """Ponto colorido (para etiquetas sem ícone no tema)."""
        img = QImage(lado, lado, QImage.Format_ARGB32)
        img.fill(Qt.transparent)
        p = QPainter(img)
        p.setRenderHint(QPainter.Antialiasing, True)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(cor))
        p.drawEllipse(QRectF(lado * 0.18, lado * 0.18, lado * 0.64, lado * 0.64))
        p.end()
        return img

    @staticmethod
    def _tingir(img, cor):
        img = img.convertToFormat(QImage.Format_ARGB32)
        p = QPainter(img)
        p.setCompositionMode(QPainter.CompositionMode_SourceIn)
        p.fillRect(img.rect(), cor)
        p.end()
        return img

    @staticmethod
    def _icone_base(chave):
        """Resolve um nome para um QIcon: pastas no modelo do macOS (WhiteSur) primeiro."""
        if chave == 'folder' or chave.startswith('folder-'):
            for raiz in ('/usr/share/icons/WhiteSur/places/scalable',
                         '/usr/share/icons/WhiteSur/places/22'):
                for nome in (chave, 'folder'):
                    f = os.path.join(raiz, nome + '.svg')
                    if os.path.isfile(f):
                        ic = QIcon(f)
                        if not ic.isNull():
                            return ic
        ic = QIcon.fromTheme(chave)
        if ic.isNull():
            alternativas = ('folder',) if chave.startswith('folder') else ('text-x-generic',)
            for alternativa in alternativas:
                ic = QIcon.fromTheme(alternativa)
                if not ic.isNull():
                    break
        return ic


    # ---- ícones ao estilo do Windows 11 (desenhados aqui) ---------------------------------
    # win:pasta[-documentos|-imagens|-transferencias|-musica|-videos|-trabalho|-rede|-etiqueta]
    # win:disco, win:disco-sistema, win:disco-usb, win:computador, win:inicio, win:rede, win:servidor,
    # win:galeria, win:lixeira, win:cofre
    @staticmethod
    def _win(chave, lado):
        img = QImage(lado, lado, QImage.Format_ARGB32)
        img.fill(Qt.transparent)
        p = QPainter(img)
        p.setRenderHint(QPainter.Antialiasing, True)
        u = lado / 96.0
        nome = chave[4:]

        def r(x, y, w, h):
            return QRectF(x * u, y * u, w * u, h * u)

        finder = ESTILO == 'finder'
        # no aspeto Finder as pastas são azuis e o símbolo vai gravado na frente (sem selo de cor)
        branco = QColor(30, 100, 170, 150) if finder else QColor('white')

        def pasta(cor_tras='#E0A526', cor1='#FFD866', cor2='#F5B524'):
            if finder and cor_tras == '#E0A526':
                cor_tras, cor1, cor2 = '#4F9BDD', '#8FCDFA', '#62B0EE'
            # aba de trás
            caminho = QPainterPath()
            caminho.moveTo(8 * u, 22 * u)
            caminho.quadTo(8 * u, 16 * u, 14 * u, 16 * u)
            caminho.lineTo(36 * u, 16 * u)
            caminho.lineTo(44 * u, 24 * u)
            caminho.lineTo(82 * u, 24 * u)
            caminho.quadTo(88 * u, 24 * u, 88 * u, 30 * u)
            caminho.lineTo(88 * u, 74 * u)
            caminho.quadTo(88 * u, 80 * u, 82 * u, 80 * u)
            caminho.lineTo(14 * u, 80 * u)
            caminho.quadTo(8 * u, 80 * u, 8 * u, 74 * u)
            caminho.closeSubpath()
            p.setPen(Qt.NoPen)
            p.setBrush(QColor(cor_tras))
            p.drawPath(caminho)
            # frente
            g = QLinearGradient(0, 32 * u, 0, 82 * u)
            g.setColorAt(0, QColor(cor1))
            g.setColorAt(1, QColor(cor2))
            p.setBrush(g)
            p.drawRoundedRect(r(8, 33, 80, 49), 6 * u, 6 * u)
            # brilho no topo da frente
            p.setBrush(QColor(255, 255, 255, 70))
            p.drawRoundedRect(r(8, 33, 80, 3), 1.5 * u, 1.5 * u)

        def selo(cor):
            p.setPen(Qt.NoPen)
            if finder:
                # o desenho do selo passa para o meio da pasta, maior e em azul escuro translúcido
                p.translate(48 * u, 58 * u)
                p.scale(1.15, 1.15)
                p.translate(-68 * u, -68 * u)
            else:
                p.setBrush(QColor(cor))
                p.drawRoundedRect(r(50, 50, 36, 36), 8 * u, 8 * u)
            pena = QPen(branco)
            pena.setWidthF(3.2 * u)
            pena.setCapStyle(Qt.RoundCap)
            pena.setJoinStyle(Qt.RoundJoin)
            p.setPen(pena)
            p.setBrush(Qt.NoBrush)
            return pena

        def unidade(cor_topo='#D9D9D9', cor_base='#9A9A9A', luz='#3BD16F', logo=False, usb=False):
            p.setPen(Qt.NoPen)
            g = QLinearGradient(0, 30 * u, 0, 72 * u)
            g.setColorAt(0, QColor(cor_topo))
            g.setColorAt(1, QColor(cor_base))
            p.setBrush(g)
            p.drawRoundedRect(r(8, 34, 80, 34), 7 * u, 7 * u)
            p.setBrush(QColor(0, 0, 0, 60))
            p.drawRoundedRect(r(8, 58, 80, 10), 4 * u, 4 * u)
            p.setBrush(QColor(luz))
            p.drawEllipse(r(74, 60, 6, 6))
            if logo:                    # a estrela do CarinaeOS no disco do sistema
                cx, cy, t = 26 * u, 46 * u, 8 * u
                est = QPainterPath()
                est.moveTo(cx, cy - t)
                est.quadTo(cx, cy, cx + t, cy)
                est.quadTo(cx, cy, cx, cy + t)
                est.quadTo(cx, cy, cx - t, cy)
                est.quadTo(cx, cy, cx, cy - t)
                p.setBrush(QColor('#7a5cff'))
                p.drawPath(est)
            if usb:
                p.setBrush(QColor('#6d6d6d'))
                p.drawRoundedRect(r(36, 22, 24, 14), 2 * u, 2 * u)

        if nome.startswith('pasta'):
            tipo = nome[6:]
            if tipo == 'rede':
                pasta('#3E7CC9', '#7DB7F5', '#4A90E2')
            else:
                pasta()
            if tipo == 'documentos':
                pena = selo('#2B7CD3')
                for y in (60, 67, 74):
                    p.drawLine(QPointF(58 * u, y * u), QPointF(78 * u, y * u))
            elif tipo == 'imagens':
                selo('#1F9BDE')
                p.setPen(Qt.NoPen)
                p.setBrush(branco)
                mont = QPainterPath()
                mont.moveTo(55 * u, 80 * u)
                mont.lineTo(65 * u, 64 * u)
                mont.lineTo(72 * u, 73 * u)
                mont.lineTo(75 * u, 69 * u)
                mont.lineTo(82 * u, 80 * u)
                mont.closeSubpath()
                p.drawPath(mont)
                p.drawEllipse(r(73, 56, 6, 6))
            elif tipo == 'transferencias':
                selo('#2DA44E')
                p.drawLine(QPointF(68 * u, 57 * u), QPointF(68 * u, 75 * u))
                p.drawLine(QPointF(61 * u, 68 * u), QPointF(68 * u, 75 * u))
                p.drawLine(QPointF(75 * u, 68 * u), QPointF(68 * u, 75 * u))
                p.drawLine(QPointF(59 * u, 80 * u), QPointF(77 * u, 80 * u))
            elif tipo == 'musica':
                selo('#E8590C')
                p.drawLine(QPointF(64 * u, 76 * u), QPointF(64 * u, 58 * u))
                p.drawLine(QPointF(64 * u, 58 * u), QPointF(76 * u, 56 * u))
                p.drawLine(QPointF(76 * u, 56 * u), QPointF(76 * u, 73 * u))
                p.setPen(Qt.NoPen)
                p.setBrush(branco)
                p.drawEllipse(r(57, 72, 8, 7))
                p.drawEllipse(r(69, 69, 8, 7))
            elif tipo == 'videos':
                selo('#8E44CF')
                p.setPen(Qt.NoPen)
                p.setBrush(branco)
                tri = QPainterPath()
                tri.moveTo(62 * u, 59 * u)
                tri.lineTo(78 * u, 68 * u)
                tri.lineTo(62 * u, 77 * u)
                tri.closeSubpath()
                p.drawPath(tri)
            elif tipo == 'trabalho':
                selo('#2B7CD3')
                p.drawRoundedRect(r(57, 58, 22, 15), 2 * u, 2 * u)
                p.drawLine(QPointF(63 * u, 79 * u), QPointF(73 * u, 79 * u))
        elif nome in ('disco', 'disco-sistema', 'disco-usb'):
            unidade(logo=(nome == 'disco-sistema'), usb=(nome == 'disco-usb'))
        elif nome == 'disco-rede':
            unidade(luz='#4A90E2')
            pena = QPen(QColor('#4A90E2'))
            pena.setWidthF(4 * u)
            p.setPen(pena)
            p.drawLine(QPointF(48 * u, 68 * u), QPointF(48 * u, 84 * u))
            p.drawLine(QPointF(30 * u, 84 * u), QPointF(66 * u, 84 * u))
        elif nome == 'computador':
            p.setPen(Qt.NoPen)
            p.setBrush(QColor('#4A4A4A'))
            p.drawRoundedRect(r(10, 16, 76, 52), 6 * u, 6 * u)
            g = QLinearGradient(0, 20 * u, 0, 64 * u)
            g.setColorAt(0, QColor('#5AB3FF'))
            g.setColorAt(1, QColor('#2563C9'))
            p.setBrush(g)
            p.drawRoundedRect(r(15, 21, 66, 42), 3 * u, 3 * u)
            p.setBrush(QColor('#8A8A8A'))
            p.drawRect(r(42, 68, 12, 10))
            p.drawRoundedRect(r(28, 78, 40, 5), 2 * u, 2 * u)
        elif nome == 'inicio':
            p.setPen(Qt.NoPen)
            p.setBrush(QColor('#4A90E2'))
            casa = QPainterPath()
            casa.moveTo(48 * u, 14 * u)
            casa.lineTo(86 * u, 46 * u)
            casa.lineTo(78 * u, 46 * u)
            casa.lineTo(78 * u, 82 * u)
            casa.lineTo(18 * u, 82 * u)
            casa.lineTo(18 * u, 46 * u)
            casa.lineTo(10 * u, 46 * u)
            casa.closeSubpath()
            p.drawPath(casa)
            p.setBrush(QColor('#FFD866'))
            p.drawRoundedRect(r(40, 56, 16, 26), 2 * u, 2 * u)
        elif nome in ('rede', 'servidor'):
            if nome == 'servidor':
                p.setPen(Qt.NoPen)
                for y in (16, 40, 64):
                    p.setBrush(QColor('#5F6B7A'))
                    p.drawRoundedRect(r(16, y, 64, 18), 4 * u, 4 * u)
                    p.setBrush(QColor('#3BD16F'))
                    p.drawEllipse(r(66, y + 6, 6, 6))
            else:
                pena = QPen(QColor('#4A90E2'))
                pena.setWidthF(5 * u)
                p.setPen(pena)
                p.setBrush(QColor(74, 144, 226, 50))
                p.drawEllipse(r(14, 14, 68, 68))
                p.setBrush(Qt.NoBrush)
                p.drawEllipse(r(32, 14, 32, 68))
                p.drawLine(QPointF(14 * u, 48 * u), QPointF(82 * u, 48 * u))
                p.drawLine(QPointF(20 * u, 31 * u), QPointF(76 * u, 31 * u))
                p.drawLine(QPointF(20 * u, 65 * u), QPointF(76 * u, 65 * u))
        elif nome == 'galeria':
            p.setPen(Qt.NoPen)
            p.setBrush(QColor('#1F9BDE'))
            p.drawRoundedRect(r(22, 14, 62, 50), 6 * u, 6 * u)
            p.setBrush(QColor('#7CC8F2'))
            p.drawRoundedRect(r(12, 30, 62, 50), 6 * u, 6 * u)
            p.setBrush(QColor('white'))
            mont = QPainterPath()
            mont.moveTo(18 * u, 74 * u)
            mont.lineTo(36 * u, 52 * u)
            mont.lineTo(48 * u, 64 * u)
            mont.lineTo(54 * u, 58 * u)
            mont.lineTo(68 * u, 74 * u)
            mont.closeSubpath()
            p.drawPath(mont)
        elif nome == 'lixeira':
            p.setPen(Qt.NoPen)
            p.setBrush(QColor('#9FB7CC'))
            p.drawRoundedRect(r(24, 26, 48, 58), 6 * u, 6 * u)
            p.setBrush(QColor('#7F97AC'))
            p.drawRoundedRect(r(18, 18, 60, 9), 3 * u, 3 * u)
            p.drawRoundedRect(r(40, 12, 16, 8), 2 * u, 2 * u)
        elif nome == 'ficheiro':
            pag = QPainterPath()
            pag.moveTo(22 * u, 10 * u)
            pag.lineTo(58 * u, 10 * u)
            pag.lineTo(76 * u, 28 * u)
            pag.lineTo(76 * u, 86 * u)
            pag.lineTo(22 * u, 86 * u)
            pag.closeSubpath()
            p.setPen(QPen(QColor('#9a9a9a'), 2 * u))
            p.setBrush(QColor('#fbfbfb'))
            p.drawPath(pag)
            dobra = QPainterPath()
            dobra.moveTo(58 * u, 10 * u)
            dobra.lineTo(58 * u, 28 * u)
            dobra.lineTo(76 * u, 28 * u)
            p.setBrush(QColor('#e3e3e3'))
            p.drawPath(dobra)
        elif nome == 'cofre':
            p.end()
            return Icones._cadeado(lado, '#E0A526')
        p.end()
        return img

    def requestImage(self, nome, tamanho, pedido):
        # desenhar grande e deixar o QML reduzir: nítido a 14 px e a 76 px
        lado = 96
        chave = nome.split('/')[0].split('?')[0]
        if chave.startswith('win:'):
            # as pastas vêm do tema do CarinaeOS (o modelo do Ubuntu, cinza-escuro e roxo), como no resto do
            # sistema; as desenhadas aqui ficam só para quando o tema não as tem
            tema = PASTAS_DO_TEMA.get(chave)
            if tema:
                ic = QIcon.fromTheme(tema)
                if not ic.isNull():
                    img = ic.pixmap(QSize(192, 192)).toImage()
                    if not img.isNull() and img.width() >= 96:
                        return img
            return self._win(chave, 192)

        # cadeado desenhado aqui (os temas não têm um fiável)
        if chave == 'cadeado':
            return self._cadeado(lado, '#c9a227')

        # etiqueta: "etq:COR:ICONE" -> ícone pintado com a cor da etiqueta
        if chave.startswith('etq:'):
            partes = chave.split(':')
            cor = '#' + (partes[1] if len(partes) > 1 else '888888')
            base = partes[2] if len(partes) > 2 and partes[2] else 'folder'
            ic = self._icone_base(base)
            if ic.isNull():
                return self._ponto(cor, lado)
            pix = ic.pixmap(QSize(lado, lado))
            if pix.isNull():
                return self._ponto(cor, lado)
            return self._tingir(pix.toImage().convertToFormat(QImage.Format_ARGB32), QColor(cor))

        ic = self._icone_base(chave)
        if ic.isNull():
            return self._win('win:ficheiro', 192)
        pix = ic.pixmap(QSize(lado, lado))
        img = pix.toImage()
        if img.isNull() or img.width() == 0:
            return QImage()
        mascara = img.convertToFormat(QImage.Format_ARGB32)
        if self._escuro_demais(mascara):
            img = self._tingir(mascara, QColor(self.TINTA))
        elif pedido.isValid() and (pedido.width() != img.width() or pedido.height() != img.height()):
            img = mascara.scaled(pedido, Qt.KeepAspectRatio, Qt.SmoothTransformation)
        else:
            img = mascara
        return img


CAB_PASTA = b'CARINAEOS-PASTA1'
CAB_ARQUI = b'CARINAEOS-ARQUI1'


class Arrasto(QQuickImageProvider):
    """A imagem que acompanha o rato ao arrastar (image://arrasto/<ícone>|<quantos>): o ícone do
    primeiro item e, com mais de um, uma bolinha com o número — como no Windows. Sem ela o Qt
    arrastava sem mostrar nada e o ficheiro só aparecia no destino."""

    def __init__(self, icones):
        super().__init__(QQuickImageProvider.Image)
        self.icones = icones

    def requestImage(self, ident, tamanho, pedido):
        ident = urllib.parse.unquote(ident)
        nome, _, n = ident.rpartition('|')
        try:
            n = int(n)
        except ValueError:
            nome, n = ident, 1
        lado = 72
        img = QImage(lado, lado, QImage.Format_ARGB32)
        img.fill(Qt.transparent)
        p = QPainter(img)
        p.setRenderHint(QPainter.Antialiasing, True)
        p.setRenderHint(QPainter.SmoothPixmapTransform, True)
        # fundo suave por trás do ícone, para se ver em qualquer janela
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(30, 26, 40, 170))
        p.drawRoundedRect(QRectF(4, 4, lado - 8, lado - 8), 12, 12)
        try:
            ic = self.icones.requestImage(nome or 'text-x-generic', None, QSize(48, 48))
        except Exception:
            ic = QImage()
        if ic is not None and not ic.isNull():
            p.drawImage(QRectF(12, 12, lado - 24, lado - 24), ic)
        if n > 1:
            p.setBrush(QColor('#ff6f91'))
            p.drawEllipse(QRectF(lado - 30, 0, 30, 30))
            p.setPen(QColor('white'))
            f = p.font()
            f.setBold(True)
            f.setPixelSize(15 if n < 100 else 11)
            p.setFont(f)
            p.drawText(QRectF(lado - 30, 0, 30, 30), Qt.AlignCenter, str(n) if n < 1000 else '999+')
        p.end()
        return img


class Miniaturas(QQuickImageProvider):
    """Miniaturas reais de fotos (e de vídeos, se houver ffmpegthumbnailer)."""
    LADO = 200

    def __init__(self):
        super().__init__(QQuickImageProvider.Image)
        base = os.environ.get('XDG_CACHE_HOME') or os.path.join(HOME, '.cache')
        self.dir = os.path.join(base, 'carinaeos/miniaturas')
        try:
            os.makedirs(self.dir, exist_ok=True)
        except OSError:
            self.dir = ''

    def _gerar(self, caminho):
        ext = os.path.splitext(caminho)[1].lower()
        if ext in IMAGENS:
            leitor = QImageReader(caminho)
            leitor.setAutoTransform(True)
            tam = leitor.size()
            if tam.isValid():
                leitor.setScaledSize(tam.scaled(QSize(self.LADO, self.LADO), Qt.KeepAspectRatio))
            return leitor.read()
        if ext in VIDEOS:
            return self._do_video(caminho)
        return QImage()

    def _do_video(self, caminho):
        if not shutil.which('ffmpegthumbnailer'):
            return QImage()
        destino = os.path.join(self.dir, 'v.tmp.png')
        try:
            subprocess.run(['ffmpegthumbnailer', '-i', caminho, '-s', str(self.LADO),
                            '-o', destino], capture_output=True, timeout=30)
            return QImage(destino)
        except Exception:
            return QImage()

    def requestImage(self, ident, tamanho, pedido):
        import hashlib
        import urllib.parse
        caminho = urllib.parse.unquote(ident)
        if not self.dir or not os.path.isfile(caminho):
            return QImage()
        try:
            st = os.stat(caminho)
        except OSError:
            return QImage()
        chave = hashlib.md5(('%s|%d|%d' % (caminho, st.st_mtime_ns, st.st_size)).encode()).hexdigest()
        cache = os.path.join(self.dir, chave + '.png')
        if not os.path.exists(cache):
            img = self._gerar(caminho)
            if img.isNull():
                return QImage()
            img.save(cache)
        return QImage(cache)


# ---- «O que mudou?» e «Entrada» (05/12/2026) -----------------------------------------------------------------
# Tudo fica neste PC, em ~/.local/share/carinaeos/documentos. Desligar sem desinstalar:
# echo nao > ~/.config/carinaeos/documentos-tempo   (ou no menu Ver → «Mostrar o que mudou nas pastas»)
DADOS_TEMPO = os.path.join(HOME, '.local/share/carinaeos/documentos')
TEMPO_CFG = os.path.join(HOME, '.config/carinaeos/documentos-tempo')
TEMPO_IGNORAR = {'node_modules', '.git', '__pycache__', '.cache', 'target', 'build', 'dist', '.venv', 'venv'}
TEMPO_SISTEMA = ('/proc', '/sys', '/dev', '/run', '/tmp', '/var/tmp')
TEMPO_MAX = 3000                  # pastas com mais itens do que isto não se comparam (seria lento e só ruído)
PARCIAIS = ('.crdownload', '.part', '.partial', '.tmp', '.download', '.opdownload', '.!qb')
ENTRADA_DIAS = 7                  # na primeira vez, a Entrada mostra o que chegou nos últimos 7 dias


def tempo_ligado():
    try:
        with open(TEMPO_CFG, encoding='utf-8') as f:
            return f.read().strip() != 'nao'
    except OSError:
        return True


def _plural(n, um, varios):
    return '%d %s' % (n, um if n == 1 else varios)


def comparar_retratos(antes, agora):
    """antes/agora: {nome: [tamanho, mtime, inode, pasta]} -> novos, alterados, apagados, renomeados [(velho, novo)]"""
    so_antes = {n: v for n, v in antes.items() if n not in agora}
    so_agora = {n: v for n, v in agora.items() if n not in antes}
    # mudar de nome mantém o inode, o tamanho e a data; só o inode não chega (o disco reaproveita o
    # inode de um ficheiro apagado para um novo)
    por_inode = {(v[2], v[0], v[1]): n for n, v in so_antes.items() if v[2]}
    renomeados = []
    for n, v in list(so_agora.items()):
        velho = por_inode.get((v[2], v[0], v[1])) if v[2] else None
        if velho and velho in so_antes:
            renomeados.append((velho, n))
            del so_antes[velho]
            del so_agora[n]
    alterados = [n for n, v in agora.items() if n in antes and not v[3]
                 and (v[0] != antes[n][0] or v[1] != antes[n][1])]
    return sorted(so_agora), sorted(alterados), sorted(so_antes), sorted(renomeados)


ENTRADA_HIST = os.path.join(DADOS_TEMPO, 'entrada-historico.json')
ENTRADA_HIST_MAX = 1000
_hist_trinco = threading.Lock()


def _lugar_amigavel(p):
    """/home/leo/Documentos/Orçamentos → Documentos/Orçamentos; /media/juntos/DISKMIX/X → DISKMIX/X"""
    p = (p or '').rstrip('/')
    if p == HOME:
        return 'Pasta pessoal'
    if p.startswith(HOME + '/'):
        return p[len(HOME) + 1:]
    if p.startswith('/media/juntos/'):
        return p[len('/media/juntos/'):]
    return p


def entrada_historico_ler():
    try:
        with open(ENTRADA_HIST, encoding='utf-8') as f:
            h = json.load(f)
        return h if isinstance(h, list) else []
    except (OSError, ValueError):
        return []


def entrada_historico_juntar(registos):
    """registos: [dict(nome, de, para, acao, caminho)] — junta-lhes a data e hora e guarda (os mais recentes primeiro)"""
    if not registos:
        return
    agora = time.time()
    with _hist_trinco:
        h = entrada_historico_ler()
        for r in registos:
            r = dict(r)
            r['quando'] = agora
            h.insert(0, r)
        del h[ENTRADA_HIST_MAX:]
        try:
            os.makedirs(os.path.dirname(ENTRADA_HIST), exist_ok=True)
            tmp = ENTRADA_HIST + '.tmp'
            with open(tmp, 'w', encoding='utf-8') as o:
                json.dump(h, o, ensure_ascii=False)
            os.replace(tmp, ENTRADA_HIST)
        except OSError:
            pass


# Todos os movimentos feitos pelo Documentos (copiar, transferir, apagar): o «O que mudou?» usa-os para dizer de
# onde veio e para onde foi cada ficheiro, com dia e hora. Só neste PC; os últimos 5000.
MOVIMENTOS = os.path.join(DADOS_TEMPO, 'movimentos.json')
MOVIMENTOS_MAX = 5000
DEPURACAO = os.path.join(DADOS_TEMPO, 'depuracao.log')


def movimentos_ler():
    try:
        with open(MOVIMENTOS, encoding='utf-8') as f:
            m = json.load(f)
        return m if isinstance(m, list) else []
    except (OSError, ValueError):
        return []


def movimentos_juntar(registos):
    """registos: [dict(nome, nome_antes, de, para, acao)] com caminhos completos; junta a data e hora"""
    if not registos:
        return
    agora = time.time()
    with _hist_trinco:
        m = movimentos_ler()
        for r in registos:
            r = dict(r)
            r['quando'] = agora
            m.insert(0, r)
        del m[MOVIMENTOS_MAX:]
        try:
            os.makedirs(os.path.dirname(MOVIMENTOS), exist_ok=True)
            tmp = MOVIMENTOS + '.tmp'
            with open(tmp, 'w', encoding='utf-8') as o:
                json.dump(m, o, ensure_ascii=False)
            os.replace(tmp, MOVIMENTOS)
        except OSError:
            pass


def depurar(texto):
    """notas para perceber problemas (só o último meio mega fica)"""
    try:
        os.makedirs(os.path.dirname(DEPURACAO), exist_ok=True)
        if os.path.exists(DEPURACAO) and os.path.getsize(DEPURACAO) > 512 * 1024:
            os.replace(DEPURACAO, DEPURACAO + '.1')
        with open(DEPURACAO, 'a', encoding='utf-8') as f:
            f.write('%s %s\n' % (time.strftime('%d/%m %H:%M:%S'), texto))
    except OSError:
        pass


def _quando_txt(t):
    try:
        q = time.localtime(float(t))
    except (TypeError, ValueError):
        return ''
    hoje = time.localtime()
    dia = 'hoje' if q[:3] == hoje[:3] else time.strftime('%d/%m/%Y', q)
    return '%s às %s' % (dia, time.strftime('%H:%M', q))


# ---- Cofre aberto (06/12/2026): o que se abre lá dentro fecha e volta a trancar quando se fecha o Cofre ----
# A sessão é deste processo (os dois painéis partilham-na). As senhas dos ficheiros abertos ficam SÓ em memória,
# enquanto o Cofre estiver aberto, para os voltar a trancar sem perguntar; ao fechar são esquecidas.
COFRE_SLICE = 'carinae-cofre.slice'
COFRE_ABERTOS = os.path.join(os.environ.get('XDG_DATA_HOME', os.path.join(HOME, '.local/share')),
                             'carinaeos/cofre-abertos.json')     # sem senhas: só para não sair da lista
COFRE_SESSAO = dict(aberto=False, desde=0.0, itens=[], proxy=None, flatpaks=[], apps=0)   # itens: dict(chave, trancado, aberto, senha)
_cofre_trinco = threading.Lock()


def cofre_marcas():
    try:
        with open(COFRE_ABERTOS, encoding='utf-8') as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def cofre_marcas_gravar(d):
    try:
        os.makedirs(os.path.dirname(COFRE_ABERTOS), exist_ok=True)
        tmp = COFRE_ABERTOS + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as o:
            json.dump(d, o, ensure_ascii=False)
        os.replace(tmp, COFRE_ABERTOS)
    except OSError:
        pass


# ---- Escudo de DNS: o que entra no Cofre como página web fica também bloqueado no Escudo (para todo o sistema) ----
ESCUDO_SOCK = '/run/carinaeos-escudo.sock'


def escudo_pedir(pedido):
    """fala com o Escudo (uma linha JSON); devolve o dicionário da resposta, ou dict(erro=…)"""
    import socket as _s
    try:
        c = _s.socket(_s.AF_UNIX, _s.SOCK_STREAM)
        c.settimeout(8)
        c.connect(ESCUDO_SOCK)
        c.sendall((json.dumps(pedido) + '\n').encode())
        dados = b''
        while not dados.endswith(b'\n'):
            p = c.recv(65536)
            if not p:
                break
            dados += p
        c.close()
        return json.loads(dados.decode() or '{}')
    except Exception as e:
        return dict(erro='o Escudo não respondeu (%s)' % e)


# ---- Cofre: fechar sozinho (Sim/Não; 10, 30 ou 60 min desde que abriu) — fecha sempre ao bloquear o ecrã ou suspender
COFRE_CONF = os.path.join(os.environ.get('XDG_CONFIG_HOME', os.path.join(HOME, '.config')), 'carinaeos-cofre.json')
COFRE_MINUTOS = (10, 30, 60)


def cofre_conf_ler():
    c = dict(fecharSozinho=False, minutos=30)
    try:
        with open(COFRE_CONF, encoding='utf-8') as f:
            c.update(json.load(f))
    except (OSError, ValueError):
        pass
    if c.get('minutos') not in COFRE_MINUTOS:
        c['minutos'] = 30
    c['fecharSozinho'] = bool(c.get('fecharSozinho'))
    return c


def cofre_conf_gravar(c):
    try:
        os.makedirs(os.path.dirname(COFRE_CONF), exist_ok=True)
        tmp = COFRE_CONF + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as f:
            json.dump(c, f, ensure_ascii=False, indent=1)
        os.replace(tmp, COFRE_CONF)
    except OSError as e:
        depurar('cofre: não gravei %s: %s' % (COFRE_CONF, e))


# ---- páginas do Cofre: horário de acesso (o Escudo deixa-as abrir em todo o computador só nessas horas)
DIAS_CURTOS = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom']


def hora_valida(t):
    m = re.match(r'^\s*(\d{1,2})[:h.](\d{2})\s*$', t or '')
    if not m or int(m.group(1)) > 23 or int(m.group(2)) > 59:
        return ''
    return '%02d:%02d' % (int(m.group(1)), int(m.group(2)))


def horario_texto(h):
    if not h or not h.get('abre'):
        return ''
    dias = sorted(set(h.get('dias') or range(7)))
    if dias == list(range(7)):
        q = 'todos os dias'
    elif dias == list(range(5)):
        q = 'seg a sex'
    elif dias == [5, 6]:
        q = 'fins de semana'
    else:
        q = ', '.join(DIAS_CURTOS[d] for d in dias)
    return 'abre das %s às %s (%s)' % (h['abre'], h['fecha'], q)


def horario_livre_agora(h, agora=None):
    """igual ao do Escudo: está dentro do horário de acesso?"""
    if not h or not h.get('abre'):
        return False
    t = time.localtime(agora)
    a = int(h['abre'][:2]) * 60 + int(h['abre'][3:])
    f = int(h['fecha'][:2]) * 60 + int(h['fecha'][3:])
    m, d = t.tm_hour * 60 + t.tm_min, t.tm_wday
    dias = set(h.get('dias') or range(7))
    if a < f:
        return d in dias and a <= m < f
    return (m >= a and d in dias) or (m < f and (d - 1) % 7 in dias)     # passa da meia-noite


def dominio_de(url):
    from urllib.parse import urlsplit
    u = url.strip()
    if '://' not in u:
        u = 'https://' + u
    h = (urlsplit(u).hostname or '').lower().strip('.')
    return h[4:] if h.startswith('www.') else h


# ---- o navegador do Cofre resolve os nomes por um caminho só dele (o Escudo continua a bloquear o resto) -----
# Um proxy SOCKS5 local (só 127.0.0.1) que pergunta o DNS diretamente a servidores públicos; o Chrome do Cofre
# usa-o e não resolve nada sozinho. Corre enquanto o Cofre está aberto.
DNS_PUBLICOS = ('1.1.1.1', '9.9.9.9', '8.8.8.8')


def resolver_direto(nome):
    import socket as _s, random
    if re.match(r'^\d+\.\d+\.\d+\.\d+$', nome):
        return nome
    ident = random.randint(0, 65535)
    q = struct.pack('>HHHHHH', ident, 0x0100, 1, 0, 0, 0)
    for parte in nome.rstrip('.').split('.'):
        q += bytes([len(parte)]) + parte.encode('idna')
    q += b'\x00' + struct.pack('>HH', 1, 1)
    for srv in DNS_PUBLICOS:
        try:
            s = _s.socket(_s.AF_INET, _s.SOCK_DGRAM)
            s.settimeout(3)
            s.sendto(q, (srv, 53))
            r, _ = s.recvfrom(4096)
            s.close()
            if struct.unpack('>H', r[:2])[0] != ident:
                continue
            an = struct.unpack('>H', r[6:8])[0]
            i = 12
            while r[i]:                      # saltar a pergunta
                i += r[i] + 1
            i += 5
            for _ in range(an):
                if r[i] & 0xC0 == 0xC0:
                    i += 2
                else:
                    while r[i]:
                        i += r[i] + 1
                    i += 1
                tipo, _cl, _ttl, tam = struct.unpack('>HHIH', r[i:i + 10])
                i += 10
                if tipo == 1 and tam == 4:
                    return '.'.join(str(b) for b in r[i:i + 4])
                i += tam
        except Exception:
            continue
    return None


class ProxyCofre:
    def __init__(self):
        import socket as _s
        self.s = _s.socket(_s.AF_INET, _s.SOCK_STREAM)
        self.s.setsockopt(_s.SOL_SOCKET, _s.SO_REUSEADDR, 1)
        self.s.bind(('127.0.0.1', 0))
        self.s.listen(64)
        self.porta = self.s.getsockname()[1]
        self.vivo = True
        threading.Thread(target=self._aceitar, daemon=True).start()

    def parar(self):
        self.vivo = False
        try:
            self.s.close()
        except OSError:
            pass

    def _aceitar(self):
        while self.vivo:
            try:
                c, _ = self.s.accept()
            except OSError:
                return
            threading.Thread(target=self._tratar, args=(c,), daemon=True).start()

    @staticmethod
    def _ler(c, n):
        d = b''
        while len(d) < n:
            p = c.recv(n - len(d))
            if not p:
                raise OSError('fechou')
            d += p
        return d

    def _tratar(self, c):
        import socket as _s
        try:
            v, n = self._ler(c, 2)
            self._ler(c, n)
            c.sendall(b'\x05\x00')
            _v, cmd, _r, at = self._ler(c, 4)
            if at == 1:
                host = '.'.join(str(b) for b in self._ler(c, 4))
            elif at == 3:
                host = self._ler(c, self._ler(c, 1)[0]).decode()
            else:
                c.sendall(b'\x05\x08\x00\x01' + b'\x00' * 6)
                return
            porta = struct.unpack('>H', self._ler(c, 2))[0]
            ip = resolver_direto(host) if cmd == 1 else None
            if not ip:
                c.sendall(b'\x05\x04\x00\x01' + b'\x00' * 6)
                return
            d = _s.create_connection((ip, porta), timeout=15)
            d.settimeout(None)
            c.sendall(b'\x05\x00\x00\x01' + b'\x00' * 6)

            def tubo(a, b):
                try:
                    while True:
                        x = a.recv(65536)
                        if not x:
                            break
                        b.sendall(x)
                except OSError:
                    pass
                finally:
                    for k in (a, b):
                        try:
                            k.shutdown(_s.SHUT_RDWR)
                        except OSError:
                            pass
            threading.Thread(target=tubo, args=(d, c), daemon=True).start()
            tubo(c, d)
        except Exception:
            try:
                c.close()
            except OSError:
                pass


COFRE_WEB = os.path.join(os.environ.get('XDG_DATA_HOME', os.path.join(HOME, '.local/share')), 'carinaeos/cofre-web.json')
COFRE_PERFIL = '.var/app/com.google.Chrome/carinae-cofre'      # perfil do Chrome do Cofre (dentro do HOME)


def cofre_web_ler():
    try:
        with open(COFRE_WEB, encoding='utf-8') as f:
            d = json.load(f)
        return [p for p in d if isinstance(p, dict) and p.get('url')] if isinstance(d, list) else []
    except (OSError, ValueError):
        return []


def cofre_web_gravar(lista):
    os.makedirs(os.path.dirname(COFRE_WEB), exist_ok=True)
    tmp = COFRE_WEB + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as o:
        json.dump(lista, o, ensure_ascii=False, indent=1)
    os.replace(tmp, COFRE_WEB)


# ---- apps trancadas (as do Cadeado) ----
PASTAS_APPS = [os.path.join(HOME, '.local/share/applications'), os.path.join(HOME, '.local/share/flatpak/exports/share/applications'),
               '/var/lib/flatpak/exports/share/applications', '/usr/local/share/applications', '/usr/share/applications']


def _ler_desktop(f):
    d = {}
    try:
        with open(f, encoding='utf-8', errors='replace') as x:
            dentro = False
            for l in x:
                l = l.strip()
                if l.startswith('['):
                    dentro = l == '[Desktop Entry]'
                elif dentro and '=' in l:
                    k, v = l.split('=', 1)
                    d.setdefault(k.strip(), v.strip())
    except OSError:
        pass
    return d


def app_trancada_info(app_id):
    """nome, ícone e o comando ORIGINAL (sem o pedido de senha do Cadeado) de uma app trancada"""
    achados = [os.path.join(p, app_id) for p in PASTAS_APPS if os.path.isfile(os.path.join(p, app_id))]
    if not achados:
        return None
    e = _ler_desktop(achados[0])
    cmd = e.get('X-CarinaeOS-Cadeado-Exec', '')
    if not cmd or cmd.startswith('carinaeos-cadeado'):
        for f in achados[1:]:                 # a cópia do sistema tem o comando de verdade
            x = _ler_desktop(f).get('Exec', '')
            if x and not x.startswith('carinaeos-cadeado'):
                cmd = x
                break
    if not cmd:
        x = e.get('Exec', '')
        cmd = '' if x.startswith('carinaeos-cadeado') else x
    icone = e.get('Icon', '')
    return dict(id=app_id, nome=e.get('Name[pt_BR]') or e.get('Name[pt]') or e.get('Name') or app_id, icone=icone,
                comando=cmd, site=e.get('X-CarinaeOS-Site', ''))


# ---- perfil do navegador do Cofre CIFRADO (gocryptfs): com o Cofre fechado só existe o "<perfil>.cifrado";
# ao entrar no Cofre monta-se com a chave tirada da senha (carinaeos-cadeado chave-cofre); ao fechar, desmonta.
_perfil_trinco = threading.Lock()


def _gocryptfs(args, chave, timeout=60):
    return subprocess.run(['gocryptfs', '-q', '-passfile', '/dev/stdin'] + args, input=chave, text=True,
                          capture_output=True, timeout=timeout)


def perfil_cofre_montar(chave):
    """monta o perfil cifrado em COFRE_PERFIL; na 1.ª vez cria-o e passa para lá o perfil que já existia"""
    if not shutil.which('gocryptfs') or not chave:
        return False
    perfil = os.path.join(HOME, COFRE_PERFIL)
    cifra = perfil + '.cifrado'
    with _perfil_trinco:
        try:
            if os.path.ismount(perfil):
                return True
            if not os.path.isfile(os.path.join(cifra, 'gocryptfs.conf')):
                os.makedirs(cifra, exist_ok=True)
                r = _gocryptfs(['-init', cifra], chave)
                if r.returncode != 0:
                    depurar('cofre: gocryptfs -init falhou: %s' % r.stderr.strip())
                    return False
                depurar('cofre: perfil cifrado criado em %s' % cifra)
            # o que estiver na pasta (o perfil de antes, sem cifra): vai para dentro do cifrado e sai do disco
            antigo = ''
            if os.path.isdir(perfil) and os.listdir(perfil):
                antigo = perfil + '.a-cifrar'
                os.rename(perfil, antigo)
            os.makedirs(perfil, exist_ok=True)
            r = _gocryptfs([cifra, perfil], chave)
            if r.returncode != 0:
                depurar('cofre: gocryptfs não montou (%d): %s' % (r.returncode, r.stderr.strip()))
                if antigo:
                    os.rmdir(perfil)
                    os.rename(antigo, perfil)
                return False
            if antigo:
                c = subprocess.run(['cp', '-a', antigo + '/.', perfil + '/'], capture_output=True, text=True)
                if c.returncode == 0:
                    shutil.rmtree(antigo, ignore_errors=True)
                    depurar('cofre: o perfil de antes passou para o cifrado (e saiu do disco sem cifra)')
                else:
                    depurar('cofre: não consegui copiar o perfil de antes (%s); fica em %s' % (c.stderr.strip(), antigo))
            depurar('cofre: perfil cifrado aberto')
            return True
        except Exception as e:
            depurar('cofre: perfil cifrado: %s' % e)
            return False


def perfil_cofre_fechar():
    perfil = os.path.join(HOME, COFRE_PERFIL)
    with _perfil_trinco:
        if not os.path.ismount(perfil):
            return
        for i in range(10):
            fu = shutil.which('fusermount3') or shutil.which('fusermount') or 'fusermount'
            if subprocess.run([fu, '-u', perfil], capture_output=True).returncode == 0:
                depurar('cofre: perfil cifrado fechado')
                return
            time.sleep(0.5)                                  # o navegador ainda está a sair
        subprocess.run([fu, '-u', '-z', perfil], capture_output=True)
        depurar('cofre: perfil cifrado fechado (à força: estava ocupado)')


def lancar_no_cofre(cmd):
    """corre num grupo do sistema próprio do Cofre (fechar o Cofre fecha-o inteiro)"""
    if shutil.which('systemd-run'):
        cmd = ['systemd-run', '--user', '--scope', '--slice=' + COFRE_SLICE, '--collect', '--quiet', '--'] + cmd
    # CARINAE_COFRE=1: o Gravidade tira estas janelas das capturas de ecrã e gravações (as apps flatpak saem do grupo,
    # mas levam o ambiente)
    subprocess.Popen(cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     env=dict(os.environ, CARINAE_COFRE='1'))


class Arquivos(QObject):
    mudou = Signal()
    listaMudou = Signal()        # só quando a lista de itens muda (não a cada clique na seleção)
    navMudou = Signal()          # só quando a barra lateral muda de facto
    tamanhoMudou = Signal()
    areaMudou = Signal()          # a área de transferência mudou (o "Colar" de todas as janelas reage)
    caminhoMudou = Signal()
    aviso = Signal(str)
    temaMudou = Signal()
    pedeSenha = Signal(int, str)
    sistemaMudou = Signal()
    velocidadePronta = Signal(str)
    escolhaPedida = Signal(str)   # modo salvar: um ficheiro clicado passa o nome para a caixa "Nome"

    # a lista de itens: cada vez que é trocada avisa o QML pelo listaMudou. O aspeto Finder usa a
    # propriedade "lista" (que só muda aqui) em vez de "itens" (que muda a cada clique, pelo mudou):
    # assim as vistas não se refazem inteiras, com as miniaturas todas, a cada seleção.
    @property
    def _itens(self):
        return self.__dict__.get('_itens_v', [])

    @_itens.setter
    def _itens(self, v):
        self.__dict__['_itens_v'] = v
        try:
            self.listaMudou.emit()
        except RuntimeError:
            pass

    @Property('QVariantList', notify=listaMudou)
    def lista(self):
        return self._itens

    # a barra lateral: calculada no máximo uma vez por pausa (e não a cada clique) e só avisa se mudou
    @Property('QVariantList', notify=navMudou)
    def navLeve(self):
        return self._nav_cache

    def _pedir_nav(self):
        self._nav_relogio.start()

    def _refazer_nav(self):
        try:
            nova = self.navegacao
        except Exception:
            return
        if nova != self._nav_cache:
            self._nav_cache = nova
            self.navMudou.emit()

    def _medir_rede(self, ponto):
        """O espaço de uma partilha de rede: medido em segundo plano (um servidor lento não prende a janela)."""
        self._uso_rede_t[ponto] = time.time()

        def medir():
            self._uso_rede[ponto] = uso_de(ponto)
            self._uso_rede_curto[ponto] = curto_de(ponto)
            QMetaObject.invokeMethod(self, '_navDeFundo', Qt.QueuedConnection)
        threading.Thread(target=medir, daemon=True).start()

    @Slot()
    def _navDeFundo(self):
        self._pedir_nav()

    def __init__(self):
        super().__init__()
        self._uso_rede, self._uso_rede_t, self._uso_rede_curto = {}, {}, {}
        self._nav_cache = []
        self._nav_relogio = QTimer(self)
        self._nav_relogio.setSingleShot(True)
        self._nav_relogio.setInterval(250)
        self._nav_relogio.timeout.connect(self._refazer_nav)
        self._caminho = HOME
        self._itens = []
        self._filtro = ""
        self._leituras = {}
        self._tarefas = {}
        self._historico = []
        self._pos = -1
        self._etq = self._ler_etiquetas()
        self._locais, self._etiquetas, self._discos = self._ler_locais()
        self._cfg = os.path.join(HOME, '.config/carinaeos/arquivos.json')
        self._modo = 'detalhes'
        self._escuro, self._versao = self._ler_cfg()
        self._ordem = 'nome'
        self._crescente = True
        self._ocultos = False
        self._selecao = []
        self._redes = self._ler_redes()
        self._sistema = dict(volume=0.0, mudo=False, redeLigada=False, redeTexto='—',
                             redeTipo='ethernet', wifi=False, velocidade='')
        self._copiados = []
        self._recortados = False
        self._iniciar_win()
        # a pasta aberta atualiza-se sozinha quando algo muda nela (um ficheiro novo pelo terminal, uma cópia
        # noutro programa…). inotify: não gasta nada enquanto nada muda. Nas pastas de rede não se vigia.
        self._vigia = QFileSystemWatcher(self)
        self._vigia.directoryChanged.connect(lambda _c: self._mudouNoDisco(300))
        self._vigia.fileChanged.connect(lambda _c: self._mudouNoDisco(1500))   # um ficheiro a crescer
        self._vigia_relogio = QTimer(self)
        self._vigia_relogio.setSingleShot(True)
        self._vigia_relogio.timeout.connect(self._recarregarSozinho)
        self._filtro_escolha = int((ESCOLHER or {}).get('filtro') or 0)
        self.entrar('carinae:inicio')
        self.mudou.connect(self._pedir_nav)
        self._refazer_nav()

    # ---- aparência (claro/escuro) -------------------------------------------
    def _ler_cfg(self):
        try:
            with open(self._cfg, encoding='utf-8') as f:
                d = json.load(f)
            escuro = d.get('tema', 'escuro') != 'claro'
        except Exception:
            escuro = True
        Icones.TINTA = '#e8e8ea' if escuro else '#3a3a3a'
        try:
            with open(self._cfg, encoding='utf-8') as f:
                d = json.load(f)
            self._modo = d.get('modo', 'detalhes')
            self._tam = int(d.get('tamanho', 64))
        except Exception:
            self._modo = 'detalhes'
            self._tam = 64
        return escuro, (1 if escuro else 0)

    def _gravar_cfg(self):
        try:
            os.makedirs(os.path.dirname(self._cfg), exist_ok=True)
            with open(self._cfg, 'w', encoding='utf-8') as f:
                json.dump({'tema': 'escuro' if self._escuro else 'claro', 'modo': self._modo,
                           'painel': getattr(self, '_painel', False), 'tamanho': getattr(self, '_tam', 64)}, f)
        except Exception:
            pass

    # o tamanho dos ícones na vista Ícones (o "zoom" da barra de baixo, Ctrl+mais/menos)
    @Property(int, notify=tamanhoMudou)
    def tamIcone(self):
        return max(24, min(160, getattr(self, '_tam', 64)))

    @Slot(int)
    def definirTamIcone(self, v):
        v = max(24, min(160, int(v)))
        if v != getattr(self, '_tam', 64):
            self._tam = v
            self._gravar_cfg()
            self.tamanhoMudou.emit()

    @Property(bool, notify=temaMudou)
    def escuro(self):
        return self._escuro

    @Property(int, notify=temaMudou)
    def versaoTema(self):
        return self._versao

    @Slot()
    def alternarTema(self):
        self._escuro = not self._escuro
        self._versao += 1
        Icones.TINTA = '#e8e8ea' if self._escuro else '#3a3a3a'
        self._gravar_cfg()
        self.temaMudou.emit()

    # ---- barra lateral -------------------------------------------------------
    def _ler_locais(self):
        pastas = [
            ('Início', HOME, 'user-home'),
            ('Documentos', os.path.join(HOME, 'Documentos'), 'folder-documents'),
            ('Downloads', os.path.join(HOME, 'Downloads'), 'folder-download'),
            ('Imagens', os.path.join(HOME, 'Imagens'), 'folder-pictures'),
            ('Música', os.path.join(HOME, 'Músicas'), 'folder-music'),
            ('Vídeos', os.path.join(HOME, 'Vídeos'), 'folder-videos'),
            ('Área de trabalho', os.path.join(HOME, 'Área de trabalho'), 'user-desktop'),
        ]
        locais = [dict(nome=n, caminho=c, icone=i) for n, c, i in pastas if os.path.isdir(c)]
        etiquetas = []
        tipos = {}
        try:
            with open('/proc/mounts', encoding='utf-8', errors='replace') as f:
                for linha in f:
                    campos = linha.split()
                    if len(campos) >= 3:
                        tipos[campos[1]] = campos[2]
        except OSError:
            pass
        discos = [dict(nome='Sistema de ficheiros', caminho='/', icone='drive-harddisk',
                       ligado=True, rede=False)]
        for raiz in ('/mnt', '/media'):
            if os.path.isdir(raiz):
                for n in sorted(os.listdir(raiz)):
                    p = os.path.join(raiz, n)
                    if p not in tipos:      # só o que está montado (lido do /proc/mounts, sem lá ir)
                        continue
                    if True:
                        fs = tipos.get(p, '')
                        remoto = fs in ('cifs', 'smb3', 'nfs', 'nfs4', 'fuse.sshfs')
                        discos.append(dict(nome=n, caminho=p,
                                           icone='network-server' if remoto else 'drive-harddisk',
                                           ligado=True, rede=remoto))
        return locais, etiquetas, discos

    # ---- propriedades --------------------------------------------------------
    @Property(str, notify=caminhoMudou)
    def caminho(self):
        return self._caminho

    @Property('QVariantList', notify=mudou)
    def itens(self):
        return self._itens

    @Property(str, constant=True)
    def casa(self):
        return HOME

    @Property('QVariantList', notify=mudou)
    def lateral(self):
        """Barra lateral inteira numa lista (títulos + itens), para rolar como um todo."""
        saida = [dict(titulo='Acesso rápido')]
        saida += [dict(nome=l['nome'], caminho=l['caminho'], icone=l['icone']) for l in self._locais]
        saida.append(dict(titulo='Cofre'))
        saida.append(dict(nome='Cofre', cofre=True, caminho='', icone='cadeado',
                          temCoisas=os.path.isdir(self.COFRE) and bool(os.listdir(self.COFRE))
                          if os.path.isdir(self.COFRE) else False))
        if self._etq:
            saida += [dict(titulo='Etiquetas')]
            for i, e in enumerate(self._etq):
                cor = (e.get('cor') or '#95a5a6').lstrip('#')
                saida.append(dict(nome=e['nome'], caminho=self._pasta_etq(e['nome']),
                                  icone='etq:%s:%s' % (cor, e.get('icone') or 'folder'),
                                  etiqueta=True, etqIndice=i, padrao=bool(e.get('padrao'))))
        saida.append(dict(nome='Nova etiqueta…', acao='novaEtiqueta', icone='list-add'))
        saida += [dict(titulo='Rede')]
        if True:
            for i, r in enumerate(self._redes):
                ponto = self._ponto_gvfs(r.get('url', ''))
                ligado = bool(ponto) and gvfs_ligado(ponto)
                saida.append(dict(nome=r.get('nome') or r['url'], rede=True, redeIndice=i,
                                  caminho=ponto if ligado else '',
                                  url=r.get('url', ''), ligado=ligado,
                                  icone='network-server' if ligado else 'folder-remote'))
        saida.append(dict(nome='Adicionar servidor…', acao='adicionarRede', icone='list-add'))
        saida += [dict(titulo='Este computador')]
        saida += [dict(nome=l['nome'], caminho=l['caminho'], icone=l['icone'],
                       ligado=l.get('ligado', False), rede=l.get('rede', False)) for l in self._discos]
        return saida

    @Property('QVariantList', constant=True)
    def locais(self):
        return self._locais

    @Property('QVariantList', constant=True)
    def discos(self):
        return self._discos

    @Property(bool, notify=mudou)
    def podeVoltar(self):
        return self._pos > 0

    @Property(bool, notify=mudou)
    def podeAvancar(self):
        return self._pos < len(self._historico) - 1

    @Property(str, notify=mudou)
    def resumo(self):
        n = len(self._itens)
        return "%d item" % n if n == 1 else "%d itens" % n

    # ---- navegação -----------------------------------------------------------
    @Slot(str)
    def entrar(self, caminho):
        caminho = (caminho or HOME).strip()
        if caminho.startswith('smb://') or caminho.startswith('\\\\'):
            url = self._para_smb(caminho)
            ponto = self._ponto_gvfs(url)
            if ponto and gvfs_ligado(ponto):
                caminho = ponto
            else:
                partes = [x for x in url[6:].split('/') if x]
                if len(partes) == 1:
                    self.explorarServidor(partes[0], '', '', '')
                else:
                    self.mapearRede(url, '', '', '', '', False)
                return
        if caminho.startswith('carinae:'):
            if caminho not in self.PAGINAS:
                return
            self._caminho = caminho
            self._filtro = ''
            self._selecao = []
            if self._historico[self._pos:self._pos + 1] != [caminho]:
                self._historico = self._historico[:self._pos + 1] + [caminho]
                self._pos = len(self._historico) - 1
            self._listar()
            self.caminhoMudou.emit()
            return
        marca('abrir %s' % caminho)
        caminho = os.path.abspath(os.path.expanduser(caminho))
        if not e_rede(caminho) and not os.path.isdir(caminho):      # na rede vê-se ao ler, fora da janela
            self.aviso.emit("Não consigo abrir: %s" % caminho)
            return
        self._caminho = caminho
        self._filtro = ""
        self._selecao = []
        if self._historico[self._pos:self._pos + 1] != [caminho]:
            self._historico = self._historico[:self._pos + 1] + [caminho]
            self._pos = len(self._historico) - 1
        self._listar()
        self.caminhoMudou.emit()

    @Slot()
    def voltar(self):
        if self._pos > 0:
            self._pos -= 1
            self._caminho = self._historico[self._pos]
            self._listar()
            self.caminhoMudou.emit()

    @Slot()
    def avancar(self):
        if self._pos < len(self._historico) - 1:
            self._pos += 1
            self._caminho = self._historico[self._pos]
            self._listar()
            self.caminhoMudou.emit()

    @Slot()
    def subir(self):
        c = self._caminho
        if c.startswith('carinae:'):
            if c != 'carinae:inicio':
                self.entrar('carinae:inicio')
            return
        m = self.migalhas
        if len(m) >= 2:
            self.entrar(m[-2]['caminho'])
        elif c != '/':
            self.entrar(os.path.dirname(c.rstrip('/')) or '/')
        else:
            self.entrar('carinae:computador')

    @Slot()
    def recarregar(self):
        self._listar()

    @Slot(str)
    def filtrar(self, texto):
        self._filtro = (texto or '').strip().lower()
        self._listar(self._lido_de())

    # ---- pastas de rede: lidas à parte, para a janela nunca ficar presa à espera do servidor (17/12) ------
    def _lido_de(self):
        """A última leitura desta pasta de rede (filtrar e ordenar não voltam a perguntar ao servidor)."""
        lido = getattr(self, '_lido_rede', None)
        return lido[1] if lido and lido[0] == self._caminho and e_rede(self._caminho) else None

    def _pedir_leitura(self, c):
        n = self._leitura_n = getattr(self, '_leitura_n', 0) + 1
        self._leitura_pendente = True
        if getattr(self, '_listado', None) != c:
            self._listado, self._itens, self._selecao, self._lido_rede = c, [], [], None
            self.mudou.emit()
        try:
            no_cofre = set(self._ler_cofre())
        except Exception:
            no_cofre = set()

        def ler():
            try:
                r = (c, ler_pasta_rede(c, no_cofre, self._esta_trancado), '')
            except PermissionError:
                r = (c, [], 'Sem permissão para ler esta pasta')
            except OSError:
                r = (c, [], 'Não consigo abrir: %s' % c)
            self._leituras[n] = r
            try:
                QMetaObject.invokeMethod(self, '_leituraPronta', Qt.QueuedConnection, Q_ARG(int, n))
            except RuntimeError:
                pass                        # a janela fechou entretanto
        threading.Thread(target=ler, daemon=True).start()

        def demora(txt):
            if self._leitura_pendente and self._leitura_n == n:
                self.aviso.emit(txt)
        QTimer.singleShot(1000, self, lambda: demora('A ler a pasta de rede…'))
        QTimer.singleShot(20000, self, lambda: demora('A pasta de rede não está a responder'))

    @Slot(int)
    def _leituraPronta(self, n):
        r = self._leituras.pop(n, None)
        if r is None or n != self._leitura_n:
            return                          # já se pediu outra
        self._leitura_pendente = False
        if r[0] != self._caminho:
            self._por_selecionar, self._por_renomear = None, False
            return                          # entretanto mudou-se de pasta
        if r[2]:
            self.aviso.emit(r[2])
        self._lido_rede = (r[0], r[1])
        nome, self._por_selecionar = getattr(self, '_por_selecionar', None), None
        renomear, self._por_renomear = getattr(self, '_por_renomear', False), False
        self._listar(r[1])
        if nome:
            self.selecionarPorNome(nome)
            if renomear:
                self.pedeRenomear.emit()

    # ---- pastas de rede: apagar, mudar o nome e criar também fora da janela (17/12) -----------------------
    def _em_rede(self, onde, titulo, tarefa):
        """Faz a tarefa à parte. Ela devolve (avisos, nome a escolher no fim ou None, abrir o campo do nome?)."""
        pasta = self._caminho
        n = self._tarefa_n = getattr(self, '_tarefa_n', 0) + 1
        tranca = TRANCAS_REDE.setdefault(disco_de(onde), threading.Lock())
        self._tarefas[n] = None

        def correr():
            with tranca:
                try:
                    r = tarefa()
                except Exception as e:
                    r = (['Falhou: %s' % (getattr(e, 'strerror', None) or e)], None, False)
            self._tarefas[n] = (pasta,) + r
            try:
                QMetaObject.invokeMethod(self, '_fimRede', Qt.QueuedConnection, Q_ARG(int, n))
            except RuntimeError:
                pass                        # a janela fechou entretanto
        threading.Thread(target=correr, daemon=True).start()

        def demora(txt):
            if n in self._tarefas:
                self.aviso.emit(txt)
        QTimer.singleShot(1000, self, lambda: demora(titulo + '…'))
        QTimer.singleShot(20000, self, lambda: demora('A pasta de rede não está a responder'))

    @Slot(int)
    def _fimRede(self, n):
        pasta, avisos, nome, renomear = self._tarefas.pop(n)
        for a in avisos:
            self.aviso.emit(a)
        if pasta != self._caminho:
            return                          # já se está noutra pasta
        self._lido_rede = None
        if nome:
            self._por_selecionar, self._por_renomear = nome, renomear
        self._listar()

    def _apagar_rede(self, alvos, permanente):
        entrada = self._caminho == 'carinae:entrada'
        fora = set(alvos)
        self._itens = [i for i in self._itens if i['caminho'] not in fora]       # saem já da vista; se falhar, voltam
        self._selecao = []
        self.mudou.emit()

        def tarefa():
            avisos, feitos, sem_lixo = [], [], False
            for c in alvos:
                nome = os.path.basename(c.rstrip('/'))
                try:
                    if na_lixeira(c):
                        apagar_da_lixeira(c)
                    elif permanente:
                        if os.path.isdir(c) and not os.path.islink(c):
                            shutil.rmtree(c)
                        else:
                            os.remove(c)
                    else:
                        r = subprocess.run(['gio', 'trash', c], capture_output=True, text=True, timeout=120,
                                           env=dict(os.environ, LC_ALL='C'))
                        if r.returncode:
                            e = r.stderr.strip()
                            if 'support' in e or 'trash' in e.lower():
                                sem_lixo = True
                                continue
                            raise OSError(0, e.rsplit(': ', 1)[-1] or 'o gio não conseguiu')
                    feitos.append(c)
                except subprocess.TimeoutExpired:
                    avisos.append('Não consegui apagar %s: a rede não respondeu' % nome)
                except Exception as e:
                    avisos.append('Não consegui apagar %s: %s' % (nome, getattr(e, 'strerror', None) or e))
            if sem_lixo:
                avisos.append('Esta pasta de rede não tem Lixeira. Para apagar de vez: Shift+Del')
            if feitos:
                acao = 'Apagado de vez' if permanente else 'Para o Lixo'
                movimentos_juntar([dict(nome=os.path.basename(c.rstrip('/')), nome_antes=os.path.basename(c.rstrip('/')),
                                        de=os.path.dirname(c.rstrip('/')), para='', acao=acao) for c in feitos])
                if entrada:
                    entrada_historico_juntar([dict(nome=os.path.basename(c), de=_lugar_amigavel(os.path.dirname(c)),
                                                   para='' if permanente else 'Lixo', caminho='', acao=acao) for c in feitos])
            return avisos, None, False
        onde = next(c for c in alvos if e_rede(c))
        self._em_rede(onde, 'A apagar %s' % ('%d itens' % len(alvos) if len(alvos) > 1 else os.path.basename(alvos[0])), tarefa)

    def _criar_rede(self, nomes, fazer, renomear, falha):
        """nomes: os nomes a tentar, por ordem (o primeiro livre é o que fica)."""
        pasta = self._caminho

        def tarefa():
            nome = next(x for x in nomes if not os.path.lexists(os.path.join(pasta, x)))
            try:
                fazer(os.path.join(pasta, nome))
            except OSError as e:
                return ['%s: %s' % (falha, e.strerror or e)], None, False
            return [], nome, renomear
        self._em_rede(pasta, 'A criar', tarefa)

    def _listar(self, lido=None):
        if not self._caminho.startswith('carinae:'):
            if lido is None and e_rede(self._caminho):
                self._pedir_leitura(self._caminho)
                return
        self._leitura_pendente = False
        self._listado = self._caminho
        if self._caminho.startswith('carinae:'):
            self._base_visita = None        # saiu da pasta: ao voltar compara com o que lá estava
            self._mudancas = {}
            if self._caminho not in ('carinae:pesquisa', 'carinae:galeria', 'carinae:servidor'):
                self._itens = []
            self._carregar_pagina()
            self.mudou.emit()
            return
        # manter o Cofre em dia mesmo que o desbloqueio tenha sido feito noutro programa
        try:
            self._sincronizar_cofre()
        except Exception:
            pass
        itens = []
        info = {e[0]: e[1:] for e in lido} if lido is not None else None      # (pasta de rede, já lida)
        try:
            nomes = list(info) if info is not None else \
                sorted(os.listdir(self._caminho),
                       key=lambda n: (not os.path.isdir(os.path.join(self._caminho, n)), n.lower()))
        except PermissionError:
            self.aviso.emit("Sem permissão para ler esta pasta")
            nomes = []
        padroes = self._padroes_escolha()
        lento = info is not None or self._fs_lento(os.path.realpath(self._caminho))
        no_cofre = set()
        if lento and info is None:
            try:
                no_cofre = set(self._ler_cofre())
            except Exception:
                no_cofre = set()
        for nome in nomes:
            if nome.startswith('.') and not self._ocultos:
                continue          # ocultos: só com Ctrl+H
            if self._filtro and self._filtro not in nome.lower():
                continue
            p = os.path.join(self._caminho, nome)
            try:
                if info is not None:
                    pasta, st, trancado = info[nome]
                else:
                    pasta = os.path.isdir(p)
                    st = os.stat(p)
            except OSError:
                continue
            if ESCOLHER and not pasta:
                if ESCOLHER.get('pastas') or ESCOLHER['modo'] == 'salvar-varios':
                    continue      # a escolher uma pasta: os ficheiros não interessam
                if padroes and not any(fnmatch.fnmatch(nome.lower(), x) for x in padroes):
                    continue
            if info is None:
                trancado = self._esta_trancado(p, ler=not lento or p in no_cofre)
            if info is None and trancado and not pasta:
                try:
                    with open(p, 'rb') as f:
                        pasta = f.read(16).startswith(CAB_PASTA)
                except OSError:
                    pass
            itens.append(dict(
                nome=(nome[:-len('.trancado')] if trancado and nome.endswith('.trancado') else nome),
                caminho=p,
                pasta=pasta,
                icone=icone_de(p, pasta),
                tipo=nome_tipo(p, pasta),
                tamanho='' if pasta else tamanho_legivel(st.st_size),
                tamanhoNum=0 if pasta else st.st_size,
                data=time.strftime('%d/%m/%Y %H:%M', time.localtime(st.st_mtime)),
                dataNum=st.st_mtime,
                miniatura=(not pasta) and os.path.splitext(nome)[1].lower() in (IMAGENS | VIDEOS),
                video=os.path.splitext(nome)[1].lower() in VIDEOS,
                trancado=trancado,
                etiquetas=self._tags_do_item(p, atributos=not lento),
            ))
        if self._ordem == 'tamanho':
            itens.sort(key=lambda i: i['tamanhoNum'], reverse=not self._crescente)
        elif self._ordem == 'data':
            itens.sort(key=lambda i: i['dataNum'], reverse=not self._crescente)
        elif self._ordem == 'tipo':
            itens.sort(key=lambda i: (i['tipo'].lower(), i['nome'].lower()), reverse=not self._crescente)
        else:
            itens.sort(key=lambda i: (not i['pasta'], i['nome'].lower()), reverse=not self._crescente)
        try:
            itens = self._atualizar_mudancas(itens)
        except Exception as e:          # o «O que mudou?» nunca pode impedir de ver a pasta
            print('documentos: o que mudou falhou: %s' % e, file=sys.stderr)
            self._mudancas = {}
        self._itens = itens
        if self._selecao:
            self._selecao = [i for i in self._selecao if i < len(itens)]
        self._vigiar(itens)
        self.mudou.emit()

    # ---- a pasta aberta atualiza-se sozinha ---------------------------------------------------------
    @Slot()
    def verificarPasta(self):
        """A janela voltou a ficar ativa: se a pasta mudou entretanto (e a vigia não deu por isso), relê-a."""
        c = self._caminho
        if c.startswith('carinae:') or e_rede(c):
            return
        try:
            m = os.stat(c).st_mtime_ns
        except OSError:
            return
        if m != getattr(self, '_mtime_listado', None):
            self._recarregarSozinho()

    def _vigiar(self, itens):
        try:
            self._mtime_listado = None if self._caminho.startswith('carinae:') or e_rede(self._caminho) \
                else os.stat(self._caminho).st_mtime_ns
        except OSError:
            self._mtime_listado = None
        antigos = self._vigia.directories() + self._vigia.files()
        if antigos:
            self._vigia.removePaths(antigos)
        c = self._caminho
        if c.startswith('carinae:') or e_rede(c):
            return
        # a pasta (ficheiros que aparecem, saem ou mudam de nome) e os ficheiros dela (um que esteja a crescer,
        # como uma ISO a ser juntada); numa pasta enorme só a pasta, para não gastar vigias do sistema
        caminhos = [c] + ([i['caminho'] for i in itens if not i['pasta']] if len(itens) <= 400 else [])
        self._vigia.addPaths(caminhos)

    def _mudouNoDisco(self, espera):
        # junta as mudanças seguidas numa só leitura; um ficheiro a crescer só relê a cada 1,5 s, mas um
        # ficheiro que aparece, sai ou muda de nome (a pasta mudou) não fica à espera desse 1,5 s
        r = self._vigia_relogio
        if not r.isActive() or r.remainingTime() > espera:
            r.start(espera)

    def _recarregarSozinho(self):
        if self._caminho == 'carinae:entrada':
            self._listar()
            return
        if self._caminho.startswith('carinae:'):
            return
        nomes = [self._itens[i]['nome'] for i in self._selecao if 0 <= i < len(self._itens)]
        self._listar()
        if nomes:
            self._selecao = [i for i, it in enumerate(self._itens) if it['nome'] in nomes]
            self.mudou.emit()

    # ---- etiquetas (nome, cor e ícone próprios) --------------------------------
    ETQ_CFG = os.path.join(HOME, '.config/carinaeos/arquivos-etiquetas.json')
    # as 5 etiquetas padrão: podem mudar de nome e de cor, mas não se apagam (marcadas com "padrao")
    CORES_ETQ_PADRAO = [('Vermelho', '#e74c3c'), ('Amarelo', '#f1c40f'), ('Verde', '#2ecc71'),
                        ('Azul', '#3498db'), ('Roxo', '#9b59b6')]
    # as cores para escolher numa etiqueta nova ou ao editar
    CORES_ETQ = ['#e74c3c', '#e67e22', '#f1c40f', '#2ecc71', '#1abc9c', '#3498db', '#9b59b6', '#e84393', '#95a5a6']

    def _ler_etiquetas(self):
        lista = None
        try:
            with open(self.ETQ_CFG, encoding='utf-8') as f:
                dados = json.load(f)
            if isinstance(dados, list):
                lista = [e for e in dados if isinstance(e, dict) and e.get('nome')]
        except Exception:
            pass
        if lista is not None:
            # as padrão estão sempre lá (as listas antigas não tinham a marca: reconhecem-se pelo nome)
            if not any(e.get('padrao') for e in lista):
                nomes = {n.lower(): n for n, _ in self.CORES_ETQ_PADRAO}
                for e in lista:
                    if e['nome'].lower() in nomes:
                        e['padrao'] = True
                existentes = {e['nome'].lower() for e in lista}
                for n, cor in self.CORES_ETQ_PADRAO:
                    if n.lower() not in existentes:
                        lista.append(dict(nome=n, cor=cor, icone='folder', padrao=True))
                self._etq = lista
                self._gravar_etiquetas()
            return lista
        # primeira vez: as 5 padrão, e as pastas que já existam em ~/Etiquetas
        saida = [dict(nome=n, cor=cor, icone='folder', padrao=True) for n, cor in self.CORES_ETQ_PADRAO]
        pasta = os.path.join(HOME, 'Etiquetas')
        if os.path.isdir(pasta):
            for n in sorted(os.listdir(pasta)):
                if os.path.isdir(os.path.join(pasta, n)) and n.lower() not in {e['nome'].lower() for e in saida}:
                    saida.append(dict(nome=n, cor='#95a5a6', icone='folder'))
        return saida

    def _gravar_etiquetas(self):
        try:
            os.makedirs(os.path.dirname(self.ETQ_CFG), exist_ok=True)
            with open(self.ETQ_CFG, 'w', encoding='utf-8') as f:
                json.dump(self._etq, f, ensure_ascii=False, indent=1)
        except Exception:
            pass

    def _pasta_etq(self, nome):
        return os.path.join(HOME, 'Etiquetas', nome)

    @Property('QVariantList', notify=mudou)
    def etiquetas(self):
        return [dict(nome=e['nome'], cor=e.get('cor', '#95a5a6'), icone=e.get('icone', 'folder'),
                     caminho=self._pasta_etq(e['nome']), padrao=bool(e.get('padrao'))) for e in self._etq]

    @Property('QVariantList', constant=True)
    def coresEtiquetas(self):
        return self.CORES_ETQ

    @Slot(str, str, str)
    def criarEtiqueta(self, nome, cor, icone):
        nome = (nome or '').strip()
        if not nome:
            self.aviso.emit('A etiqueta precisa de um nome')
            return
        if any(e['nome'].lower() == nome.lower() for e in self._etq):
            self.aviso.emit('Já existe uma etiqueta com esse nome')
            return
        try:
            os.makedirs(self._pasta_etq(nome), exist_ok=True)
        except OSError:
            pass
        self._etq.append(dict(nome=nome, cor=cor or '#95a5a6', icone=icone or 'folder'))
        self._gravar_etiquetas()
        self.mudou.emit()
        self.aviso.emit('Etiqueta criada: %s' % nome)

    @Slot(int, str, str, str)
    def mudarEtiqueta(self, indice, nome, cor, icone):
        if not (0 <= indice < len(self._etq)):
            return
        antigo = self._etq[indice]['nome']
        novo = (nome or '').strip() or antigo
        if novo != antigo:
            if any(e['nome'].lower() == novo.lower() for e in self._etq):
                self.aviso.emit('Já existe uma etiqueta com esse nome')
                return
            try:
                origem, destino = self._pasta_etq(antigo), self._pasta_etq(novo)
                if os.path.isdir(origem):
                    os.rename(origem, destino)
            except OSError as e:
                self.aviso.emit('Não consegui renomear a pasta: %s' % e.strerror)
        self._etq[indice] = dict(nome=novo, cor=cor or self._etq[indice].get('cor', '#95a5a6'),
                                 icone=icone or self._etq[indice].get('icone', 'folder'),
                                 padrao=bool(self._etq[indice].get('padrao')))
        self._gravar_etiquetas()
        self.mudou.emit()
        self.aviso.emit('Etiqueta atualizada: %s' % novo)

    @Slot(int)
    def removerEtiqueta(self, indice):
        if not (0 <= indice < len(self._etq)):
            return
        if self._etq[indice].get('padrao'):
            self.aviso.emit('As etiquetas padrão não se apagam (pode mudar-lhes o nome e a cor)')
            return
        nome = self._etq.pop(indice)['nome']
        # a pasta da etiqueta só tem atalhos para os ficheiros etiquetados: sai também (os ficheiros ficam)
        pasta = self._pasta_etq(nome)
        try:
            if os.path.isdir(pasta) and all(os.path.islink(os.path.join(pasta, n)) for n in os.listdir(pasta)):
                for n in os.listdir(pasta):
                    os.unlink(os.path.join(pasta, n))
                os.rmdir(pasta)
        except OSError:
            pass
        self._gravar_etiquetas()
        self.mudou.emit()
        self.aviso.emit('Etiqueta apagada: %s (os ficheiros ficaram)' % nome)

    # ---- etiquetar ficheiros e pastas -----------------------------------------
    def _link_etq(self, nome_etq, caminho):
        pasta = self._pasta_etq(nome_etq)
        try:
            os.makedirs(pasta, exist_ok=True)
            destino = os.path.join(pasta, os.path.basename(caminho))
            if not os.path.lexists(destino):
                os.symlink(caminho, destino)
        except OSError:
            pass

    @Slot(int, int)
    def etiquetar(self, indice, etqIndice):
        if not (0 <= indice < len(self._itens)) or not (0 <= etqIndice < len(self._etq)):
            return
        caminho = self._itens[indice]['caminho']
        nome = self._etq[etqIndice]['nome']
        try:
            atuais = os.getxattr(caminho, 'user.xdg.tags').decode().split(',')
            atuais = [a for a in atuais if a]
        except Exception:
            atuais = []
        if nome not in atuais:
            atuais.append(nome)
        try:
            os.setxattr(caminho, 'user.xdg.tags', ','.join(atuais).encode())
        except Exception:
            pass   # em NTFS/exFAT não há xattrs: a ligação na pasta da etiqueta resolve
        self._link_etq(nome, caminho)
        self.aviso.emit('Etiquetado: %s → %s' % (os.path.basename(caminho), nome))

    @Slot(int)
    def removerEtiquetasDoItem(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        try:
            os.removexattr(caminho, 'user.xdg.tags')
        except Exception:
            pass
        for e in self._etq:
            lig = os.path.join(self._pasta_etq(e['nome']), os.path.basename(caminho))
            if os.path.islink(lig):
                try:
                    os.unlink(lig)
                except OSError:
                    pass
        self.aviso.emit('Etiquetas removidas de %s' % os.path.basename(caminho))

    # ---- Cofre: tudo o que está trancado, num só lugar ------------------------
    COFRE = os.path.join(os.environ.get('XDG_DATA_HOME', os.path.join(HOME, '.local/share')),
                         'carinaeos/cofre')
    COFRE_JSON = os.path.join(os.environ.get('XDG_DATA_HOME', os.path.join(HOME, '.local/share')),
                              'carinaeos/cofre.json')

    def _ler_cofre(self):
        try:
            with open(self.COFRE_JSON, encoding='utf-8') as f:
                d = json.load(f)
            return d if isinstance(d, dict) else {}
        except Exception:
            return {}

    def _gravar_cofre(self, d):
        try:
            os.makedirs(os.path.dirname(self.COFRE_JSON), exist_ok=True)
            with open(self.COFRE_JSON, 'w', encoding='utf-8') as f:
                json.dump(d, f, ensure_ascii=False, indent=1)
        except Exception:
            pass

    def _link_cofre(self, caminho):
        try:
            os.makedirs(self.COFRE, exist_ok=True)
            destino = os.path.join(self.COFRE, os.path.basename(caminho))
            if os.path.lexists(destino):
                return
            os.symlink(caminho, destino)
        except OSError:
            pass

    def _deslink_cofre(self, caminho):
        destino = os.path.join(self.COFRE, os.path.basename(caminho))
        try:
            if os.path.islink(destino):
                os.unlink(destino)
        except OSError:
            pass

    def _sincronizar_cofre(self):
        """O Cofre mostra exatamente o que está trancado agora."""
        d = self._ler_cofre()
        mudou = False
        abertos = cofre_marcas()
        for caminho in list(d.keys()):
            if caminho in abertos:          # aberto pelo Cofre agora: volta a trancar quando o Cofre fechar
                continue
            if not os.path.exists(caminho) or not self._esta_trancado(caminho):
                self._deslink_cofre(caminho)
                # ao destrancar, as etiquetas voltam ao original
                info = d.pop(caminho, {}) or {}
                alvo = caminho
                if os.path.exists(alvo) and info.get('tags'):
                    try:
                        os.setxattr(alvo, 'user.xdg.tags', ','.join(info['tags']).encode())
                    except Exception:
                        pass
                    for nome in info['tags']:
                        self._link_etq(nome, alvo)
                mudou = True
            else:
                self._link_cofre(caminho)
        if mudou:
            self._gravar_cofre(d)
        return d

    @Slot()
    def abrirCofre(self):
        """O Cofre é sempre fechado: pede a senha (fora da interface) antes de abrir."""
        import threading
        if COFRE_SESSAO['aberto']:          # já aberto nesta sessão: entra sem perguntar outra vez
            self.entrar(self.COFRE)
            return

        def pedir():
            try:
                # "chave-cofre": pede a senha e, se certa, devolve a chave do perfil cifrado do navegador do Cofre
                r = subprocess.run(['carinaeos-cadeado', 'chave-cofre', 'Cofre do CarinaeOS',
                                    'Esta pasta está protegida. Escreve a senha para entrar.'],
                                   capture_output=True, text=True, timeout=300)
                ok = r.returncode == 0
                chave = r.stdout.strip() if ok else ''
                if ok and not re.fullmatch(r'[0-9a-f]{64}', chave):
                    chave = ''
                COFRE_SESSAO['chave_nova'] = chave
            except Exception:
                ok = False
            if ok:
                QMetaObject.invokeMethod(self, '_entrarNoCofre', Qt.QueuedConnection)
            else:
                QMetaObject.invokeMethod(self, '_cofreFechado', Qt.QueuedConnection)

        threading.Thread(target=pedir, daemon=True).start()

    def ao_sair(self):
        """chamado quando o Documentos fecha: o Cofre fecha e tranca tudo antes de sair"""
        if COFRE_SESSAO['aberto']:
            try:
                self._cofre_fechar_agora()
            except Exception as e:
                depurar('cofre: ao sair falhou: %s' % e)

    @Slot()
    def _cofreFechado(self):
        self.aviso.emit('Cofre fechado')

    @Slot()
    def _entrarNoCofre(self):
        with _cofre_trinco:
            if not COFRE_SESSAO['aberto']:
                COFRE_SESSAO.update(aberto=True, desde=time.time(), itens=[], flatpaks=[], apps=0,
                                    chave=COFRE_SESSAO.pop('chave_nova', '') or None)
        self._sincronizar_cofre()
        if COFRE_SESSAO.get('chave'):
            threading.Thread(target=perfil_cofre_montar, args=(COFRE_SESSAO['chave'],), daemon=True).start()
        threading.Thread(target=self._cofre_procurar, daemon=True).start()
        # as páginas do Cofre têm de estar bloqueadas no Escudo (repara se alguma ficou de fora)
        def garantir():
            for p in cofre_web_ler():
                if p.get('escudo', True) and p.get('dominio'):
                    escudo_pedir(dict(acao='bloquear', dominio=p['dominio']))
                    h = p.get('horario') or {}
                    escudo_pedir(dict(acao='horario', dominio=p['dominio'], abre=h.get('abre', ''),
                                      fecha=h.get('fecha', ''), dias=h.get('dias', [])))
        threading.Thread(target=garantir, daemon=True).start()
        try:
            os.makedirs(self.COFRE, exist_ok=True)
        except OSError:
            pass
        self.entrar(self.COFRE)

    # ---- sessão do Cofre -----------------------------------------------------------------------------------
    def _no_cofre(self, caminho):
        """está no Cofre ou dentro de uma pasta aberta pelo Cofre?"""
        if not caminho or caminho.startswith('carinae:'):
            return False
        c = os.path.abspath(caminho)
        raizes = [os.path.abspath(self.COFRE)] + [os.path.abspath(i['aberto']) for i in COFRE_SESSAO['itens']]
        return any(c == r or c.startswith(r + '/') for r in raizes)

    def _cofre_procurar(self):
        """junta ao Cofre os ficheiros trancados ("*.trancado") que ainda lá não estão (trancados por outro caminho)"""
        try:
            conhecidos = set(self._ler_cofre().keys())
            novos = []
            for raiz in (HOME, '/media/juntos'):
                if not os.path.isdir(raiz):
                    continue
                r = subprocess.run(['find', raiz, '-xdev', '(', '-name', '.*', '-prune', ')', '-o', '-type', 'f',
                                    '-name', '*.trancado', '-print'], capture_output=True, text=True, timeout=120)
                for p in r.stdout.splitlines():
                    if p and p not in conhecidos and self._esta_trancado(p):
                        novos.append(p)
            for p in novos:
                self._registar_no_cofre(p, True, [])
            if novos:
                depurar('cofre: encontrados %d trancados fora da lista: %s' % (len(novos), novos[:5]))
                QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)
        except Exception as e:
            depurar('cofre: procurar falhou: %s' % e)

    @Property('QVariantMap', notify=mudou)
    def cofre(self):
        s = COFRE_SESSAO
        c = cofre_conf_ler()
        return dict(aberto=s['aberto'], desde=s['desde'], abertos=len(s['itens']) + s.get('apps', 0),
                    fecharSozinho=c['fecharSozinho'], minutos=c['minutos'],
                    fechaEm=(s['desde'] + c['minutos'] * 60) if (s['aberto'] and c['fecharSozinho']) else 0,
                    nomes=[os.path.basename(i['aberto']) for i in s['itens']],
                    aqui=bool(s['aberto'] and self._no_cofre(self._caminho)))

    def _cofre_abrir(self, trancado):
        """pede a senha do ficheiro, decifra-o e abre-o no grupo do Cofre; a senha fica em memória para o voltar a
        trancar quando o Cofre fechar"""
        nome = os.path.basename(trancado)
        if nome.endswith('.trancado'):
            nome = nome[:-len('.trancado')]

        def trabalhar():
            erro = ''
            for _ in range(5):
                try:
                    r = subprocess.run(['carinaeos-pedir-senha', '--titulo', 'Abrir “%s”' % nome, '--mensagem',
                                        'Senha deste ficheiro. Volta a ficar trancado quando fechar o Cofre.',
                                        '--botao', 'Abrir'] + (['--erro', erro] if erro else []),
                                       capture_output=True, text=True, timeout=600)
                except Exception as e:
                    QMetaObject.invokeMethod(self, '_avisoSeguro', Qt.QueuedConnection, Q_ARG(str, 'Não consegui pedir a senha: %s' % e))
                    return
                if r.returncode != 0 or not r.stdout:
                    return                                  # cancelou
                senha = r.stdout[:-1] if r.stdout.endswith('\n') else r.stdout
                a = subprocess.run(['carinaeos-cadeado', 'abrir-silencioso', trancado], input=senha + '\n',
                                   capture_output=True, text=True, timeout=1800)
                if a.returncode == 2:
                    erro = 'Senha incorreta. Tente outra vez.'
                    continue
                if a.returncode != 0 or not a.stdout.strip():
                    QMetaObject.invokeMethod(self, '_avisoSeguro', Qt.QueuedConnection,
                                             Q_ARG(str, 'Não consegui abrir: %s' % (a.stderr.strip() or 'erro')))
                    return
                aberto = a.stdout.strip().splitlines()[-1]
                chave = trancado          # a chave no cofre.json é o caminho trancado
                with _cofre_trinco:
                    COFRE_SESSAO['itens'].append(dict(chave=chave, trancado=trancado, aberto=aberto, senha=senha))
                    m = cofre_marcas(); m[chave] = aberto; cofre_marcas_gravar(m)
                self._deslink_cofre(trancado)
                self._link_cofre(aberto)
                depurar('cofre: aberto %s' % aberto)
                if os.path.isdir(aberto):
                    QMetaObject.invokeMethod(self, '_entrarSeguro', Qt.QueuedConnection, Q_ARG(str, aberto))
                else:
                    lancar_no_cofre(['xdg-open', aberto])
                    QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)
                return

        threading.Thread(target=trabalhar, daemon=True).start()

    # ---- Cofre → Apps (as apps trancadas no Cadeado) ----
    @Property('QVariantList', notify=mudou)
    def cofreApps(self):
        try:
            with open(os.path.join(HOME, '.config/carinaeos-cadeado.json'), encoding='utf-8') as f:
                ids = json.load(f).get('apps', [])
        except (OSError, ValueError):
            ids = []
        r = []
        for i in ids:
            a = app_trancada_info(i)
            if a:
                ic = a['icone']
                a['imagem'] = ('file://' + ic) if ic.startswith('/') else ('image://icones/' + ic if ic else '')
                r.append(a)
        return r

    @Slot(str)
    def cofreAbrirApp(self, app_id):
        import shlex
        if not COFRE_SESSAO['aberto']:
            return
        a = app_trancada_info(app_id)
        if not a or not a['comando']:
            self.aviso.emit('Não encontrei como abrir esta app')
            return
        cmd = [p.replace('%%', '%') for p in shlex.split(a['comando']) if not (p.startswith('%') and len(p) == 2)]
        if len(cmd) >= 3 and cmd[0] == 'flatpak' and cmd[1] == 'run':
            fp = next((p for p in cmd[2:] if not p.startswith('-')), '')
            try:
                ja = subprocess.run(['flatpak', 'ps', '--columns=application'], capture_output=True, text=True, timeout=10).stdout.split()
            except Exception:
                ja = []
            if fp and fp not in ja and fp not in COFRE_SESSAO['flatpaks']:
                COFRE_SESSAO['flatpaks'].append(fp)        # só a fechamos com o Cofre se foi o Cofre que a abriu
        lancar_no_cofre(cmd)
        COFRE_SESSAO['apps'] = COFRE_SESSAO.get('apps', 0) + 1
        depurar('cofre: app %s → %s' % (app_id, cmd))
        self.aviso.emit('A abrir %s no Cofre' % a['nome'])
        self.mudou.emit()

    @Slot()
    def cofreEscolherApps(self):
        def trabalhar():
            try:
                subprocess.run(['carinaeos-cadeado', 'aplicativos'], timeout=3600)
            except Exception:
                pass
            QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)
        threading.Thread(target=trabalhar, daemon=True).start()

    # ---- Cofre: fechar sozinho ----
    @Slot(bool)
    def cofreFecharSozinho(self, sim):
        c = cofre_conf_ler(); c['fecharSozinho'] = bool(sim); cofre_conf_gravar(c)
        depurar('cofre: fechar sozinho = %s (%d min)' % (c['fecharSozinho'], c['minutos']))
        self.mudou.emit()

    @Slot(int)
    def cofreMinutos(self, minutos):
        if minutos not in COFRE_MINUTOS:
            return
        c = cofre_conf_ler(); c['minutos'] = minutos; cofre_conf_gravar(c)
        self.mudou.emit()

    def cofre_fechar_sozinho(self, motivo, depois=None):
        """fecha o Cofre sem ninguém carregar no botão (tempo, ecrã bloqueado, suspensão)"""
        if not COFRE_SESSAO['aberto'] or getattr(self, '_a_fechar_cofre', False):
            if depois:
                depois()
            return
        self._a_fechar_cofre = True
        depurar('cofre: a fechar sozinho (%s)' % motivo)
        if self._no_cofre(self._caminho):
            self.entrar('carinae:inicio')

        def trabalhar():
            try:
                falhas = self._cofre_fechar_agora()
            except Exception as e:
                falhas = [str(e)]
            self._a_fechar_cofre = False
            if depois:
                depois()
            txt = ('Cofre fechado sozinho (%s): tudo trancado de novo' % motivo if not falhas else
                   'Cofre fechado sozinho (%s), mas não consegui trancar: %s' % (motivo, '; '.join(falhas)))
            QMetaObject.invokeMethod(self, '_avisoSeguro', Qt.QueuedConnection, Q_ARG(str, txt))
            QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)
        threading.Thread(target=trabalhar, daemon=True).start()

    # ---- Cofre → Páginas web (nome + endereço; bloqueadas no Escudo; só abrem no navegador do Cofre) ----
    @Property('QVariantList', notify=mudou)
    def cofreWeb(self):
        lista = cofre_web_ler()
        for p in lista:
            h = p.get('horario') or {}
            p['horarioTexto'] = horario_texto(h)
            p['livreAgora'] = horario_livre_agora(h)
            p['abre'] = h.get('abre', ''); p['fecha'] = h.get('fecha', '')
            p['dias'] = list(h.get('dias') or range(7))
        return lista

    @Slot(int, str, str, 'QVariantList')
    def cofreWebHorario(self, i, abre, fecha, dias):
        """horário de acesso de uma página (abre vazio = sem horário: bloqueada sempre fora do Cofre)"""
        lista = cofre_web_ler()
        if not COFRE_SESSAO['aberto'] or not (0 <= i < len(lista)):
            return
        p = lista[i]
        if abre.strip():
            a, f = hora_valida(abre), hora_valida(fecha)
            ds = sorted({int(d) for d in (dias or []) if 0 <= int(d) <= 6})
            if not a or not f:
                self.aviso.emit('Escreva as horas assim: 18:00')
                return
            if a == f:
                self.aviso.emit('A hora de abrir e a de fechar não podem ser iguais')
                return
            if not ds:
                self.aviso.emit('Escolha pelo menos um dia')
                return
            p['horario'] = dict(abre=a, fecha=f, dias=ds)
            pedido = dict(acao='horario', dominio=p['dominio'], abre=a, fecha=f, dias=ds)
        else:
            p.pop('horario', None)
            pedido = dict(acao='horario', dominio=p['dominio'], abre='')
        cofre_web_gravar(lista)
        r = escudo_pedir(pedido)
        depurar('cofre: horário %s → %s (Escudo: %s)' % (p['dominio'], p.get('horario'), r.get('erro', 'ok')))
        if r.get('erro'):
            self.aviso.emit('Horário guardado no Cofre, mas o Escudo não o aceitou: %s' % r['erro'])
        else:
            self.aviso.emit('«%s»: %s' % (p['nome'], horario_texto(p.get('horario')) or 'sem horário, só abre no Cofre'))
        self.mudou.emit()

    @Slot(str, str)
    def cofreWebAdicionar(self, nome, url):
        url = url.strip()
        d = dominio_de(url)
        if not d or '.' not in d:
            self.aviso.emit('Esse endereço não parece uma página (ex.: facebook.com)')
            return
        if '://' not in url:
            url = 'https://' + url
        lista = cofre_web_ler()
        if any(p.get('dominio') == d for p in lista):
            self.aviso.emit('%s já está no Cofre' % d)
            return
        lista.append(dict(nome=nome.strip() or d, url=url, dominio=d, escudo=True, quando=time.time()))
        cofre_web_gravar(lista)
        r = escudo_pedir(dict(acao='bloquear', dominio=d))
        depurar('cofre: página %s → Escudo: %s' % (d, r.get('erro', 'bloqueada')))
        self.aviso.emit(('«%s» no Cofre e bloqueada no Escudo' % (nome.strip() or d)) if not r.get('erro')
                        else 'Guardada no Cofre, mas o Escudo não a bloqueou: %s' % r['erro'])
        self.mudou.emit()

    @Slot(int)
    def cofreWebAbrir(self, i):
        lista = cofre_web_ler()
        if not COFRE_SESSAO['aberto'] or not (0 <= i < len(lista)):
            return
        if not COFRE_SESSAO.get('proxy'):
            COFRE_SESSAO['proxy'] = ProxyCofre()
        perfil = os.path.join(HOME, COFRE_PERFIL)
        if shutil.which('gocryptfs'):
            # o perfil do navegador do Cofre só existe cifrado: sem ele aberto, não se abre a página
            if not os.path.ismount(perfil) and not (COFRE_SESSAO.get('chave') and perfil_cofre_montar(COFRE_SESSAO['chave'])):
                self.aviso.emit('Não consegui abrir o perfil cifrado do navegador do Cofre (veja o depuracao.log)')
                return
        else:
            os.makedirs(perfil, exist_ok=True)
        opcoes = ['--user-data-dir=' + perfil, '--proxy-server=socks5://127.0.0.1:%d' % COFRE_SESSAO['proxy'].porta,
                  '--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1', '--no-first-run',
                  '--no-default-browser-check', '--app=' + lista[i]['url']]
        if shutil.which('google-chrome'):
            cmd = ['google-chrome'] + opcoes
        elif shutil.which('chromium'):
            cmd = ['chromium'] + opcoes
        else:
            cmd = ['flatpak', 'run', '--command=/app/bin/chrome', 'com.google.Chrome'] + opcoes
        lancar_no_cofre(cmd)
        COFRE_SESSAO['apps'] = COFRE_SESSAO.get('apps', 0) + 1
        depurar('cofre: página %s (proxy %d)' % (lista[i]['url'], COFRE_SESSAO['proxy'].porta))
        self.mudou.emit()

    @Slot(int)
    def cofreWebTirar(self, i):
        lista = cofre_web_ler()
        if not (0 <= i < len(lista)):
            return
        p = lista[i]

        def trabalhar():
            try:
                ok = subprocess.run(['carinaeos-cadeado', 'verificar', 'Tirar «%s» do Cofre' % p['nome'],
                                     'Depois de sair do Cofre, a página volta a abrir em qualquer navegador.'],
                                    capture_output=True, timeout=300).returncode == 0
            except Exception:
                ok = False
            if not ok:
                return
            novo = [x for x in cofre_web_ler() if x.get('dominio') != p['dominio']]
            cofre_web_gravar(novo)
            r = escudo_pedir(dict(acao='tirarBloqueado', dominio=p['dominio']))
            QMetaObject.invokeMethod(self, '_avisoSeguro', Qt.QueuedConnection,
                                     Q_ARG(str, '«%s» saiu do Cofre%s' % (p['nome'], '' if not r.get('erro') else ' (o Escudo: %s)' % r['erro'])))
            QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)
        threading.Thread(target=trabalhar, daemon=True).start()

    @Slot(str)
    def _avisoSeguro(self, texto):
        self.aviso.emit(texto)

    @Slot(str)
    def _entrarSeguro(self, caminho):
        self.entrar(caminho)

    def _cofre_fechar_agora(self):
        """fecha o que foi aberto no Cofre e volta a trancar tudo; devolve a lista de falhas"""
        if shutil.which('systemctl'):
            subprocess.run(['systemctl', '--user', 'stop', COFRE_SLICE], capture_output=True, timeout=60)
        # o navegador do Cofre (perfil próprio) e as apps flatpak abertas pelo Cofre (o flatpak põe-nas fora do grupo)
        subprocess.run(['pkill', '-f', 'user-data-dir=.*' + re.escape(COFRE_PERFIL)], capture_output=True)   # (não o gocryptfs)
        for fp in COFRE_SESSAO.get('flatpaks', []):
            subprocess.run(['flatpak', 'kill', fp], capture_output=True, timeout=30)
        if COFRE_SESSAO.get('proxy'):
            COFRE_SESSAO['proxy'].parar()
            COFRE_SESSAO['proxy'] = None
        time.sleep(1.0)                                     # as apps acabam de gravar e de fechar
        perfil_cofre_fechar()                               # o perfil do navegador volta a ficar só cifrado
        falhas = []
        with _cofre_trinco:
            itens = list(COFRE_SESSAO['itens'])
        for i in itens:
            ok = False
            if os.path.exists(i['aberto']):
                t = subprocess.run(['carinaeos-cadeado', 'trancar-silencioso', i['aberto']], input=i['senha'] + '\n',
                                   capture_output=True, text=True, timeout=3600)
                ok = t.returncode == 0
                if not ok:
                    falhas.append('%s: %s' % (os.path.basename(i['aberto']), t.stderr.strip() or 'erro'))
            else:
                falhas.append('%s: já não existe' % os.path.basename(i['aberto']))
            self._deslink_cofre(i['aberto'])
            if ok:
                self._link_cofre(i['trancado'])
            with _cofre_trinco:
                m = cofre_marcas(); m.pop(i['chave'], None); cofre_marcas_gravar(m)
                if i in COFRE_SESSAO['itens']:
                    COFRE_SESSAO['itens'].remove(i)
            i['senha'] = None
            depurar('cofre: trancado de novo %s (%s)' % (i['trancado'], 'ok' if ok else 'FALHOU'))
        with _cofre_trinco:
            COFRE_SESSAO.update(aberto=False, desde=0.0, itens=[], flatpaks=[], apps=0, chave=None)
        return falhas

    @Slot()
    def fecharCofre(self):
        if not COFRE_SESSAO['aberto']:
            return
        if self._no_cofre(self._caminho):
            self.entrar('carinae:inicio')
        n = len(COFRE_SESSAO['itens'])
        self.aviso.emit('A fechar o Cofre…' + (' (a trancar %d)' % n if n else ''))

        def trabalhar():
            falhas = self._cofre_fechar_agora()
            txt = ('Cofre fechado: tudo trancado de novo' if not falhas else
                   'Cofre fechado, mas não consegui trancar: ' + '; '.join(falhas))
            QMetaObject.invokeMethod(self, '_avisoSeguro', Qt.QueuedConnection, Q_ARG(str, txt))
            QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)

        threading.Thread(target=trabalhar, daemon=True).start()

    def _registar_no_cofre(self, caminho, trancar, tags=None):
        d = self._ler_cofre()
        if trancar:
            info = dict(tags=tags if tags is not None
                        else [e['nome'] for e in self._tags_do_item(caminho)])
            d[caminho] = info
            self._link_cofre(caminho)
            # as ligações nas pastas das etiquetas saem: o item passou a cofre
            for e in self._etq:
                lig = os.path.join(self._pasta_etq(e['nome']), os.path.basename(caminho))
                if os.path.islink(lig):
                    try:
                        os.unlink(lig)
                    except OSError:
                        pass
        else:
            d.pop(caminho, None)
            self._deslink_cofre(caminho)
        self._gravar_cofre(d)

    @Slot()
    def _recarregarSeguro(self):
        self._sincronizar_cofre()
        self._listar()

    @Slot(int)
    def tirarDoCofre(self, indice):
        """Tira um item do Cofre: atalho é apagado; pasta real é devolvida aos Documentos."""
        if not (0 <= indice < len(self._itens)):
            return
        origem = self._itens[indice]['caminho']
        if not os.path.abspath(origem).startswith(os.path.abspath(self.COFRE)):
            return
        nome = os.path.basename(origem.rstrip('/'))
        if os.path.islink(origem):
            try:
                os.unlink(origem)
            except OSError:
                pass
            self._gravar_cofre({k: v for k, v in self._ler_cofre().items()
                                if os.path.basename(k) != nome})
            self.aviso.emit('Atalho retirado do Cofre')
        else:
            destino_base = os.path.join(HOME, 'Documentos')
            try:
                os.makedirs(destino_base, exist_ok=True)
            except OSError:
                destino_base = HOME
            destino, n = os.path.join(destino_base, nome), 1
            while os.path.exists(destino):
                n += 1
                destino = os.path.join(destino_base, '%s (%d)' % (nome, n))
            try:
                shutil.move(origem, destino)
                self.aviso.emit('Retirado do Cofre para %s' % destino)
            except OSError as e:
                self.aviso.emit('Não consegui mover: %s' % e.strerror)
        self._listar()

    # ---- bloquear com senha (carinaeos-cadeado) --------------------------------
    @Slot(int, bool)
    def bloquear(self, indice, trancar):
        import threading
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        # dentro do Cofre o item é um atalho: a operação tem de ir ao original
        if os.path.islink(caminho):
            real = os.path.realpath(caminho)
            if os.path.exists(real):
                caminho = real
        acao = 'trancar' if trancar else 'abrir'
        # as etiquetas têm de ser lidas ANTES de trancar (o contentor perde os atributos)
        etiquetas_antes = [e['nome'] for e in self._tags_do_item(caminho)] if trancar else []
        self.aviso.emit(('A trancar' if trancar else 'A abrir') + ': ' + os.path.basename(caminho))

        def trabalhar():
            try:
                subprocess.run(['carinaeos-cadeado', acao, caminho], timeout=600)
            except Exception:
                pass
            # registar no cofre (antes: guarda as etiquetas para as devolver)
            try:
                # um ficheiro trancado passa a chamar-se "nome.ext.trancado"; uma pasta fica com o mesmo nome
                final = caminho if (os.path.exists(caminho) and self._esta_trancado(caminho)) else caminho + '.trancado'
                if trancar and os.path.exists(final):
                    self._registar_no_cofre(final, True, etiquetas_antes)
                elif not trancar:
                    self._registar_no_cofre(caminho, False)
            except Exception:
                pass
            QMetaObject.invokeMethod(self, '_recarregarSeguro', Qt.QueuedConnection)

        threading.Thread(target=trabalhar, daemon=True).start()

    @Slot(int, result=bool)
    def estaTrancado(self, indice):
        if not (0 <= indice < len(self._itens)):
            return False
        nome = self._itens[indice]['nome']
        return nome.endswith('.trancado') or os.path.isfile(os.path.join(self._caminho, '.' + nome + '.trancado'))

    # ---- rede (SMB) -----------------------------------------------------------
    CFG_REDES = os.path.join(HOME, '.config/carinaeos/arquivos-redes.json')

    def _ler_redes(self):
        try:
            with open(self.CFG_REDES, encoding='utf-8') as f:
                dados = json.load(f)
            return [r for r in dados if isinstance(r, dict) and r.get('url')]
        except Exception:
            return []

    def _gravar_redes(self):
        try:
            os.makedirs(os.path.dirname(self.CFG_REDES), exist_ok=True)
            with open(self.CFG_REDES, 'w', encoding='utf-8') as f:
                json.dump(self._redes, f, ensure_ascii=False, indent=1)
        except Exception:
            pass

    @staticmethod
    def _ponto_gvfs(url):
        """smb://user@host/share -> /run/user/1000/gvfs/smb-share:server=host,share=share"""
        try:
            sem_esquema = url.split('://', 1)[1]
            if '@' in sem_esquema:
                sem_esquema = sem_esquema.split('@', 1)[1]
            partes = [x for x in sem_esquema.split('/') if x]
            host = partes[0]
            share = partes[1] if len(partes) > 1 else ''
            base = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/run/user/%d' % os.getuid()), 'gvfs')
            nome = 'smb-share:server=%s' % host
            if share:
                nome += ',share=%s' % share
            # o gvfs acrescenta ",user=..." (e às vezes ",domain=...") e põe tudo em minúsculas:
            # procura-se a pasta com o mesmo servidor e a mesma partilha
            try:
                for n in os.listdir(base):
                    if not n.startswith('smb-share:'):
                        continue
                    campos = dict(x.split('=', 1) for x in n[len('smb-share:'):].split(',') if '=' in x)
                    if campos.get('server', '').lower() == host.lower() and campos.get('share', '').lower() == share.lower():
                        return os.path.join(base, n)
            except OSError:
                pass
            return os.path.join(base, nome)
        except Exception:
            return ''

    @Property('QVariantList', notify=mudou)
    def redes(self):
        saida = []
        for r in self._redes:
            ponto = self._ponto_gvfs(r.get('url', ''))
            saida.append(dict(nome=r.get('nome') or r.get('url'), url=r.get('url', ''),
                              ligado=bool(ponto) and gvfs_ligado(ponto),
                              caminho=ponto if ponto and gvfs_ligado(ponto) else ''))
        return saida

    @Slot(str, str)
    def adicionarRede(self, nome, url):
        url = (url or '').strip()
        if not url.startswith('smb://'):
            self.aviso.emit('O endereço deve começar por smb://')
            return
        if any(r.get('url') == url for r in self._redes):
            self.aviso.emit('Esse servidor já está na lista')
            return
        self._redes.append(dict(nome=(nome or '').strip() or url.split('/')[-1], url=url))
        self._gravar_redes()
        self.mudou.emit()
        self.aviso.emit('Servidor adicionado: %s' % url)
        self.ligarRede(len(self._redes) - 1)

    @Slot(int)
    def removerRede(self, indice):
        if 0 <= indice < len(self._redes):
            self._redes.pop(indice)
            self._gravar_redes()
            self.mudou.emit()

    @Slot(int)
    def ligarRede(self, indice):
        import threading
        if not (0 <= indice < len(self._redes)):
            return
        url = self._redes[indice]['url']
        ponto = self._ponto_gvfs(url)
        if ponto and gvfs_ligado(ponto):
            self.entrar(ponto)
            return
        r = self._redes[indice]
        usuario = r.get('utilizador', '')
        if not usuario and '@' in url.split('://', 1)[1]:
            usuario = url.split('://', 1)[1].split('@', 1)[0]
        self._ligar(indice, usuario, '', r.get('dominio', ''))

    @staticmethod
    def _montar_gio(url, usuario='', senha='', dominio=''):
        """Monta a partilha com o Gio (que aceita credenciais), sem pedir a mais ninguém."""
        try:
            import gi
            gi.require_version('Gio', '2.0')
            from gi.repository import Gio, GLib
        except Exception as e:
            return False, 'Gio indisponível: %s' % e
        estado = {'ok': False, 'erro': ''}
        loop = GLib.MainLoop()
        op = Gio.MountOperation()
        if usuario:
            op.set_username(usuario)
        if dominio:
            op.set_domain(dominio)
        if senha:
            op.set_password(senha)
            op.set_password_save(Gio.PasswordSave.PERMANENTLY)
        tentativas = [0]

        def perguntar(operacao, mensagem, utilizador_padrao, dominio_padrao, bandeiras):
            tentativas[0] += 1
            # sem utilizador: tenta como convidado (anónimo); com credenciais: só uma vez (senão dava ciclo)
            if not usuario and (bandeiras & Gio.AskPasswordFlags.ANONYMOUS_SUPPORTED) and tentativas[0] == 1:
                operacao.set_anonymous(True)
                operacao.reply(Gio.MountOperationResult.HANDLED)
            elif usuario and tentativas[0] == 1:
                operacao.reply(Gio.MountOperationResult.HANDLED)
            else:
                operacao.reply(Gio.MountOperationResult.ABORTED)

        op.connect('ask-password', perguntar)

        def terminou(ficheiro, resultado):
            try:
                ficheiro.mount_enclosing_volume_finish(resultado)
                estado['ok'] = True
            except GLib.Error as e:
                # "já está montado" também é bom
                if e.matches(Gio.io_error_quark(), Gio.IOErrorEnum.ALREADY_MOUNTED):
                    estado['ok'] = True
                else:
                    estado['erro'] = e.message if tentativas[0] < 2 else 'password: ' + e.message
            loop.quit()

        Gio.File.new_for_uri(url).mount_enclosing_volume(Gio.MountMountFlags.NONE, op, None, terminou)
        GLib.timeout_add_seconds(90, lambda: (loop.quit(), False)[1])
        loop.run()
        return estado['ok'], estado['erro']

    @Slot(int, str)
    def ligarComSenha(self, indice, senha):
        import threading
        if not (0 <= indice < len(self._redes)):
            return
        url = self._redes[indice]['url']
        usuario = ''
        if '@' in url.split('://', 1)[1]:
            usuario = url.split('://', 1)[1].split('@', 1)[0]
        self.aviso.emit('A ligar…')

        def tentar():
            ok, erro = self._montar_gio(url, usuario, senha)
            QMetaObject.invokeMethod(self, '_fimLigarRede', Qt.QueuedConnection,
                                     Q_ARG(int, indice), Q_ARG(str, '' if ok else erro))

        threading.Thread(target=tentar, daemon=True).start()

    @Slot(int, str)
    def _fimLigarRede(self, indice, erro):
        if 0 <= indice < len(self._redes):
            ponto = self._ponto_gvfs(self._redes[indice]['url'])
            if ponto and gvfs_ligado(ponto):
                self.entrar(ponto)
                self.mudou.emit()
                return
        baixo = (erro or '').lower()
        if any(t in baixo for t in ('password', 'senha', 'autentic', 'authentic', 'logon', 'credential',
                                    'permission denied', 'access denied', 'cancel', 'abort')):
            r = self._redes[indice]
            self.pedeCredenciais.emit('rede:%d' % indice, 'Ligar a %s' % (r.get('nome') or r['url']),
                                      r.get('utilizador', ''))
        else:
            self.aviso.emit('Não consegui ligar: %s' % (erro or 'senha ou servidor?'))
        self.mudou.emit()

    @Slot(int)
    def desligarRede(self, indice):
        if not (0 <= indice < len(self._redes)):
            return
        url = self._redes[indice]['url']
        try:
            subprocess.run(['gio', 'mount', '-u', url], capture_output=True, timeout=60)
        except Exception:
            pass
        if self._caminho.startswith('/run/user'):
            self.entrar(HOME)
        self.mudou.emit()

    # ---- selos dos itens (etiquetas e cadeado) --------------------------------
    # 16/12: em pastas da rede (SMB/gvfs) e em discos NTFS/exFAT/FUSE abrir CADA ficheiro para ver se tem cadeado
    # (e ler os atributos das etiquetas) prendia a janela segundos a fio. Aí o cadeado vê-se pelo nome
    # (".trancado") e pelo registo do Cofre; os atributos não se leem (esses discos não os guardam).
    _FS_LENTOS = ('cifs', 'smb3', 'smbfs', 'nfs', 'nfs4', 'ntfs', 'ntfs3', 'exfat', 'vfat', 'msdos', 'fuseblk',
                  'sshfs', '9p', 'davfs')

    @staticmethod
    def _fs_lento(caminho):
        """True se a pasta está num disco/partilha onde abrir ficheiro a ficheiro é lento."""
        if '/gvfs/' in caminho or caminho.startswith('/run/user/') and '/gvfs' in caminho:
            return True
        melhor, tipo = '', ''
        try:
            with open('/proc/self/mountinfo', encoding='utf-8', errors='replace') as f:
                for linha in f:
                    partes = linha.split(' - ')
                    if len(partes) < 2:
                        continue
                    ponto = partes[0].split()[4].replace('\\040', ' ')
                    if (caminho == ponto or caminho.startswith(ponto.rstrip('/') + '/')) and len(ponto) >= len(melhor):
                        melhor, tipo = ponto, partes[1].split()[0]
        except (OSError, IndexError):
            return False
        return tipo in Arquivos._FS_LENTOS or tipo.startswith('fuse.') and tipo != 'fuse.portal'

    @staticmethod
    def _esta_trancado(caminho, ler=True):
        if caminho.endswith('.trancado'):
            return True
        if not ler:
            return False
        try:
            with open(caminho, 'rb') as f:
                cab = f.read(16)
            return cab.startswith(CAB_PASTA) or cab.startswith(CAB_ARQUI)
        except OSError:
            return False

    def _tags_do_item(self, caminho, atributos=True):
        nomes = []
        try:
            if atributos:
                bruto = os.getxattr(caminho, 'user.xdg.tags')
                nomes = [n for n in bruto.decode(errors='ignore').split(',') if n]
        except Exception:
            nomes = []
        if not nomes:
            # sem atributos (NTFS/exFAT): ver as ligações nas pastas das etiquetas
            base = os.path.basename(caminho)
            for e in self._etq:
                if os.path.lexists(os.path.join(self._pasta_etq(e['nome']), base)):
                    nomes.append(e['nome'])
        por_nome = {e['nome']: e for e in self._etq}
        saida = []
        for n in nomes:
            e = por_nome.get(n)
            if e:
                cor = (e.get('cor') or '#95a5a6').lstrip('#')
                saida.append(dict(nome=n, icone='etq:%s:%s' % (cor, e.get('icone') or 'folder')))
            else:
                saida.append(dict(nome=n, icone='tag'))
        return saida

    # ---- ordenação, ocultos, ocultos, seleção ---------------------------------
    @Property(str, notify=mudou)
    def modo(self):
        return self._modo

    @Slot(str)
    def definirModo(self, m):
        if m in ('detalhes', 'icones', 'medios', 'lista', 'colunas', 'fita') and m != self._modo:
            self._modo = m
            self._gravar_cfg()
            self.mudou.emit()

    @Property(str, notify=mudou)
    def ordem(self):
        return self._ordem

    @Property(bool, notify=mudou)
    def crescente(self):
        return self._crescente

    @Property(bool, notify=mudou)
    def ocultos(self):
        return self._ocultos

    @Slot(str)
    def ordenar(self, campo):
        if campo == self._ordem:
            self._crescente = not self._crescente
        else:
            self._ordem, self._crescente = campo, True
        self._listar(self._lido_de())

    @Slot()
    def alternarOcultos(self):
        self._ocultos = not self._ocultos
        self._listar(self._lido_de())

    @Property('QVariantList', notify=mudou)
    def selecao(self):
        return self._selecao

    @Slot(int, bool)
    def selecionar(self, indice, alternar):
        """Clique simples (alternar=false) ou Ctrl+clique (alternar=true)."""
        if not (0 <= indice < len(self._itens)):
            return
        if alternar:
            if indice in self._selecao:
                self._selecao.remove(indice)
            else:
                self._selecao.append(indice)
        else:
            self._selecao = [indice]
        self.mudou.emit()
        item = self._itens[indice]
        if ESCOLHER and ESCOLHER['modo'] == 'salvar' and not item['pasta']:
            self.escolhaPedida.emit(item['nome'])

    @Slot('QVariantList')
    def definirSelecao(self, indices):
        """A seleção por retângulo (arrastar o rato no vazio)."""
        novo = sorted({int(i) for i in indices if 0 <= int(i) < len(self._itens)})
        if novo != self._selecao:
            self._selecao = novo
            self.mudou.emit()

    @Slot(int, int)
    def selecionarIntervalo(self, de, ate):
        a, b = sorted((de, ate))
        self._selecao = list(range(max(0, a), min(len(self._itens), b + 1)))
        self.mudou.emit()

    @Slot(str, result='QVariantList')
    def listarPasta(self, caminho):
        """O conteúdo de uma pasta sem entrar nela (as colunas da vista Colunas)."""
        if not caminho or caminho.startswith('carinae:') or not os.path.isdir(caminho):
            return []
        try:
            nomes = os.listdir(caminho)
        except OSError:
            return []
        saida = []
        for nome in nomes:
            if nome.startswith('.') and not self._ocultos:
                continue
            p = os.path.join(caminho, nome)
            try:
                pasta = os.path.isdir(p)
            except OSError:
                continue
            ext = os.path.splitext(nome)[1].lower()
            saida.append(dict(nome=nome, caminho=p, pasta=pasta, icone=icone_de(p, pasta),
                              miniatura=(not pasta) and ext in (IMAGENS | VIDEOS)))
        saida.sort(key=lambda i: (not i['pasta'], i['nome'].lower()))
        return saida[:3000]

    @Property(str, constant=True)
    def estilo(self):
        return ESTILO

    @Slot(str)
    def selecionarPorNome(self, nome):
        if getattr(self, '_leitura_pendente', False):
            self._por_selecionar = nome      # a pasta de rede ainda está a ser lida: seleciona-se no fim
            return
        for i, item in enumerate(self._itens):
            if item['nome'] == nome:
                self._selecao = [i]
                self.mudou.emit()
                return

    @Slot()
    def limparSelecao(self):
        self._selecao = []
        self.mudou.emit()

    # ---- modo "escolher" (janela de Abrir/Salvar dos outros programas) ----------------------------------
    @Property('QVariantMap', constant=True)
    def escolher(self):
        return ESCOLHER or {}

    @Property(int, notify=mudou)
    def filtroEscolha(self):
        return self._filtro_escolha

    @Slot(int)
    def definirFiltroEscolha(self, i):
        self._filtro_escolha = i
        self._listar()

    def _padroes_escolha(self):
        """Os padrões (*.png…) do filtro escolhido, em minúsculas; [] = mostrar tudo."""
        if not ESCOLHER:
            return []
        filtros = ESCOLHER.get('filtros') or []
        if not (0 <= self._filtro_escolha < len(filtros)):
            return []
        padroes = []
        for tipo, valor in filtros[self._filtro_escolha][1]:
            if int(tipo) == 0:
                padroes.append(str(valor).lower())
            else:   # um tipo (image/png, image/*): as extensões que o sistema conhece para ele
                exts = []
                if str(valor).endswith('/*'):
                    base = str(valor)[:-1]
                    exts = [e for e, m in mimetypes.types_map.items() if m.startswith(base)]
                else:
                    exts = mimetypes.guess_all_extensions(str(valor))
                if not exts:
                    return []      # tipo desconhecido: melhor mostrar tudo do que esconder o que se procura
                padroes += ['*' + e.lower() for e in exts]
        return [] if '*' in padroes else padroes

    def _responder(self, caminhos):
        r = ESCOLHER.get('resposta')
        try:
            if r:
                with open(r, 'w', encoding='utf-8') as f:
                    json.dump({'uris': [QUrl.fromLocalFile(c).toString() for c in caminhos],
                               'filtro': self._filtro_escolha}, f)
        except OSError as e:
            self.aviso.emit('Não consegui responder ao programa: %s' % e)
            return
        if not self._caminho.startswith('carinae:'):
            try:
                os.makedirs(os.path.dirname(ULTIMA_ESCOLHA), exist_ok=True)
                with open(ULTIMA_ESCOLHA, 'w', encoding='utf-8') as f:
                    f.write(self._caminho)
            except OSError:
                pass
        QGuiApplication.quit()

    @Slot(str, result=str)
    def escolherConfirmar(self, nome):
        """O botão Abrir/Salvar. Devolve '' (feito), 'entrou' (abriu uma pasta), 'existe' (perguntar se
        substitui) ou o texto de um erro para mostrar."""
        if not ESCOLHER:
            return ''
        modo = ESCOLHER['modo']
        aqui = not self._caminho.startswith('carinae:')
        sel = [self._itens[i] for i in self._selecao if 0 <= i < len(self._itens)]
        if modo == 'abrir':
            if ESCOLHER.get('pastas'):
                pastas = [i['caminho'] for i in sel if i['pasta']]
                if not pastas:
                    if not aqui:
                        return 'Escolha uma pasta'
                    pastas = [self._caminho]
                self._responder(pastas if ESCOLHER.get('multiplos') else pastas[:1])
                return ''
            fich = [i['caminho'] for i in sel if not i['pasta']]
            if not fich:
                if len(sel) == 1:
                    self.entrar(sel[0]['caminho'])
                    return 'entrou'
                return 'Escolha um ficheiro'
            self._responder(fich if ESCOLHER.get('multiplos') else fich[:1])
            return ''
        if not aqui:
            return 'Escolha primeiro a pasta onde guardar'
        if modo == 'salvar-varios':
            pasta = sel[0]['caminho'] if len(sel) == 1 and sel[0]['pasta'] else self._caminho
            nomes = ESCOLHER.get('ficheiros') or []
            if any(os.path.exists(os.path.join(pasta, n)) for n in nomes) and nome != '!substituir':
                return 'existe'
            self._responder([os.path.join(pasta, n) for n in nomes])
            return ''
        nome = (nome or '').strip()
        if not nome:
            return 'Escreva um nome'
        if '/' in nome:
            return 'O nome não pode ter "/"'
        destino = os.path.join(self._caminho, nome)
        if os.path.isdir(destino):
            self.entrar(destino)
            return 'entrou'
        if os.path.exists(destino):
            return 'existe'
        self._responder([destino])
        return ''

    @Slot(str)
    def escolherSubstituir(self, nome):
        if not ESCOLHER:
            return
        if ESCOLHER['modo'] == 'salvar-varios':
            self.escolherConfirmar('!substituir')
        else:
            self._responder([os.path.join(self._caminho, (nome or '').strip())])

    @Slot()
    def escolherCancelar(self):
        QGuiApplication.quit()

    # ---- bandeja: som, rede, wi-fi, velocidade e papéis de parede --------------
    def _cmd(self, args, timeout=4):
        try:
            r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
            return (r.stdout or '').strip()
        except Exception:
            return ''

    @Slot()
    def atualizarSistema(self):
        saida = self._cmd(['wpctl', 'get-volume', '@DEFAULT_AUDIO_SINK@'])
        vol, mudo = 0.0, False
        if saida:
            partes = saida.replace('[', '').replace(']', '').split()
            for i, x in enumerate(partes):
                if x.lower() == 'volume' and i + 1 < len(partes):
                    try:
                        vol = float(partes[i + 1])
                    except ValueError:
                        pass
            mudo = 'MUTED' in saida.upper()
        novo = dict(volume=round(vol, 2), mudo=mudo)
        if novo != self._sistema:
            self._sistema.update(novo)
            self.sistemaMudou.emit()
        # rede / wi-fi (nmcli é lento; só de vez em quando)
        import time
        agora = time.time()
        if agora - getattr(self, '_ultima_rede', 0) > 6:
            self._ultima_rede = agora
            estado = self._cmd(['nmcli', '-t', '-f', 'STATE', 'general'])
            disp = self._cmd(['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE', 'device'])
            tipo = 'ethernet'
            ligado = 'connected' in estado
            if 'wifi' in disp:
                tipo = 'wifi'
            wifi = self._cmd(['nmcli', '-t', '-f', 'WIFI', 'radio'])
            novo = dict(redeLigada=ligado, redeTexto=('Ligada' if ligado else 'Desligada'),
                        redeTipo=tipo, wifi=wifi.strip().lower() == 'enabled')
            if novo != {k: self._sistema.get(k) for k in novo}:
                self._sistema.update(novo)
                self.sistemaMudou.emit()

    @Property('QVariantMap', notify=sistemaMudou)
    def sistema(self):
        return self._sistema

    @Slot(float)
    def definirVolume(self, v):
        self._cmd(['wpctl', 'set-volume', '@DEFAULT_AUDIO_SINK@', '%.2f' % max(0.0, min(1.0, v))])
        self.atualizarSistema()

    @Slot()
    def alternarMudo(self):
        self._cmd(['wpctl', 'set-mute', '@DEFAULT_AUDIO_SINK@', 'toggle'])
        self.atualizarSistema()

    @Slot()
    def alternarWifi(self):
        self._cmd(['nmcli', 'radio', 'wifi', 'on' if not self._sistema.get('wifi') else 'off'], timeout=10)
        self._ultima_rede = 0
        self.atualizarSistema()

    @Slot()
    def medirVelocidade(self):
        import threading

        def medir():
            try:
                r = subprocess.run(['curl', '-s', '-o', '/dev/null', '--max-time', '20',
                                    '-w', '%{speed_download}',
                                    'https://speed.cloudflare.com/__down?bytes=25000000'],
                                   capture_output=True, text=True, timeout=30)
                bps = float((r.stdout or '0').strip() or 0)
                mbps = bps * 8 / 1_000_000
                texto = ('%.1f Mbps' % mbps) if mbps > 0.1 else 'sem ligação'
            except Exception:
                texto = 'falhou'
            QMetaObject.invokeMethod(self, '_fimVelocidade', Qt.QueuedConnection, Q_ARG(str, texto))

        threading.Thread(target=medir, daemon=True).start()

    @Slot(str)
    def _fimVelocidade(self, texto):
        self._sistema['velocidade'] = texto
        self.sistemaMudou.emit()
        self.velocidadePronta.emit(texto)

    @Slot(result='QVariantList')
    def papeis(self):
        # os papéis de parede do sistema são os da pasta escolhida (carinae-papeis: ~/Downloads/wallpapper)
        try:
            lista = json.loads(subprocess.run(['carinae-papeis', '--json'], capture_output=True, text=True,
                                              timeout=20).stdout or '[]')
            return [dict(nome=os.path.splitext(os.path.basename(f))[0], imagem=f) for f in lista]
        except (OSError, ValueError, subprocess.SubprocessError):
            pass
        import glob
        saida = []
        for pasta in sorted(glob.glob('/usr/share/wallpapers/*/')):
            nome = os.path.basename(pasta.rstrip('/'))
            if nome.startswith('.'):
                continue
            imagem = ''
            for cand in ('contents/images/1920x1080.jpg', 'contents/images/3840x2160.jpg',
                         'contents/screenshot.png', 'contents/screenshot.jpg'):
                p = os.path.join(pasta, cand)
                if os.path.isfile(p):
                    imagem = p
                    break
            if imagem:
                saida.append(dict(nome=nome, imagem=imagem))
        return saida

    @Slot(str)
    def aplicarPapel(self, imagem):
        try:
            if os.environ.get('XDG_CURRENT_DESKTOP', '').startswith('CarinaeOS'):
                # a Aurora lê o papel de parede de ~/.config/carinaeos-shell.json (e vê a mudança na hora)
                # (e a sessão Wayland, do carinaeos-shell-wl.json)
                for cfg in (os.path.join(HOME, '.config', 'carinaeos-shell.json'),
                            os.path.join(HOME, '.config', 'carinaeos-shell-wl.json')):
                    if cfg.endswith('-wl.json') and not os.path.exists(cfg):
                        continue
                    try:
                        j = json.load(open(cfg, encoding='utf-8'))
                    except (OSError, ValueError):
                        j = {}
                    j['papel'] = imagem
                    j['papel2'] = imagem          # o outro monitor também (a Aurora usa "papel2" nos ecrãs secundários)
                    with open(cfg + '.tmp', 'w', encoding='utf-8') as f:
                        json.dump(j, f, ensure_ascii=False, indent=1)
                    os.replace(cfg + '.tmp', cfg)
            else:
                subprocess.Popen(['plasma-apply-wallpaperimage', imagem], start_new_session=True)
            # um papel do sistema (…/CarinaeOS-Areia/contents/images/x.jpg) pelo nome do pacote; uma foto pelo nome dela
            pacote = os.path.basename(os.path.dirname(os.path.dirname(os.path.dirname(imagem)))) if '/contents/images/' in imagem else ''
            self.aviso.emit('Papel de parede da área de trabalho: %s ✓' % (pacote or os.path.basename(imagem)))
        except Exception as e:
            self.aviso.emit('Não consegui mudar o papel: %s' % e)

    @Slot(str)
    def fundoEntrada(self, imagem):
        """Botão direito numa imagem › fundo da tela de entrada (login). Pede a senha de administrador
        (o mesmo ajudante da Central › Tela de entrada)."""
        ajudante = '/usr/lib/carinaeos/fundo-entrada'
        if not os.path.exists(ajudante):
            self.aviso.emit('Falta o ajudante da tela de entrada (%s)' % ajudante)
            return
        self.aviso.emit('Fundo da tela de entrada: o sistema vai pedir a sua senha…')

        def t():
            r = subprocess.run(['pkexec', ajudante, imagem], capture_output=True, text=True)
            if r.returncode == 0:
                self.aviso.emit('Fundo da tela de entrada mudado ✓ Vê-o na próxima vez que entrar.')
            elif r.returncode in (126, 127):
                self.aviso.emit('Cancelado.')
            else:
                self.aviso.emit('Não consegui mudar o fundo da tela de entrada: %s'
                                % ((r.stderr or r.stdout).strip().splitlines() or ['erro'])[-1])
        threading.Thread(target=t, daemon=True).start()

    # ---- abrir com… ------------------------------------------------------------
    def _mime_do_item(self, indice):
        try:
            import gi
            gi.require_version('Gio', '2.0')
            from gi.repository import Gio
            ct, _ = Gio.content_type_guess(self._itens[indice]['caminho'], None)
            return ct or 'application/octet-stream'
        except Exception:
            return 'application/octet-stream'

    @Slot(int, result='QVariantList')
    def aplicacoesPara(self, indice):
        if not (0 <= indice < len(self._itens)):
            return []
        try:
            import gi
            gi.require_version('Gio', '2.0')
            from gi.repository import Gio
        except Exception:
            return []
        mime = self._mime_do_item(indice)
        saida = []
        try:
            omissao = Gio.AppInfo.get_default_for_type(mime, False)
            if omissao is not None:
                saida.append(dict(id=omissao.get_id() or '', nome=omissao.get_display_name() or '',
                                  icone=omissao.get_icon().to_string() if omissao.get_icon() else '',
                                  predefinida=True))
            for a in Gio.AppInfo.get_all_for_type(mime):
                if omissao is not None and a.get_id() == omissao.get_id():
                    continue
                saida.append(dict(id=a.get_id() or '', nome=a.get_display_name() or '',
                                  icone=a.get_icon().to_string() if a.get_icon() else '',
                                  predefinida=False))
        except Exception as e:
            self.aviso.emit('Não consegui listar os programas: %s' % e)
        return saida

    @Slot(int, str, bool)
    def abrirCom(self, indice, app_id, usar_sempre):
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        try:
            import gi
            gi.require_version('Gio', '2.0')
            from gi.repository import Gio
        except Exception:
            self.aviso.emit('Gio indisponível')
            return
        mime = self._mime_do_item(indice)
        alvo = None
        try:
            for a in Gio.AppInfo.get_all_for_type(mime):
                if (a.get_id() or '') == app_id:
                    alvo = a
                    break
        except Exception:
            alvo = None
        if alvo is None:
            self.aviso.emit('Programa não encontrado')
            return
        if usar_sempre:
            try:
                Gio.AppInfo.set_default_for_type(alvo, mime, False)
                self.aviso.emit('Predefinição para %s: %s' % (mime, alvo.get_display_name()))
            except Exception:
                pass
        try:
            alvo.launch([Gio.File.new_for_path(caminho)], None)
        except Exception as e:
            # alguns programas (Flatpak) precisam do gtk-launch
            try:
                subprocess.Popen(['gtk-launch', app_id, caminho], start_new_session=True)
            except Exception:
                self.aviso.emit('Não consegui abrir: %s' % e)

    @Slot(int)
    def propriedades(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        item = self._itens[indice]
        try:
            st = os.stat(item['caminho'])
            modo = oct(st.st_mode & 0o777)[2:]
            dono = '%d:%d' % (st.st_uid, st.st_gid)
            tam = tamanho_legivel(st.st_size)
            extra = '' if item['pasta'] else ' · %s bytes' % st.st_size
        except OSError:
            modo, dono, tam, extra = '?', '?', '?', ''
        self.aviso.emit('%s — %s%s · %s · %s' % (item['nome'], tam, extra, item['data'], 'permissões ' + modo))

    # ---- a Lixeira --------------------------------------------------------------------------
    @Property(bool, notify=mudou)
    def naLixeira(self):
        if e_rede(self._caminho):
            return False
        try:
            return os.path.realpath(self._caminho) == os.path.realpath(LIXO_F)
        except (OSError, ValueError):
            return False

    @Slot()
    def restaurarSelecao(self):
        """Devolve os itens escolhidos da Lixeira ao sítio de onde vieram (com outro nome, se já lá houver um)."""
        alvos = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        feitos = 0
        for caminho in alvos:
            destino = origem_na_lixeira(caminho)
            if not destino:
                self.aviso.emit('Não sei de onde veio %s' % os.path.basename(caminho))
                continue
            base, ext = os.path.splitext(destino)
            n = 2
            while os.path.lexists(destino):
                destino = '%s (%d)%s' % (base, n, ext)
                n += 1
            try:
                os.makedirs(os.path.dirname(destino), exist_ok=True)
                shutil.move(caminho, destino)
                try:
                    os.remove(os.path.join(LIXO_I, os.path.basename(caminho) + '.trashinfo'))
                except OSError:
                    pass
                feitos += 1
            except OSError as e:
                self.aviso.emit('Não consegui restaurar %s: %s' % (os.path.basename(caminho), e.strerror or e))
        if feitos:
            self.aviso.emit('%d %s restaurado%s' % (feitos, 'item' if feitos == 1 else 'itens', '' if feitos == 1 else 's'))
        self._selecao = []
        self._listar()

    @Slot()
    def esvaziarLixeira(self):
        n = 0
        for nome in os.listdir(LIXO_F) if os.path.isdir(LIXO_F) else []:
            try:
                apagar_da_lixeira(os.path.join(LIXO_F, nome))
                n += 1
            except OSError as e:
                self.aviso.emit('Não consegui apagar %s: %s' % (nome, e.strerror or e))
        self.aviso.emit('Lixeira vazia' if n else 'A Lixeira já estava vazia')
        self._selecao = []
        self._listar()

    @Slot(bool)
    def apagarSelecao(self, permanente):
        alvos = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        if any(e_rede(c) for c in alvos):
            self._apagar_rede(alvos, permanente)
            return
        if alvos:
            movimentos_juntar([dict(nome=os.path.basename(c.rstrip('/')), nome_antes=os.path.basename(c.rstrip('/')),
                                    de=os.path.dirname(c.rstrip('/')), para='',
                                    acao='Apagado de vez' if permanente else 'Para o Lixo') for c in alvos])
        if self._caminho == 'carinae:entrada' and alvos:
            entrada_historico_juntar([dict(nome=os.path.basename(c), de=_lugar_amigavel(os.path.dirname(c)),
                                           para='Lixo' if not permanente else '', caminho='',
                                           acao='Apagado de vez' if permanente else 'Para o Lixo') for c in alvos])
        for caminho in alvos:
            try:
                if na_lixeira(caminho):          # na Lixeira, "eliminar" é de vez
                    apagar_da_lixeira(caminho)
                elif permanente:
                    if os.path.isdir(caminho):
                        shutil.rmtree(caminho)
                    else:
                        os.remove(caminho)
                else:
                    subprocess.run(['gio', 'trash', caminho], check=True, timeout=30)
            except Exception as e:
                self.aviso.emit('Não consegui apagar %s: %s' % (os.path.basename(caminho),
                                                               getattr(e, 'strerror', e)))
        self._selecao = []
        self._listar()

    @Slot(bool)
    def copiarSelecao(self, cortar):
        self._copiados = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        self._recortados = cortar
        if self._copiados:
            self._por_na_area(self._copiados, cortar)
            self.mudou.emit()
            self.areaMudou.emit()
            self.aviso.emit(('Recortado' if cortar else 'Copiado') + ': %d item(ns)' % len(self._copiados))

    @Slot()
    def propriedadesPasta(self):
        try:
            st = os.stat(self._caminho)
            total = 0
            for nome in os.listdir(self._caminho):
                try:
                    total += os.path.getsize(os.path.join(self._caminho, nome))
                except OSError:
                    pass
            self.aviso.emit('%s — %d item(ns) · %s' % (os.path.basename(self._caminho) or '/',
                                                      len(self._itens), tamanho_legivel(total)))
        except OSError:
            self.aviso.emit('Sem permissão')

    @Slot(int)
    def criarAtalho(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        item = self._itens[indice]
        base = os.path.splitext(item['nome'])
        nome = '%s - Atalho%s' % (base[0], base[1])
        if e_rede(self._caminho):
            self._criar_rede(itertools.chain([nome], ('%s - Atalho (%d)%s' % (base[0], n, base[1]) for n in itertools.count(2))),
                             lambda d: os.symlink(item['caminho'], d), False, 'Não consegui criar o atalho')
            return
        destino = os.path.join(self._caminho, nome)
        n = 1
        while os.path.exists(destino):
            n += 1
            destino = os.path.join(self._caminho, '%s - Atalho (%d)%s' % (base[0], n, base[1]))
        try:
            os.symlink(item['caminho'], destino)
            self.aviso.emit('Atalho criado: %s' % nome)
        except OSError as e:
            self.aviso.emit('Não consegui criar o atalho: %s' % e.strerror)
        self._listar()

    @Slot(int, bool)
    def apagar(self, indice, permanente):
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        if e_rede(caminho):
            self._apagar_rede([caminho], permanente)
            return
        try:
            if permanente:
                if os.path.isdir(caminho):
                    shutil.rmtree(caminho)
                else:
                    os.remove(caminho)
            else:
                subprocess.run(['gio', 'trash', caminho], check=True, timeout=30)
        except Exception as e:
            self.aviso.emit('Não consegui apagar: %s' % getattr(e, 'strerror', e))
        self._listar()

    # ---- ações ---------------------------------------------------------------
    @Slot(int)
    def abrir(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        item = self._itens[indice]
        if not e_rede(item['caminho']) and os.path.islink(item['caminho']):
            real = os.path.realpath(item['caminho'])
            if os.path.exists(real):
                item = dict(item, caminho=real)
        if item['trancado'] and COFRE_SESSAO['aberto'] and self._no_cofre(self._caminho):
            self._cofre_abrir(item['caminho'])
            return
        if not item['trancado'] and not item['pasta'] and COFRE_SESSAO['aberto'] and self._no_cofre(item['caminho']):
            lancar_no_cofre(['xdg-open', item['caminho']])     # dentro de uma pasta aberta pelo Cofre
            return
        if item['trancado']:
            try:
                subprocess.Popen(['carinaeos-cadeado', 'abrir', item['caminho']], start_new_session=True)
                self.aviso.emit('A pedir a senha… (F5 para atualizar depois)')
            except Exception as e:
                self.aviso.emit('Não consegui chamar o cadeado: %s' % e)
            return
        if item['pasta']:
            self.entrar(item['caminho'])
        elif ESCOLHER:
            # na janela de Abrir: duplo clique escolhe o ficheiro; na de Salvar: passa o nome para a caixa
            if ESCOLHER['modo'] == 'abrir' and not ESCOLHER.get('pastas'):
                self._responder([item['caminho']])
            elif ESCOLHER['modo'] == 'salvar':
                self.escolhaPedida.emit(item['nome'])
        else:
            # abrir com o programa predefinido do sistema (xdg-open), sem bloquear
            correr(['xdg-open', item['caminho']], espera=False)

    @Slot(int)
    def lixeira(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        if e_rede(caminho):
            self._apagar_rede([caminho], False)
            return
        try:
            if na_lixeira(caminho):
                apagar_da_lixeira(caminho)
            else:
                subprocess.run(['gio', 'trash', caminho], check=True, timeout=30)
        except Exception:
            self.aviso.emit("Não consegui mover para a lixeira: %s" % os.path.basename(caminho))
        self._listar()

    @Slot(int, str)
    def renomear(self, indice, novo):
        if not (0 <= indice < len(self._itens)) or not novo.strip():
            return
        item = self._itens[indice]
        # na pasta onde o item está (na Galeria e na pesquisa os itens vêm de pastas diferentes)
        destino = os.path.join(os.path.dirname(item['caminho'].rstrip('/')), novo.strip())
        if e_rede(item['caminho']):
            origem = item['caminho']

            def tarefa():
                if os.path.lexists(destino):
                    return ["Já existe um item com esse nome"], None, False
                try:
                    os.rename(origem, destino)
                except OSError as e:
                    return ["Não consegui renomear: %s" % (e.strerror or e)], None, False
                return [], os.path.basename(destino), False
            self._em_rede(origem, 'A mudar o nome', tarefa)
            return
        if os.path.exists(destino):
            self.aviso.emit("Já existe um item com esse nome")
            return
        try:
            os.rename(item['caminho'], destino)
        except OSError as e:
            self.aviso.emit("Não consegui renomear: %s" % e.strerror)
        self._listar()

    @Slot()
    def novaPasta(self):
        if e_rede(self._caminho):
            self._nova_pasta_rede(False)
            return
        base = os.path.join(self._caminho, 'Nova pasta')
        destino, n = base, 1
        while os.path.exists(destino):
            n += 1
            destino = '%s %d' % (base, n)
        try:
            os.mkdir(destino)
        except OSError as e:
            self.aviso.emit("Não consegui criar a pasta: %s" % e.strerror)
        self._listar()

    @Slot(int)
    def copiar(self, indice):
        if 0 <= indice < len(self._itens):
            self._copiados = [self._itens[indice]['caminho']]
            self._recortados = False
            self.aviso.emit("Copiado: %s" % self._itens[indice]['nome'])

    @Slot(int)
    def cortar(self, indice):
        if 0 <= indice < len(self._itens):
            self._copiados = [self._itens[indice]['caminho']]
            self._recortados = True
            self.aviso.emit("Recortado: %s" % self._itens[indice]['nome'])

    def _destino_livre(self, nome, pasta=None):
        """Como no Windows: se o nome já existe, cria 'nome - Cópia'."""
        pasta = pasta or self._caminho
        destino = os.path.join(pasta, nome)
        if not os.path.exists(destino):
            return destino
        raiz, ext = os.path.splitext(nome)
        candidato = '%s - Cópia%s' % (raiz, ext)
        n = 1
        while os.path.exists(os.path.join(pasta, candidato)):
            n += 1
            candidato = '%s - Cópia (%d)%s' % (raiz, n, ext)
        return os.path.join(pasta, candidato)

    @Slot(str)
    def colarEm(self, pasta):
        """Botão direito numa pasta › Colar dentro da pasta."""
        if not pasta or pasta.startswith('carinae:') or not e_pasta(pasta):
            return
        origens, cortar = list(self._copiados), self._recortados
        if not origens:
            origens, cortar = self._ler_da_area()
        origens = [o for o in origens if existe(o) and os.path.abspath(o) != os.path.abspath(pasta)]
        if not origens:
            return
        self._copiados, self._recortados = [], False
        if cortar:
            QGuiApplication.clipboard().clear()
        self.areaMudou.emit()
        self._colar_fundo(origens, cortar, pasta)

    @Slot()
    def colar(self):
        if self._caminho.startswith('carinae:'):
            return
        origens, cortar = list(self._copiados), self._recortados
        if not origens:
            origens, cortar = self._ler_da_area()
        origens = [o for o in origens if existe(o)]
        if not origens:
            return
        self._copiados, self._recortados = [], False
        if cortar:
            QGuiApplication.clipboard().clear()
        self.areaMudou.emit()
        self._colar_fundo(origens, cortar, self._caminho)

    def _colar_antigo(self):
        for origem in self._copiados:
            nome = os.path.basename(origem)
            destino = os.path.join(self._caminho, nome)
            if not self._recortados:
                destino = self._destino_livre(nome)
            try:
                if os.path.abspath(origem) == os.path.abspath(destino):
                    continue
                if os.path.isdir(origem):
                    shutil.copytree(origem, destino, dirs_exist_ok=False)
                else:
                    shutil.copy2(origem, destino)
                if self._recortados:
                    if os.path.isdir(origem):
                        shutil.rmtree(origem, ignore_errors=True)
                    else:
                        os.remove(origem)
            except FileExistsError:
                self.aviso.emit("Já existe: %s" % os.path.basename(origem))
            except OSError as e:
                self.aviso.emit("Falhou: %s" % e.strerror)
        self._copiados = []
        self._recortados = False
        self._listar()


    # =========================================================================================
    # Windows 11: páginas Início / Este computador / Rede / Pesquisa, unidades, partilhas SMB,
    # cópias em segundo plano, área de transferência partilhada com os outros programas
    # =========================================================================================
    PAGINAS = {'carinae:inicio': 'Início', 'carinae:computador': 'Este computador',
               'carinae:rede': 'Rede', 'carinae:pesquisa': 'Pesquisa', 'carinae:galeria': 'Galeria',
               'carinae:entrada': 'Entrada'}
    progresso = Signal()
    paginaMudou = Signal()
    pedeCredenciais = Signal(str, str, str)      # alvo (url ou host), título, utilizador sugerido
    detalhesProntos = Signal('QVariantMap')

    def _iniciar_win(self):
        self._pagina_dados = {}
        self._op = None              # operação a decorrer: {titulo, feito, total, texto}
        self._pesquisa = ''
        self._servidores = []        # descobertos na rede local
        self._a_procurar_rede = False

    # ---- pastas do utilizador (xdg-user-dirs) ---------------------------------------------------
    @staticmethod
    def pastas_utilizador():
        nomes = {'DESKTOP': 'Área de trabalho', 'DOWNLOAD': 'Transferências', 'DOCUMENTS': 'Documentos',
                 'PICTURES': 'Imagens', 'MUSIC': 'Música', 'VIDEOS': 'Vídeos'}
        icones = {'DESKTOP': 'win:pasta-trabalho', 'DOWNLOAD': 'win:pasta-transferencias',
                  'DOCUMENTS': 'win:pasta-documentos', 'PICTURES': 'win:pasta-imagens',
                  'MUSIC': 'win:pasta-musica', 'VIDEOS': 'win:pasta-videos'}
        caminhos = {}
        try:
            for linha in open(os.path.join(HOME, '.config/user-dirs.dirs'), encoding='utf-8'):
                m = re.match(r'XDG_(\w+)_DIR="(.*)"', linha.strip())
                if m and m.group(1) in nomes:
                    caminhos[m.group(1)] = m.group(2).replace('$HOME', HOME)
        except OSError:
            pass
        reserva = {'DESKTOP': ['Área de trabalho', 'Desktop'], 'DOWNLOAD': ['Transferências', 'Downloads'],
                   'DOCUMENTS': ['Documentos'], 'PICTURES': ['Imagens'], 'MUSIC': ['Música', 'Músicas'],
                   'VIDEOS': ['Vídeos']}
        saida = []
        for k in ('DESKTOP', 'DOWNLOAD', 'DOCUMENTS', 'PICTURES', 'MUSIC', 'VIDEOS'):
            c = caminhos.get(k)
            if not c or not os.path.isdir(c) or os.path.abspath(c) == HOME:
                c = next((os.path.join(HOME, n) for n in reserva[k] if os.path.isdir(os.path.join(HOME, n))), None)
            if c:
                saida.append(dict(nome=nomes[k] if os.path.basename(c) in reserva[k] else os.path.basename(c),
                                  caminho=c, icone=icones[k]))
        return saida

    # ---- a coluna da esquerda ----------------------------------------------------------------------
    @Property('QVariantList', notify=mudou)
    def navegacao(self):
        """Painel de navegação do Windows 11: Início, Galeria | fixadas | Este computador (unidades) | Rede."""
        nav = [dict(nome='Início', caminho='carinae:inicio', icone='win:inicio', nivel=0),
               dict(nome='Galeria', caminho='carinae:galeria', icone='win:galeria', nivel=0)]
        if tempo_ligado():
            n = self._entrada_contagem()
            nav.append(dict(nome='Entrada', caminho='carinae:entrada', icone='win:entrada', nivel=0, contagem=n))
        nav.append(dict(separador=True))
        for f in self.pastas_utilizador():
            nav.append(dict(nome=f['nome'], caminho=f['caminho'], icone=f['icone'], nivel=0, fixado=True))
        for c in self._fixadas():
            if e_rede(c) or os.path.isdir(c):
                nav.append(dict(nome=os.path.basename(c) or c, caminho=c, icone=icone_de(c, True), nivel=0,
                                fixado=True, removivel=True))
        nav.append(dict(nome='Cofre', caminho='', cofre=True, icone='win:cofre', nivel=0, cofreAberto=COFRE_SESSAO['aberto']))
        os.makedirs(LIXO_F, exist_ok=True)
        nav.append(dict(nome='Lixeira', caminho=LIXO_F, icone='win:lixeira', nivel=0))
        for i, e in enumerate(self._etq):
            cor = (e.get('cor') or '#95a5a6').lstrip('#')
            nav.append(dict(nome=e['nome'], caminho=self._pasta_etq(e['nome']),
                            icone='etq:%s:%s' % (cor, e.get('icone') or 'folder'), nivel=0,
                            etiqueta=True, etqIndice=i, padrao=bool(e.get('padrao'))))
        nav.append(dict(nome='Nova etiqueta…', acao='novaEtiqueta', icone='list-add', nivel=0))
        nav.append(dict(separador=True))
        # o espaço do disco do sistema (onde estão também as pastas da pessoa): a barra por baixo de "Este computador"
        uso, txt = uso_de(HOME)
        nav.append(dict(nome='Este computador', caminho='carinae:computador', icone='win:computador', nivel=0,
                        grupo='computador', uso=uso, usoTexto=txt, usoCurto=curto_de(HOME)))
        for d in self._unidades(rapido=True):
            # as partições de um disco junto não aparecem sozinhas: aparece o disco junto
            if d['montado'] and not parte_de_junto(d.get('ponto')):
                nav.append(dict(nome=d['nome'], caminho=d['ponto'], icone=d['icone'], nivel=1, grupo='computador',
                                uso=round(d.get('usado') or 0, 2), usoTexto=d.get('texto') or '',
                                usoCurto=curto_de(d['ponto']) if d.get('ponto') else ''))
        # os discos juntos (Juntar discos: várias partições como um só disco)
        for j in ler_juntos():
            if j.get('ponto') and os.path.ismount(j['ponto']):
                uso, txt = uso_de(j['ponto'])
                nav.append(dict(nome=j.get('nome') or 'Disco junto', caminho=j['ponto'], icone='win:disco', nivel=1,
                                grupo='computador', uso=uso, usoTexto=txt, usoCurto=curto_de(j['ponto'])))
        nav.append(dict(nome='Rede', caminho='carinae:rede', icone='win:rede', nivel=0, grupo='rede'))
        for i, r in enumerate(self._redes):
            ponto = self._ponto_gvfs(r.get('url', ''))
            ligado = bool(ponto) and gvfs_ligado(ponto)
            uso, txt = self._uso_rede.get(ponto, (-1, '')) if ligado else (-1, '')
            curto = self._uso_rede_curto.get(ponto, '') if ligado else ''
            if ligado and time.time() - self._uso_rede_t.get(ponto, 0) > 60:
                self._medir_rede(ponto)
            nav.append(dict(nome=r.get('nome') or r['url'], caminho=ponto if ligado else '', icone='win:disco-rede',
                            nivel=1, grupo='rede', rede=True, redeIndice=i, ligado=ligado, uso=uso, usoTexto=txt,
                            usoCurto=curto))
        return nav

    FIXADAS = os.path.join(HOME, '.config/carinaeos/arquivos-fixadas.json')

    def _fixadas(self):
        try:
            return [c for c in json.load(open(self.FIXADAS, encoding='utf-8')) if isinstance(c, str)]
        except Exception:
            return []

    @Slot(str)
    def fixar(self, caminho):
        lista = self._fixadas()
        if caminho in lista or not os.path.isdir(caminho):
            return
        lista.append(caminho)
        os.makedirs(os.path.dirname(self.FIXADAS), exist_ok=True)
        json.dump(lista, open(self.FIXADAS, 'w', encoding='utf-8'), ensure_ascii=False)
        self.mudou.emit()
        self.aviso.emit('Afixado no Acesso rápido')

    @Slot(str)
    def desafixar(self, caminho):
        lista = [c for c in self._fixadas() if c != caminho]
        os.makedirs(os.path.dirname(self.FIXADAS), exist_ok=True)
        json.dump(lista, open(self.FIXADAS, 'w', encoding='utf-8'), ensure_ascii=False)
        self.mudou.emit()

    # ---- onde estamos ------------------------------------------------------------------------------
    @Property(str, notify=caminhoMudou)
    def pagina(self):
        return self._caminho[8:] if self._caminho.startswith('carinae:') else ''

    @Property('QVariantMap', notify=paginaMudou)
    def dadosPagina(self):
        return self._pagina_dados

    def _nome_unidade(self, ponto):
        for d in self._unidades(rapido=True):
            if d['montado'] and d['ponto'] == ponto:
                return d['nome'], d['icone']
        return None, None

    @Property('QVariantList', notify=caminhoMudou)
    def migalhas(self):
        """A barra de endereço por partes: [{nome, caminho, icone}]."""
        c = self._caminho
        if c.startswith('carinae:'):
            return [dict(nome=self.PAGINAS.get(c, c), caminho=c, icone=self._icone_pagina(c))]
        partes = []
        gvfs = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/run/user/%d' % os.getuid()), 'gvfs')
        if c == HOME or c.startswith(HOME + '/'):
            base, nome0, ic0 = HOME, os.path.basename(HOME), 'win:inicio'
            partes.append(dict(nome=nome0, caminho=HOME, icone=ic0))
        elif c.startswith(gvfs + '/'):
            seg = c[len(gvfs) + 1:].split('/')[0]
            m = dict(re.findall(r'(\w+)=([^,]+)', seg))
            base = os.path.join(gvfs, seg)
            partes.append(dict(nome='Rede', caminho='carinae:rede', icone='win:rede'))
            partes.append(dict(nome='%s (\\\\%s)' % (m.get('share', ''), m.get('server', '')), caminho=base,
                               icone='win:disco-rede'))
        else:
            # a unidade mais funda que contém o caminho
            base = '/'
            for d in self._unidades(rapido=True):
                if d['montado'] and (c == d['ponto'] or c.startswith(d['ponto'].rstrip('/') + '/')):
                    if len(d['ponto']) >= len(base):
                        base = d['ponto']
            n = ic = None
            for j in ler_juntos():
                pj = (j.get('ponto') or '').rstrip('/')
                if pj and (c == pj or c.startswith(pj + '/')):
                    base, n, ic = pj, j.get('nome') or os.path.basename(pj), 'win:disco'
            partes.append(dict(nome='Este computador', caminho='carinae:computador', icone='win:computador'))
            if not n:
                n, ic = self._nome_unidade(base)
            partes.append(dict(nome=n or ('Sistema' if base == '/' else os.path.basename(base)), caminho=base,
                               icone=ic or 'win:disco'))
        resto = c[len(base):].strip('/')
        atual = base
        for seg in [x for x in resto.split('/') if x]:
            atual = os.path.join(atual, seg)
            partes.append(dict(nome=seg, caminho=atual, icone=''))
        return partes

    @staticmethod
    def _icone_pagina(c):
        return {'carinae:inicio': 'win:inicio', 'carinae:computador': 'win:computador', 'carinae:rede': 'win:rede',
                'carinae:galeria': 'win:galeria', 'carinae:entrada': 'win:entrada'}.get(c, 'system-search')

    @Property(str, notify=caminhoMudou)
    def titulo(self):
        c = self._caminho
        if c.startswith('carinae:'):
            return self.PAGINAS.get(c, c)
        if os.path.abspath(c) == os.path.abspath(self.COFRE):
            return 'Cofre'
        m = self.migalhas
        return m[-1]['nome'] if m else (os.path.basename(c) or c)

    @Property(str, notify=caminhoMudou)
    def iconeAtual(self):
        c = self._caminho
        if c.startswith('carinae:'):
            return self._icone_pagina(c)
        m = self.migalhas
        if m and m[-1].get('icone'):
            return m[-1]['icone']
        return icone_de(c, True)

    # ---- as páginas especiais --------------------------------------------------------------------
    def _carregar_pagina(self):
        c = self._caminho
        if c == 'carinae:inicio':
            self._pagina_dados = dict(rapido=self.pastas_utilizador() + [
                dict(nome=os.path.basename(x), caminho=x, icone=icone_de(x, True)) for x in self._fixadas()
                if e_rede(x) or os.path.isdir(x)], recentes=self._recentes())
        elif c == 'carinae:computador':
            self._pagina_dados = dict(pastas=self.pastas_utilizador(),
                                      unidades=[d for d in self._unidades() if not parte_de_junto(d.get('ponto'))],
                                      redes=self.redes)
        elif c == 'carinae:rede':
            self._pagina_dados = dict(redes=self.redes, servidores=self._servidores, aProcurar=True)
            self._procurar_servidores()
        elif c == 'carinae:galeria':
            self._pagina_dados = dict()
            self._carregar_galeria()
            return
        elif c == 'carinae:pesquisa':
            return
        elif c == 'carinae:entrada':
            self._itens = self._entrada_itens()
            self._entrada_cache = (time.time(), len(self._itens))
            self._pagina_dados = dict(fontes=[dict(nome=os.path.basename(p), caminho=p) for p in self._entrada_fontes()],
                                      total=len(self._itens))
            self._vigiar_entrada()
        self.paginaMudou.emit()

    def _recentes(self, maximo=24):
        """Os ficheiros abertos há pouco (o mesmo registo que o GTK e o Qt usam)."""
        f = os.path.join(HOME, '.local/share/recently-used.xbel')
        saida, vistos = [], set()
        try:
            import xml.etree.ElementTree as ET
            raiz = ET.parse(f).getroot()
            marcas = []
            for b in raiz.findall('bookmark'):
                href = b.get('href', '')
                if not href.startswith('file://'):
                    continue
                marcas.append((b.get('visited') or b.get('modified') or '', urllib.parse.unquote(href[7:])))
            marcas.sort(reverse=True)
            redes = montagens_rede()
            for quando, cam in marcas:
                # os recentes que estão na rede ficam de fora: ver se ainda existem obrigava a ir ao servidor
                if cam.startswith(GVFS + '/') or any(cam.startswith(m.rstrip('/') + '/') for m in redes):
                    continue
                if cam in vistos or not os.path.exists(cam):
                    continue
                vistos.add(cam)
                saida.append(self._fazer_item(cam))
                if len(saida) >= maximo:
                    break
        except Exception:
            pass
        return saida

    # ---- «O que mudou?»: o que é novo, alterado, apagado ou mudou de nome desde a última visita à pasta ------
    @Property('QVariantMap', notify=mudou)
    def mudancas(self):
        return getattr(self, '_mudancas', {}) or {}

    @Property(bool, notify=mudou)
    def tempoLigado(self):
        return tempo_ligado()

    @Slot(bool)
    def ligarTempo(self, sim):
        os.makedirs(os.path.dirname(TEMPO_CFG), exist_ok=True)
        with open(TEMPO_CFG, 'w', encoding='utf-8') as f:
            f.write('sim\n' if sim else 'nao\n')
        self._base_visita = None
        self._so_mudancas = False
        self._listar()
        self._pedir_nav()
        self.aviso.emit('«O que mudou» e Entrada ligados' if sim else '«O que mudou» e Entrada desligados')

    @staticmethod
    def _visita_ficheiro(pasta):
        h = hashlib.sha1(pasta.encode('utf-8', 'surrogateescape')).hexdigest()
        return os.path.join(DADOS_TEMPO, 'visitas', h + '.json')

    def _retrato(self, pasta):
        """{nome: [tamanho, mtime, inode, pasta]} dos itens visíveis; None se a pasta não se deve comparar."""
        if not tempo_ligado() or ESCOLHER or pasta.startswith('carinae:') or e_rede(pasta):
            return None
        if pasta == '/' or any(pasta == s or pasta.startswith(s + '/') for s in TEMPO_SISTEMA):
            return None
        if any(p in TEMPO_IGNORAR or p.startswith('.') for p in pasta.split('/') if p):
            return None             # pastas de compilação, caches e pastas ocultas: só ruído
        try:
            nomes = [n for n in os.listdir(pasta) if not n.startswith('.')]
        except OSError:
            return None
        if len(nomes) > TEMPO_MAX:
            return None
        r = {}
        for n in nomes:
            try:
                st = os.stat(os.path.join(pasta, n))
            except OSError:
                continue
            pasta_ = os.path.isdir(os.path.join(pasta, n))
            r[n] = [0 if pasta_ else st.st_size, st.st_mtime_ns, st.st_ino, pasta_]   # data ao nanossegundo
        return r

    def _gravar_visita(self, pasta, retrato):
        if getattr(self, '_ultima_gravada', None) == (pasta, retrato):
            return                  # nada mudou desde a última vez: não se escreve no disco
        self._ultima_gravada = (pasta, retrato)
        f = self._visita_ficheiro(pasta)
        try:
            os.makedirs(os.path.dirname(f), exist_ok=True)
            tmp = f + '.tmp'
            with open(tmp, 'w', encoding='utf-8') as o:
                json.dump(dict(pasta=pasta, quando=time.time(), itens=retrato), o, ensure_ascii=False)
            os.replace(tmp, f)
        except OSError:
            pass

    def _atualizar_mudancas(self, itens):
        c = self._caminho
        self._mudancas = {}
        agora = self._retrato(c)
        if agora is None:
            self._base_visita = None
            return itens
        base = getattr(self, '_base_visita', None)
        if base is None or base[0] != c:
            # entrou agora nesta pasta: a base é o que lá estava da última vez que a viu
            antes = None
            try:
                with open(self._visita_ficheiro(c), encoding='utf-8') as f:
                    d = json.load(f)
                if d.get('pasta') == c and isinstance(d.get('itens'), dict):
                    antes = d['itens']
                    self._base_quando = d.get('quando')     # a última vez que a pasta foi vista
            except (OSError, ValueError):
                pass
            self._base_visita = base = (c, antes)
            self._so_mudancas = False
        self._gravar_visita(c, agora)
        antes = base[1]
        if antes is None:
            return itens            # primeira visita: só fica guardado
        novos, alterados, apagados, renomeados = comparar_retratos(antes, agora)
        total = len(novos) + len(alterados) + len(apagados) + len(renomeados)
        if not total:
            return itens
        partes = []
        if novos:
            partes.append(_plural(len(novos), 'novo', 'novos'))
        if alterados:
            partes.append(_plural(len(alterados), 'alterado', 'alterados'))
        if apagados:
            partes.append(_plural(len(apagados), 'saiu', 'saíram'))
        if renomeados:
            partes.append(_plural(len(renomeados), 'com outro nome', 'com outro nome'))
        detalhe = []
        if apagados:
            detalhe.append('Saíram: ' + ', '.join(apagados[:4]) + ('…' if len(apagados) > 4 else ''))
        if renomeados:
            detalhe.append('Mudaram de nome: ' + ', '.join('%s → %s' % p for p in renomeados[:3])
                           + ('…' if len(renomeados) > 3 else ''))
        lista = self._detalhar_mudancas(c, base, novos, alterados, apagados, renomeados)
        self._mudancas = dict(lista=lista, total=total, novos=len(novos), alterados=len(alterados), apagados=len(apagados),
                              renomeados=len(renomeados), texto='Desde a última visita: ' + ', '.join(partes),
                              detalhe='  ·  '.join(detalhe), soMudancas=bool(getattr(self, '_so_mudancas', False)))
        marca_ = {n: 'novo' for n in novos}
        marca_.update({n: 'alterado' for n in alterados})
        marca_.update({novo: 'renomeado' for _, novo in renomeados})
        for it in itens:
            it['mudanca'] = marca_.get(it['nome'], '')
        if getattr(self, '_so_mudancas', False):
            itens = [it for it in itens if it['mudanca']]
        return itens

    def _detalhar_mudancas(self, pasta, base, novos, alterados, apagados, renomeados):
        """[dict(nome, tipo, texto, quando)]: para onde foi / de onde veio cada um (pelo registo de movimentos do
        Documentos); o que não passou pelo Documentos diz só quando mudou."""
        movs = movimentos_ler()
        real = os.path.realpath(pasta)
        desde = getattr(self, '_base_quando', None)
        def mov(cond):
            for m in movs:                       # o mais recente primeiro
                try:
                    if cond(m):
                        return m
                except Exception:
                    continue
            return None
        def quando_ficheiro(n):
            try:
                st = os.stat(os.path.join(pasta, n))
                return max(st.st_mtime, st.st_ctime)
            except OSError:
                return 0
        r = []
        for n in apagados:
            m = mov(lambda m: os.path.realpath(m.get('de', '')) == real and m.get('nome_antes') == n)
            if m and m.get('para'):
                r.append(dict(nome=n, tipo='saiu', quando=m['quando'],
                              texto='%s para %s, %s' % ('Transferido' if m.get('acao') == 'Transferido' else m.get('acao', 'Saiu'),
                                                        _lugar_amigavel(m['para']), _quando_txt(m['quando']))))
            elif m:
                r.append(dict(nome=n, tipo='saiu', quando=m['quando'],
                              texto='%s, %s' % (m.get('acao', 'Apagado'), _quando_txt(m['quando']))))
            else:
                r.append(dict(nome=n, tipo='saiu', quando=0,
                              texto='Saiu desta pasta (não foi pelo Documentos)' + (', depois de %s' % _quando_txt(desde) if desde else '')))
        for n in novos:
            m = mov(lambda m: os.path.realpath(m.get('para', '')) == real and m.get('nome') == n)
            if m:
                r.append(dict(nome=n, tipo='novo', quando=m['quando'],
                              texto='%s de %s, %s' % ('Veio' if m.get('acao') == 'Transferido' else 'Copiado', _lugar_amigavel(m['de']),
                                                      _quando_txt(m['quando']))))
            else:
                q = quando_ficheiro(n)
                r.append(dict(nome=n, tipo='novo', quando=q, texto='Chegou, ' + _quando_txt(q) if q else 'Chegou'))
        for n in alterados:
            q = quando_ficheiro(n)
            r.append(dict(nome=n, tipo='alterado', quando=q, texto='Alterado, ' + _quando_txt(q) if q else 'Alterado'))
        for velho, novo in renomeados:
            r.append(dict(nome=novo, tipo='renomeado', quando=quando_ficheiro(novo), texto='Antes chamava-se «%s»' % velho))
        r.sort(key=lambda x: -(x['quando'] or 0))
        return r[:200]

    @Slot()
    def marcarVisto(self):
        c = self._caminho
        agora = self._retrato(c)
        if agora is not None:
            self._base_visita = (c, agora)
            self._base_quando = time.time()
            self._gravar_visita(c, agora)
        self._so_mudancas = False
        self._listar()

    @Slot(bool)
    def mostrarSoMudancas(self, sim):
        self._so_mudancas = bool(sim)
        self._selecao = []
        self._listar()

    # ---- Entrada: o que chegou (Transferências e Capturas de tela) e ainda não foi arrumado -------------
    ENTRADA_F = os.path.join(DADOS_TEMPO, 'entrada.json')

    def _entrada_fontes(self):
        fontes = [f['caminho'] for f in self.pastas_utilizador() if f['icone'] == 'win:pasta-transferencias']
        imagens = next((f['caminho'] for f in self.pastas_utilizador() if f['icone'] == 'win:pasta-imagens'),
                       os.path.join(HOME, 'Imagens'))
        for n in ('Capturas de tela', 'Capturas de ecrã', 'Screenshots'):
            p = os.path.join(imagens, n)
            if os.path.isdir(p) and p not in fontes:
                fontes.append(p)
        return fontes

    def _entrada_estado(self):
        try:
            with open(self.ENTRADA_F, encoding='utf-8') as f:
                d = json.load(f)
            if isinstance(d.get('feitos'), dict) and d.get('desde'):
                return d
        except (OSError, ValueError):
            pass
        d = dict(desde=time.time() - ENTRADA_DIAS * 86400, feitos={})
        self._entrada_gravar(d)
        return d

    def _entrada_gravar(self, d):
        try:
            os.makedirs(os.path.dirname(self.ENTRADA_F), exist_ok=True)
            tmp = self.ENTRADA_F + '.tmp'
            with open(tmp, 'w', encoding='utf-8') as o:
                json.dump(d, o, ensure_ascii=False)
            os.replace(tmp, self.ENTRADA_F)
        except OSError:
            pass

    def _entrada_itens(self, so_contar=False):
        if not tempo_ligado():
            return []
        d = self._entrada_estado()
        desde, feitos = d['desde'], d['feitos']
        achados = []
        for fonte in self._entrada_fontes():
            try:
                nomes = os.listdir(fonte)
            except OSError:
                continue
            for n in nomes:
                if n.startswith('.') or n.lower().endswith(PARCIAIS):
                    continue
                p = os.path.join(fonte, n)
                try:
                    st = os.stat(p)
                except OSError:
                    continue
                if os.path.isdir(p):
                    continue
                chegou = max(st.st_mtime, st.st_ctime)
                if chegou < desde or feitos.get(p) == int(st.st_mtime):
                    continue
                achados.append((chegou, p))
        achados.sort(reverse=True)
        if so_contar:
            return achados
        itens = []
        for _, p in achados[:500]:
            try:
                it = self._fazer_item(p)
            except Exception:
                continue
            it['mudanca'] = 'novo'
            itens.append(it)
        return itens

    def _entrada_destino(self):
        """onde fica o que se envia para a Entrada: a pasta das Transferências (a primeira fonte)"""
        f = [p for p in self._entrada_fontes() if os.path.isdir(p)]
        return f[0] if f else ''

    def _entrada_reabrir(self, origens, pasta):
        """o que se manda para a Entrada tem de aparecer lá, mesmo que antes tenha sido marcado «Feito»"""
        try:
            d = self._entrada_estado()
            mudou = False
            for o in origens:
                alvo = os.path.join(pasta, os.path.basename(o.rstrip('/')))
                if d['feitos'].pop(alvo, None) is not None:
                    mudou = True
            if mudou:
                self._entrada_gravar(d)
            self._entrada_cache = None
        except Exception:
            pass

    def _entrada_contagem(self):
        """para a barra lateral: no máximo uma contagem a cada 5 s (a barra refaz-se a cada clique)"""
        agora = time.time()
        cache = getattr(self, '_entrada_cache', None)
        if cache and agora - cache[0] < 5:
            return cache[1]
        try:
            n = len(self._entrada_itens(so_contar=True))
        except Exception:
            n = 0
        self._entrada_cache = (agora, n)
        return n

    def _vigiar_entrada(self):
        antigos = self._vigia.directories() + self._vigia.files()
        if antigos:
            self._vigia.removePaths(antigos)
        fontes = [p for p in self._entrada_fontes() if os.path.isdir(p)]
        if fontes:
            self._vigia.addPaths(fontes)

    @Slot('QVariantList')
    def entradaFeito(self, caminhos):
        """Tira da Entrada sem apagar nada (se o ficheiro mudar outra vez, volta a aparecer)."""
        d = self._entrada_estado()
        n = 0
        feitos = []
        for p in caminhos or []:
            try:
                d['feitos'][p] = int(os.stat(p).st_mtime)
                n += 1
                feitos.append(dict(nome=os.path.basename(p), de=_lugar_amigavel(os.path.dirname(p)),
                                   para=_lugar_amigavel(os.path.dirname(p)), caminho=p, acao='Feito (ficou onde estava)'))
            except OSError:
                pass
        entrada_historico_juntar(feitos)
        # não deixar a lista crescer para sempre: esquecer o que já não existe
        d['feitos'] = {p: m for p, m in d['feitos'].items() if os.path.exists(p)}
        self._entrada_gravar(d)
        self._entrada_cache = None
        self._selecao = []
        self._listar()
        self._pedir_nav()
        if n:
            self.aviso.emit('%s fora da Entrada (nada foi apagado)' % _plural(n, 'ficheiro', 'ficheiros'))

    @Property('QVariantList', notify=mudou)
    def entradaHistorico(self):
        """o histórico da Entrada, os mais recentes primeiro (os últimos 300 para a lista)"""
        r = []
        for h in entrada_historico_ler()[:300]:
            try:
                q = time.localtime(float(h.get('quando', 0)))
            except (TypeError, ValueError):
                continue
            c = h.get('caminho') or ''
            r.append(dict(data=time.strftime('%d/%m/%Y', q), hora=time.strftime('%H:%M', q), nome=h.get('nome', ''),
                          de=h.get('de', ''), para=h.get('para', ''), acao=h.get('acao', ''), caminho=c,
                          existe=bool(c) and os.path.exists(c)))
        return r

    @Slot()
    def limparHistoricoEntrada(self):
        with _hist_trinco:
            try:
                os.remove(ENTRADA_HIST)
            except OSError:
                pass
        self.mudou.emit()

    @Slot()
    def entradaFeitoSelecao(self):
        self.entradaFeito([self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)])

    @Slot()
    def entradaTudoFeito(self):
        self.entradaFeito([it['caminho'] for it in self._itens])

    def _carregar_galeria(self):
        """Todas as fotos e vídeos de Imagens e Vídeos (as mais novas primeiro), como a Galeria do Windows."""
        pastas = [f['caminho'] for f in self.pastas_utilizador() if f['icone'] in ('win:pasta-imagens', 'win:pasta-videos')]

        def trabalhar():
            achados = []
            for raiz in pastas:
                for d, subs, fichs in os.walk(raiz):
                    subs[:] = [x for x in subs if not x.startswith('.')]
                    for n in fichs:
                        if os.path.splitext(n)[1].lower() in (IMAGENS | VIDEOS):
                            cam = os.path.join(d, n)
                            try:
                                achados.append((os.stat(cam).st_mtime, cam))
                            except OSError:
                                pass
                    if len(achados) > 4000:
                        break
            achados.sort(reverse=True)
            self._galeria = [self._fazer_item(c) for _, c in achados[:1500]]
            QMetaObject.invokeMethod(self, '_fimGaleria', Qt.QueuedConnection)

        threading.Thread(target=trabalhar, daemon=True).start()

    @Slot()
    def _fimGaleria(self):
        if self._caminho == 'carinae:galeria':
            self._itens = getattr(self, '_galeria', [])
            self.mudou.emit()

    # ---- unidades (Este computador) --------------------------------------------------------------
    def _unidades(self, rapido=False):
        """Discos e pens: montados (com o espaço usado) e não montados (montam-se com um clique)."""
        if rapido and getattr(self, '_unid_cache', None) and time.time() - self._unid_t < 5:
            return self._unid_cache
        saida = []
        try:
            r = subprocess.run(['lsblk', '-J', '-b', '-o', 'NAME,PATH,LABEL,FSTYPE,SIZE,MOUNTPOINT,TYPE,RM,HOTPLUG,PARTTYPENAME,TRAN'],
                               capture_output=True, text=True, timeout=5)
            arvore = json.loads(r.stdout or '{}').get('blockdevices', [])
        except Exception:
            arvore = []
        uteis = ('ext4', 'ext3', 'ext2', 'btrfs', 'xfs', 'ntfs', 'ntfs3', 'vfat', 'exfat', 'f2fs', 'iso9660', 'udf', 'hfsplus')

        def percorrer(nos, pai_usb):
            for n in nos:
                usb = pai_usb or n.get('tran') == 'usb' or bool(n.get('rm')) or bool(n.get('hotplug'))
                filhos = n.get('children') or []
                if filhos:
                    percorrer(filhos, usb)
                    continue
                fs = n.get('fstype') or ''
                if fs not in uteis:
                    continue
                ponto = n.get('mountpoint') or ''
                tipo_part = (n.get('parttypename') or '').lower()
                tam = int(n.get('size') or 0)
                # fora: a partição EFI, a de arranque e as pequenas de sistema (recuperação, "reservado")
                if ponto in ('/boot/efi', '/boot', '/efi') or 'efi' in tipo_part or 'recovery' in tipo_part:
                    continue
                if 'reserved' in tipo_part or (tam and tam < 600 * 1024 * 1024 and not usb):
                    continue
                rotulo = n.get('label') or ''
                if ponto == '/':
                    nome, icone = 'Sistema CarinaeOS', 'win:disco-sistema'
                else:
                    nome = rotulo or ('Unidade USB' if usb else 'Disco local')
                    icone = 'win:disco-usb' if usb else 'win:disco'
                d = dict(nome=nome, dispositivo=n.get('path') or '', ponto=ponto, montado=bool(ponto), fs=fs,
                         icone=icone, usb=usb, total=tam, livre=0, usado=0.0,
                         texto=tamanho_legivel(tam))
                if ponto:
                    try:
                        st = os.statvfs(ponto)
                        total = st.f_blocks * st.f_frsize
                        livre = st.f_bavail * st.f_frsize
                        d.update(total=total, livre=livre, usado=(1 - livre / total) if total else 0,
                                 texto='%s livres de %s' % (tamanho_legivel(livre), tamanho_legivel(total)))
                    except OSError:
                        pass
                else:
                    d['texto'] = '%s · não montado' % tamanho_legivel(tam)
                saida.append(d)

        percorrer(arvore, False)
        saida.sort(key=lambda d: (d['ponto'] != '/', d['usb'], not d['montado'], d['nome'].lower()))
        self._unid_cache, self._unid_t = saida, time.time()
        return saida

    @Slot(str)
    def abrirUnidade(self, dispositivo):
        """Clique numa unidade: se não está montada, monta (o polkit pede a senha se for preciso)."""
        for d in self._unidades():
            if d['dispositivo'] != dispositivo:
                continue
            if d['montado']:
                self.entrar(d['ponto'])
                return
            self.aviso.emit('A abrir %s…' % d['nome'])

            def montar():
                r = subprocess.run(['udisksctl', 'mount', '-b', dispositivo, '--no-user-interaction'],
                                   capture_output=True, text=True, timeout=120)
                if r.returncode != 0 and 'NotAuthorized' in (r.stderr or ''):
                    r = subprocess.run(['udisksctl', 'mount', '-b', dispositivo], capture_output=True, text=True,
                                       timeout=300)
                m = re.search(r' at (.+?)\.?$', (r.stdout or '').strip())
                ponto = m.group(1) if m else ''
                QMetaObject.invokeMethod(self, '_fimMontar', Qt.QueuedConnection, Q_ARG(str, ponto),
                                         Q_ARG(str, (r.stderr or '').strip()))

            threading.Thread(target=montar, daemon=True).start()
            return

    @Slot(str, str)
    def _fimMontar(self, ponto, erro):
        self._unid_cache = None
        if ponto and gvfs_ligado(ponto):
            self.entrar(ponto)
        else:
            self.aviso.emit('Não consegui abrir a unidade: %s' % (erro.split(':')[-1].strip() or 'erro'))
        self.mudou.emit()

    @Slot(str)
    def ejetarUnidade(self, dispositivo):
        def ejetar():
            r = subprocess.run(['udisksctl', 'unmount', '-b', dispositivo], capture_output=True, text=True, timeout=60)
            if r.returncode == 0:
                subprocess.run(['udisksctl', 'power-off', '-b', re.sub(r'p?\d+$', '', dispositivo)],
                               capture_output=True, timeout=30)
            QMetaObject.invokeMethod(self, '_fimEjetar', Qt.QueuedConnection,
                                     Q_ARG(str, '' if r.returncode == 0 else (r.stderr or 'ocupada').strip()))
        if self._caminho.startswith('/media') or self._caminho.startswith('/run/media'):
            self.entrar('carinae:computador')
        threading.Thread(target=ejetar, daemon=True).start()

    @Slot(str)
    def _fimEjetar(self, erro):
        self._unid_cache = None
        self.aviso.emit('Já pode retirar a unidade' if not erro else 'Não consegui ejetar: %s' % erro)
        self._listar()

    # ---- rede: descobrir computadores e as partilhas deles -----------------------------------------
    def _procurar_servidores(self):
        if self._a_procurar_rede:
            return
        self._a_procurar_rede = True

        def procurar():
            achados = {}
            if shutil.which('avahi-browse'):
                try:
                    r = subprocess.run(['avahi-browse', '-tpr', '_smb._tcp'], capture_output=True, text=True, timeout=8)
                    for linha in r.stdout.splitlines():
                        c = linha.split(';')
                        if c[0] == '=' and len(c) > 7 and c[2] == 'IPv4':
                            achados[c[3]] = dict(nome=c[3].replace('\\032', ' '), host=c[6].rstrip('.'), ip=c[7])
                except Exception:
                    pass
            try:
                r = subprocess.run(['gio', 'list', '-a', 'standard::display-name,standard::target-uri', 'network:///'],
                                   capture_output=True, text=True, timeout=8)
                for linha in r.stdout.splitlines():
                    m = re.search(r'standard::target-uri=smb://([^/\s]+)', linha)
                    nm = re.search(r'standard::display-name=(.+?)(\s+standard::|$)', linha)
                    if m:
                        host = m.group(1)
                        if not any(a['host'].split('.')[0].lower() == host.split('.')[0].lower() for a in achados.values()):
                            achados[host] = dict(nome=(nm.group(1) if nm else host), host=host, ip='')
            except Exception:
                pass
            lista = sorted(achados.values(), key=lambda a: a['nome'].lower())
            QMetaObject.invokeMethod(self, '_fimProcurar', Qt.QueuedConnection, Q_ARG(str, json.dumps(lista)))

        threading.Thread(target=procurar, daemon=True).start()

    @Slot(str)
    def _fimProcurar(self, dados):
        self._a_procurar_rede = False
        self._servidores = json.loads(dados)
        if self._caminho == 'carinae:rede':
            self._pagina_dados = dict(redes=self.redes, servidores=self._servidores, aProcurar=False)
            self.paginaMudou.emit()

    @Slot()
    def procurarRede(self):
        if self._caminho == 'carinae:rede':
            self._pagina_dados = dict(redes=self.redes, servidores=self._servidores, aProcurar=True)
            self.paginaMudou.emit()
        self._procurar_servidores()

    @Slot(str, str, str, str)
    def explorarServidor(self, host, utilizador, senha, dominio):
        """As pastas partilhadas de um computador (\\\\servidor)."""
        self.aviso.emit('A ver as pastas partilhadas de %s…' % host)

        def ver():
            cmd = ['smbclient', '-g', '-L', '//' + host]
            amb = dict(os.environ)
            if utilizador:
                cmd += ['-U', (dominio + '\\' if dominio else '') + utilizador]
                amb['PASSWD'] = senha
            else:
                cmd += ['-N']
            try:
                r = subprocess.run(cmd, capture_output=True, text=True, timeout=20, env=amb)
                saida = r.stdout + r.stderr
            except FileNotFoundError:
                saida = 'ERRO: falta o smbclient (sudo apt install smbclient)'
            except Exception as e:
                saida = 'ERRO: %s' % e
            partilhas = []
            for linha in saida.splitlines():
                c = linha.split('|')
                if len(c) >= 2 and c[0] == 'Disk' and not c[1].endswith('$'):
                    partilhas.append(dict(nome=c[1], comentario=c[2] if len(c) > 2 else ''))
            precisa = any(t in saida for t in ('NT_STATUS_ACCESS_DENIED', 'NT_STATUS_LOGON_FAILURE',
                                               'NT_STATUS_ACCOUNT_RESTRICTED'))
            QMetaObject.invokeMethod(self, '_fimExplorar', Qt.QueuedConnection, Q_ARG(str, host),
                                     Q_ARG(str, json.dumps(partilhas)), Q_ARG(bool, precisa and not partilhas),
                                     Q_ARG(str, '' if partilhas or precisa else saida.strip().splitlines()[-1:][0]
                                           if saida.strip() else 'sem resposta'), Q_ARG(str, utilizador))

        threading.Thread(target=ver, daemon=True).start()

    @Slot(str, str, bool, str, str)
    def _fimExplorar(self, host, partilhas, precisa, erro, utilizador):
        if precisa:
            self.pedeCredenciais.emit('host:' + host, 'Ligar a \\\\%s' % host, utilizador)
            return
        lista = json.loads(partilhas)
        if not lista:
            self.aviso.emit('Não vi pastas partilhadas em %s (%s)' % (host, erro))
            return
        self._caminho = 'carinae:servidor'
        self.PAGINAS['carinae:servidor'] = '\\\\' + host
        self._pagina_dados = dict(host=host, partilhas=lista, utilizador=utilizador)
        if self._historico[self._pos:self._pos + 1] != [self._caminho]:
            self._historico = self._historico[:self._pos + 1] + [self._caminho]
            self._pos = len(self._historico) - 1
        self._itens = []
        self.mudou.emit()
        self.caminhoMudou.emit()
        self.paginaMudou.emit()

    @Slot(str, str, str, str, str, bool)
    def mapearRede(self, pasta, utilizador, senha, dominio, nome, religar):
        """"Mapear unidade de rede": \\\\servidor\\partilha (ou smb://servidor/partilha)."""
        url = self._para_smb(pasta)
        if not url:
            self.aviso.emit('Escreva a pasta como \\\\servidor\\partilha')
            return
        existente = next((i for i, r in enumerate(self._redes) if r.get('url') == url), -1)
        reg = dict(nome=(nome or '').strip() or self._nome_partilha(url), url=url, religar=bool(religar),
                   utilizador=utilizador or '', dominio=dominio or '')
        if existente >= 0:
            self._redes[existente] = reg
            indice = existente
        else:
            self._redes.append(reg)
            indice = len(self._redes) - 1
        self._gravar_redes()
        self.mudou.emit()
        self._ligar(indice, utilizador, senha, dominio)

    @staticmethod
    def _para_smb(texto):
        t = (texto or '').strip()
        if t.startswith('\\\\') or t.startswith('//'):
            t = 'smb://' + t[2:].replace('\\', '/')
        if not t.startswith('smb://'):
            return ''
        resto = t[6:].strip('/')
        return 'smb://' + resto if resto else ''

    @staticmethod
    def _nome_partilha(url):
        partes = [x for x in url[6:].split('/') if x]
        host = partes[0].split('@')[-1] if partes else ''
        return '%s (\\\\%s)' % (partes[1], host) if len(partes) > 1 else '\\\\' + host

    def _ligar(self, indice, utilizador, senha, dominio):
        url = self._redes[indice]['url']
        self.aviso.emit('A ligar a %s…' % self._redes[indice].get('nome', url))

        def tentar():
            ok, erro = self._montar_gio(url, utilizador, senha, dominio)
            QMetaObject.invokeMethod(self, '_fimLigarRede', Qt.QueuedConnection,
                                     Q_ARG(int, indice), Q_ARG(str, '' if ok else erro))

        threading.Thread(target=tentar, daemon=True).start()

    @Slot(str, str, str, str)
    def responderCredenciais(self, alvo, utilizador, senha, dominio):
        if alvo.startswith('host:'):
            self.explorarServidor(alvo[5:], utilizador, senha, dominio)
        elif alvo.startswith('rede:'):
            i = int(alvo[5:])
            if 0 <= i < len(self._redes):
                self._redes[i]['utilizador'] = utilizador
                self._redes[i]['dominio'] = dominio
                self._gravar_redes()
                self._ligar(i, utilizador, senha, dominio)

    @Slot(str, str)
    def abrirPartilha(self, host, partilha):
        url = 'smb://%s/%s' % (host, partilha)
        ut = self._pagina_dados.get('utilizador', '') if isinstance(self._pagina_dados, dict) else ''
        ponto = self._ponto_gvfs(url)
        if ponto and gvfs_ligado(ponto):
            self.entrar(ponto)
            return
        self.mapearRede(url, ut, '', '', '', False)

    # ---- pesquisa (Enter na caixa "Pesquisar") ---------------------------------------------------
    @Slot(str)
    def pesquisar(self, texto):
        texto = (texto or '').strip()
        if not texto:
            return
        raiz = self._caminho if not self._caminho.startswith('carinae:') else HOME
        if self._caminho == 'carinae:pesquisa':
            raiz = getattr(self, '_raiz_pesquisa', HOME)
        self._raiz_pesquisa = raiz
        self._pesquisa = texto
        self.PAGINAS['carinae:pesquisa'] = 'Resultados de "%s" em %s' % (texto, os.path.basename(raiz) or raiz)
        self._caminho = 'carinae:pesquisa'
        if self._historico[self._pos:self._pos + 1] != [self._caminho]:
            self._historico = self._historico[:self._pos + 1] + [self._caminho]
            self._pos = len(self._historico) - 1
        self._itens = []
        self._pagina_dados = dict(aProcurar=True, texto=texto)
        self.caminhoMudou.emit()
        self.paginaMudou.emit()
        self.mudou.emit()
        alvo = texto.lower()
        marca = object()
        self._marca_pesquisa = marca

        def procurar():
            achados = []
            for d, subs, fichs in os.walk(raiz):
                if self._marca_pesquisa is not marca:
                    return
                subs[:] = [x for x in subs if not x.startswith('.')]
                for n in subs + fichs:
                    if alvo in n.lower():
                        achados.append(os.path.join(d, n))
                if len(achados) >= 800:
                    break
            itens = [self._fazer_item(c, local=True) for c in achados]
            self._resultado_pesquisa = itens
            QMetaObject.invokeMethod(self, '_fimPesquisa', Qt.QueuedConnection)

        threading.Thread(target=procurar, daemon=True).start()

    @Slot()
    def _fimPesquisa(self):
        if self._caminho == 'carinae:pesquisa':
            self._itens = getattr(self, '_resultado_pesquisa', [])
            self._pagina_dados = dict(aProcurar=False, texto=self._pesquisa)
            self.paginaMudou.emit()
            self.mudou.emit()

    def _fazer_item(self, p, local=False):
        nome = os.path.basename(p)
        try:
            pasta = os.path.isdir(p)
            st = os.stat(p)
        except OSError:
            pasta, st = False, None
        ext = os.path.splitext(nome)[1].lower()
        return dict(nome=nome, caminho=p, pasta=pasta, icone=icone_de(p, pasta), tipo=nome_tipo(p, pasta),
                    tamanho='' if pasta or not st else tamanho_legivel(st.st_size),
                    tamanhoNum=0 if pasta or not st else st.st_size,
                    data=time.strftime('%d/%m/%Y %H:%M', time.localtime(st.st_mtime)) if st else '',
                    dataNum=st.st_mtime if st else 0,
                    miniatura=(not pasta) and ext in (IMAGENS | VIDEOS), video=ext in VIDEOS,
                    trancado=False, etiquetas=[], local=os.path.dirname(p) if local else '')

    # ---- seleção: o que aparece na barra de estado e no painel de detalhes -----------------------
    @Property(str, notify=mudou)
    def infoSelecao(self):
        sel = [self._itens[i] for i in self._selecao if 0 <= i < len(self._itens)]
        if not sel:
            return ''
        total = sum(i.get('tamanhoNum', 0) for i in sel)
        txt = '1 item selecionado' if len(sel) == 1 else '%d itens selecionados' % len(sel)
        if total and not any(i['pasta'] for i in sel):
            txt += '  ' + tamanho_legivel(total)
        return txt

    @Slot(int)
    def detalhes(self, indice):
        """Propriedades de um item (o tamanho das pastas é contado em segundo plano)."""
        if self._caminho.startswith('carinae:') and not (0 <= indice < len(self._itens)):
            return
        if 0 <= indice < len(self._itens):
            cam = self._itens[indice]['caminho']
        else:
            cam = self._caminho
        self._detalhes_de(cam)

    @Slot(str)
    def detalhesCaminho(self, cam):
        """Propriedades de um sítio da coluna da esquerda (um disco, um disco junto, uma pasta)."""
        if cam and not cam.startswith('carinae:'):
            self._detalhes_de(cam)

    def _detalhes_de(self, cam):
        if e_rede(cam):
            threading.Thread(target=self._detalhes_ler, args=(cam,), daemon=True).start()
        else:
            self._detalhes_ler(cam)

    def _dar_detalhes(self, d):
        if threading.current_thread() is threading.main_thread():
            self.detalhesProntos.emit(d)
        else:
            QMetaObject.invokeMethod(self, '_fimDetalhes', Qt.QueuedConnection, Q_ARG(str, json.dumps(d)))

    def _detalhes_ler(self, cam):
        try:
            st = os.stat(cam)
        except OSError:
            return
        pasta = os.path.isdir(cam)
        import pwd
        try:
            dono = pwd.getpwuid(st.st_uid).pw_name
        except KeyError:
            dono = str(st.st_uid)
        d = dict(nome=os.path.basename(cam) or cam, caminho=cam, pasta=pasta, local=os.path.dirname(cam),
                 tipo=nome_tipo(cam, pasta), icone=icone_de(cam, pasta),
                 tamanho='a calcular…' if pasta else '%s (%s bytes)' % (tamanho_legivel(st.st_size), '{:,}'.format(st.st_size).replace(',', '.')),
                 conteudo='', criado=time.strftime('%d/%m/%Y, %H:%M', time.localtime(st.st_ctime)),
                 modificado=time.strftime('%d/%m/%Y, %H:%M', time.localtime(st.st_mtime)),
                 acedido=time.strftime('%d/%m/%Y, %H:%M', time.localtime(st.st_atime)),
                 permissoes=oct(st.st_mode & 0o777)[2:], dono=dono,
                 somenteLeitura=not os.access(cam, os.W_OK), oculto=os.path.basename(cam).startswith('.'))
        # o Passaporte: de onde veio (o Chrome e o Firefox gravam o endereço no próprio ficheiro)
        for chave, campo in (('user.xdg.origin.url', 'origem'), ('user.xdg.referrer.url', 'origemPagina')):
            try:
                d[campo] = os.getxattr(cam, chave).decode('utf-8', 'replace')
            except (OSError, AttributeError):
                pass
        if pasta and os.path.ismount(cam):
            # um disco (ou um disco junto): o espaço vem do próprio disco, sem contar ficheiro a ficheiro
            fs, dev = '', ''
            try:
                with open('/proc/self/mountinfo', encoding='utf-8') as f:
                    for ln in f:
                        a, _, b = ln.partition(' - ')
                        if a.split()[4].replace('\\040', ' ') == cam:
                            fs, dev = b.split()[0], b.split()[1]
            except (OSError, IndexError):
                pass
            junto = next((j for j in ler_juntos() if (j.get('ponto') or '').rstrip('/') == cam.rstrip('/')), None)
            try:
                sv = os.statvfs(cam)
                total, livre = sv.f_blocks * sv.f_frsize, sv.f_bavail * sv.f_frsize
                usado = max(0, total - sv.f_bfree * sv.f_frsize)
                d.update(tamanho='%s ocupados' % tamanho_legivel(usado),
                         espaco='%s livres de %s (%d%% ocupado)' % (tamanho_legivel(livre), tamanho_legivel(total),
                                                                  round(100 * (1 - livre / total)) if total else 0))
            except OSError:
                pass
            if junto:
                partes = ', '.join(p.get('pasta') or p.get('etiqueta') or os.path.basename(p.get('dispositivo', ''))
                                   for p in junto.get('particoes', []))
                d.update(tipo='Disco junto (%d partições)' % len(junto.get('particoes', [])), conteudo='Partições: ' + partes,
                         sistema='MergerFS')
            else:
                d.update(tipo='Disco', sistema=(fs + ('  ·  ' + dev if dev.startswith('/dev/') else '')).strip())
            self._dar_detalhes(d)
            return
        self._dar_detalhes(d)
        if pasta:
            def contar():
                total = n_f = n_p = 0
                for dd, subs, fichs in os.walk(cam):
                    n_p += len(subs)
                    for f in fichs:
                        try:
                            total += os.lstat(os.path.join(dd, f)).st_size
                            n_f += 1
                        except OSError:
                            pass
                d2 = dict(d, tamanho='%s (%s bytes)' % (tamanho_legivel(total), '{:,}'.format(total).replace(',', '.')),
                          conteudo='%d ficheiros, %d pastas' % (n_f, n_p))
                QMetaObject.invokeMethod(self, '_fimDetalhes', Qt.QueuedConnection, Q_ARG(str, json.dumps(d2)))
            threading.Thread(target=contar, daemon=True).start()

    @Slot(str)
    def _fimDetalhes(self, dados):
        self.detalhesProntos.emit(json.loads(dados))

    # ---- novo / comprimir / extrair / caminho ------------------------------------------------------
    @Slot(str)
    def novoFicheiro(self, tipo):
        if self._caminho.startswith('carinae:'):
            return
        base, ext, conteudo = {'texto': ('Novo documento de texto', '.txt', b''),
                               'markdown': ('Novo documento', '.md', b''),
                               'script': ('Novo script', '.sh', b'#!/bin/sh\n')}.get(tipo, ('Novo ficheiro', '', b''))
        if e_rede(self._caminho):
            def fazer(d):
                with open(d, 'xb') as f:
                    f.write(conteudo)
                if tipo == 'script':
                    try:
                        os.chmod(d, 0o755)
                    except OSError:
                        pass                # há partilhas sem permissões de execução
            self._criar_rede(itertools.chain([base + ext], ('%s (%d)%s' % (base, n, ext) for n in itertools.count(2))),
                             fazer, True, 'Não consegui criar')
            return
        destino = os.path.join(self._caminho, base + ext)
        n = 1
        while os.path.exists(destino):
            n += 1
            destino = os.path.join(self._caminho, '%s (%d)%s' % (base, n, ext))
        try:
            with open(destino, 'wb') as f:
                f.write(conteudo)
            if tipo == 'script':
                os.chmod(destino, 0o755)
        except OSError as e:
            self.aviso.emit('Não consegui criar: %s' % e.strerror)
        self._listar()
        self.selecionarPorNome(os.path.basename(destino))
        self.pedeRenomear.emit()

    pedeRenomear = Signal()

    def _nova_pasta_rede(self, renomear):
        self._criar_rede(itertools.chain(['Nova pasta'], ('Nova pasta %d' % n for n in itertools.count(2))),
                         os.mkdir, renomear, 'Não consegui criar a pasta')

    @Slot()
    def novaPastaRenomear(self):
        if e_rede(self._caminho):
            self._nova_pasta_rede(True)
            return
        antes = set(i['nome'] for i in self._itens)
        self.novaPasta()
        for i, it in enumerate(self._itens):
            if it['nome'] not in antes:
                self._selecao = [i]
                self.mudou.emit()
                self.pedeRenomear.emit()
                return

    @Slot(result='QVariantList')
    def ficheirosSelecionados(self):
        """Para o «Entregar por QR»: os ficheiros da seleção (as pastas ficam de fora)."""
        return [self._itens[i]['caminho'] for i in self._selecao
                if 0 <= i < len(self._itens) and not self._itens[i]['pasta']]

    @Slot()
    def copiarCaminho(self):
        sel = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)] or [self._caminho]
        QGuiApplication.clipboard().setText('\n'.join('"%s"' % c for c in sel))
        self.aviso.emit('Caminho copiado')

    @Slot()
    def comprimir(self):
        sel = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        if not sel or self._caminho.startswith('carinae:'):
            return
        nome = (os.path.splitext(os.path.basename(sel[0]))[0] if len(sel) == 1 else os.path.basename(self._caminho)) + '.zip'
        pasta_base = self._caminho

        def trabalhar():
            import zipfile
            destino = self._destino_livre(nome, pasta_base)
            ficheiros = []
            for s in sel:
                if os.path.isdir(s):
                    for d, _, fs in os.walk(s):
                        ficheiros += [os.path.join(d, f) for f in fs]
                else:
                    ficheiros.append(s)
            total = sum(os.path.getsize(f) for f in ficheiros if os.path.isfile(f)) or 1
            feito = 0
            try:
                with zipfile.ZipFile(destino, 'w', zipfile.ZIP_DEFLATED) as z:
                    for f in ficheiros:
                        z.write(f, os.path.relpath(f, pasta_base))
                        feito += os.path.getsize(f) if os.path.isfile(f) else 0
                        self._marcar_op('A comprimir', feito, total, os.path.basename(f))
                erro = ''
            except Exception as e:
                erro = str(e)
            QMetaObject.invokeMethod(self, '_fimOperacao', Qt.QueuedConnection, Q_ARG(str, erro))

        self._comecar_op('A comprimir para %s' % nome)
        threading.Thread(target=trabalhar, daemon=True).start()

    @Slot()
    def compactarCom(self):
        sel = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        if sel:
            subprocess.Popen(['carinaeos-compactador', '--compactar'] + sel, start_new_session=True)

    @Slot(str)
    def verCompactado(self, caminho):
        subprocess.Popen(['carinaeos-compactador', caminho], start_new_session=True)

    @Slot(int)
    def extrair(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        orig = self._itens[indice]['caminho']
        base = os.path.basename(orig)
        for ext in ('.tar.gz', '.tar.xz', '.tar.bz2', '.tar.zst', '.tgz', '.zip', '.tar', '.7z', '.rar'):
            if base.lower().endswith(ext):
                base = base[:-len(ext)]
                break
        pasta_base = self._caminho

        def trabalhar():
            erro = ''
            try:
                destino = self._destino_livre(base, pasta_base)
                if orig.lower().endswith(('.7z', '.rar')):
                    ferramenta = shutil.which('7z') or shutil.which('7zz') or shutil.which('unrar')
                    if not ferramenta:
                        raise RuntimeError('falta o 7-Zip (sudo apt install 7zip)')
                    os.makedirs(destino, exist_ok=True)
                    args = [ferramenta, 'x', '-o' + destino, orig] if '7z' in ferramenta else [ferramenta, 'x', orig, destino + '/']
                    r = subprocess.run(args, capture_output=True, text=True)
                    if r.returncode:
                        raise RuntimeError(r.stderr.strip() or 'falhou')
                else:
                    shutil.unpack_archive(orig, destino)
            except Exception as e:
                erro = str(e)
            QMetaObject.invokeMethod(self, '_fimOperacao', Qt.QueuedConnection, Q_ARG(str, erro))

        self._comecar_op('A extrair %s' % os.path.basename(orig))
        threading.Thread(target=trabalhar, daemon=True).start()

    # ---- operações em segundo plano (copiar, mover, comprimir) com progresso -----------------------
    @Property('QVariantMap', notify=progresso)
    def operacao(self):
        return self._op or {}

    def _comecar_op(self, titulo):
        self._op = dict(titulo=titulo, feito=0, total=1, texto='', fracao=0.0)
        self._op_t = 0
        self.progresso.emit()

    def _marcar_op(self, titulo, feito, total, texto):
        agora = time.time()
        if agora - getattr(self, '_op_t', 0) < 0.1:
            return
        self._op_t = agora
        self._op_pendente = dict(titulo=self._op['titulo'] if self._op else titulo, feito=feito, total=total,
                                 texto=texto, fracao=min(1.0, feito / total if total else 0))
        QMetaObject.invokeMethod(self, '_atualizarOp', Qt.QueuedConnection)

    @Slot()
    def _atualizarOp(self):
        if self._op is not None and getattr(self, '_op_pendente', None):
            self._op = self._op_pendente
            self.progresso.emit()

    @Slot(str)
    def _fimOperacao(self, erro):
        self._op = None
        self.progresso.emit()
        if erro:
            self.aviso.emit('Falhou: %s' % erro)
        self._listar()

    def _por_na_area(self, caminhos, cortar):
        """Copiar/cortar também para a área de transferência do sistema (os outros programas veem)."""
        try:
            m = QMimeData()
            m.setUrls([QUrl.fromLocalFile(c) for c in caminhos])
            gnome = ('cut' if cortar else 'copy') + '\n' + '\n'.join(QUrl.fromLocalFile(c).toString() for c in caminhos)
            m.setData('x-special/gnome-copied-files', gnome.encode())
            m.setText('\n'.join(caminhos))
            QGuiApplication.clipboard().setMimeData(m)
        except Exception:
            pass

    def _ler_da_area(self):
        try:
            m = QGuiApplication.clipboard().mimeData()
            if m is None:
                return [], False
            if m.hasFormat('x-special/gnome-copied-files'):
                linhas = bytes(m.data('x-special/gnome-copied-files')).decode(errors='ignore').splitlines()
                if linhas:
                    cortar = linhas[0].strip() == 'cut'
                    return [QUrl(x).toLocalFile() for x in linhas[1:] if x.startswith('file://')], cortar
            if m.hasUrls():
                return [u.toLocalFile() for u in m.urls() if u.isLocalFile()], False
        except Exception:
            pass
        return [], False

    @Property(bool, notify=areaMudou)
    def podeColar(self):
        return bool(self._copiados) or bool(self._ler_da_area()[0])

    def _colar_fundo(self, origens, cortar, pasta):
        """Copia/move em segundo plano, com progresso (a janela não fica parada)."""
        def destino_livre(nome):
            destino = os.path.join(pasta, nome)
            if not os.path.exists(destino):
                return destino
            raiz, ext = os.path.splitext(nome)
            n, cand = 1, '%s - Cópia%s' % (raiz, ext)
            while os.path.exists(os.path.join(pasta, cand)):
                n += 1
                cand = '%s - Cópia (%d)%s' % (raiz, n, ext)
            return os.path.join(pasta, cand)

        def tamanho(c):
            if os.path.isfile(c) or os.path.islink(c):
                return os.lstat(c).st_size
            t = 0
            for d, _, fs in os.walk(c):
                for f in fs:
                    try:
                        t += os.lstat(os.path.join(d, f)).st_size
                    except OSError:
                        pass
            return t

        try:   # o que sai das pastas da Entrada fica registado (de onde veio, para onde foi, quando)
            fontes_entrada = {os.path.realpath(f) for f in self._entrada_fontes()} if tempo_ligado() else set()
        except Exception:
            fontes_entrada = set()
        chegados = []

        def trabalhar():
            erro = ''
            try:
                total = sum(tamanho(o) for o in origens) or 1
                feito = [0]

                def copiar_ficheiro(o, d):
                    if os.path.islink(o):
                        os.symlink(os.readlink(o), d)
                        return
                    # 17/12: escreve num nome provisório e só no fim fica com o nome certo: se a rede cair ou a
                    # janela fechar a meio, nunca sobra um ficheiro incompleto que pareça bom
                    meio = os.path.join(os.path.dirname(d), '.carinae-%s.parcial' % os.urandom(4).hex())
                    try:
                        escrito = 0
                        with open(o, 'rb') as fo, open(meio, 'wb') as fd:
                            while True:
                                bloco = fo.read(4 * 1024 * 1024)
                                if not bloco:
                                    break
                                fd.write(bloco)
                                escrito += len(bloco)
                                feito[0] += len(bloco)
                                self._marcar_op('', feito[0], total, os.path.basename(o))
                            if e_rede(d):
                                fd.flush()
                                try:
                                    os.fsync(fd.fileno())
                                except OSError as e:
                                    if e.errno not in (errno.EINVAL, errno.ENOSYS, errno.EOPNOTSUPP):
                                        raise
                        if os.stat(meio).st_size != escrito:
                            raise OSError(errno.EIO, 'a cópia de %s ficou incompleta' % os.path.basename(o))
                        try:
                            shutil.copystat(o, meio)
                        except OSError:
                            pass            # há partilhas que não guardam datas nem permissões
                        os.rename(meio, d)
                    except BaseException:
                        try:
                            os.unlink(meio)
                        except OSError:
                            pass
                        raise

                for o in origens:
                    nome = os.path.basename(o.rstrip('/'))
                    if os.path.abspath(os.path.dirname(o)) == os.path.abspath(pasta) and cortar:
                        continue
                    d = destino_livre(nome)
                    if os.path.isdir(o) and os.path.abspath(d).startswith(os.path.abspath(o) + '/'):
                        raise RuntimeError('não se pode copiar uma pasta para dentro dela própria')
                    if cortar:
                        try:
                            os.rename(o, d)             # mesmo disco: instantâneo
                            feito[0] += tamanho(d)
                            chegados.append((o, d))
                            continue
                        except OSError:
                            pass
                    if os.path.isdir(o) and not os.path.islink(o):
                        shutil.copytree(o, d, symlinks=True, copy_function=lambda a, b: copiar_ficheiro(a, b))
                    else:
                        copiar_ficheiro(o, d)
                    if cortar:
                        if os.path.isdir(o) and not os.path.islink(o):
                            shutil.rmtree(o)
                        else:
                            os.remove(o)
                    chegados.append((o, d))
            except Exception as e:
                erro = getattr(e, 'strerror', None) or str(e)
            try:
                registos = [dict(nome=os.path.basename(d), de=_lugar_amigavel(os.path.dirname(o)),
                                 para=_lugar_amigavel(os.path.dirname(d)), caminho=d,
                                 acao='Transferido' if cortar else 'Copiado')
                            for o, d in chegados if os.path.realpath(os.path.dirname(o.rstrip('/'))) in fontes_entrada]
                entrada_historico_juntar(registos)
                movimentos_juntar([dict(nome=os.path.basename(d), nome_antes=os.path.basename(o.rstrip('/')),
                                        de=os.path.dirname(o.rstrip('/')), para=os.path.dirname(d),
                                        acao='Transferido' if cortar else 'Copiado') for o, d in chegados])
                depurar('fim de %s: %d de %d chegaram%s' % ('transferir' if cortar else 'copiar', len(chegados), len(origens),
                                                          ('; erro: ' + erro) if erro else ''))
            except Exception as e:
                print('documentos: histórico da Entrada: %s' % e, file=sys.stderr)
            QMetaObject.invokeMethod(self, '_fimOperacao', Qt.QueuedConnection, Q_ARG(str, erro))

        n = len(origens)
        self._comecar_op(('A mover' if cortar else 'A copiar') + (' %d itens' % n if n > 1 else ' ' + os.path.basename(origens[0])))
        threading.Thread(target=trabalhar, daemon=True).start()

    def _largar(self, origens, mover, pasta):
        """Como no Windows: largar na pasta onde o ficheiro já está não faz nada (antes fazia "nome - Cópia");
        vindo de outro programa (a área de trabalho, por exemplo) no mesmo disco move, de outro disco copia."""
        p = verdadeiro(pasta)
        origens = [o for o in origens if verdadeiro(os.path.dirname(o.rstrip('/'))) != p]
        if not origens:
            return
        if mover:
            self._colar_fundo(origens, True, pasta)
            return
        try:
            disco = disco_de(os.path.join(pasta, ''))
        except OSError:
            disco = None
        tudo_aqui = disco is not None and all(disco_de(o) == disco for o in origens)
        self._colar_fundo(origens, tudo_aqui, pasta)        # uma operação só (misturado: copia tudo)

    @Slot(str, bool)
    def largarAqui(self, urls, mover):
        """Arrastar ficheiros (de outra janela ou de outro programa) para esta pasta."""
        origens = [QUrl(u).toLocalFile() for u in urls.split('\n') if u.startswith('file://')]
        origens = [o for o in origens if existe(o)]
        if origens and self._caminho == 'carinae:entrada':
            pasta = self._entrada_destino()             # largar na Entrada: vai para as Transferências
            if pasta:
                self._entrada_reabrir(origens, pasta)
                self._largar(origens, mover, pasta)
            return
        if origens and not self._caminho.startswith('carinae:'):
            self._largar(origens, mover, self._caminho)

    @Slot(int, str, bool)
    def largarEm(self, indice, urls, mover):
        if not (0 <= indice < len(self._itens)) or not self._itens[indice]['pasta']:
            return
        origens = [QUrl(u).toLocalFile() for u in urls.split('\n') if u.startswith('file://')]
        origens = [o for o in origens if existe(o) and o != self._itens[indice]['caminho']]
        if origens:
            self._largar(origens, mover, self._itens[indice]['caminho'])

    @Slot(str, str, bool)
    def largarPara(self, pasta, urls, mover):
        """Largar ficheiros numa pasta do painel de navegação ou num mosaico."""
        if not pasta or pasta.startswith('carinae:') or not e_pasta(pasta):
            return
        origens = [QUrl(u).toLocalFile() for u in urls.split('\n') if u.startswith('file://')]
        origens = [o for o in origens if existe(o) and os.path.dirname(o.rstrip('/')) != pasta.rstrip('/')]
        if origens:
            self._largar(origens, mover, pasta)

    @Slot(str)
    def criarPastaCom(self, nome):
        """Nova pasta com o nome dado (o segundo painel); se já existir, "nome (2)"."""
        nome = (nome or '').strip()
        if not nome or '/' in nome or self._caminho.startswith('carinae:'):
            return
        if e_rede(self._caminho):
            self._criar_rede(itertools.chain([nome], ('%s (%d)' % (nome, i) for i in itertools.count(2))), os.mkdir, False,
                             'Não consegui criar a pasta')
            return
        p, n = os.path.join(self._caminho, nome), 2
        while os.path.exists(p):
            p, n = os.path.join(self._caminho, '%s (%d)' % (nome, n)), n + 1
        try:
            os.mkdir(p)
        except OSError as e:
            self.aviso.emit('Não consegui criar a pasta: %s' % (e.strerror or e))
            return
        self.recarregar()

    @Slot(str, bool)
    def enviarSelecaoPara(self, pasta, mover):
        """Dois painéis: copiar (ou mover) o que está escolhido para a pasta do outro lado."""
        depurar('botão %s: de "%s" (seleção %s de %d itens) para "%s"' % ('Transferir' if mover else 'Copiar',
                self._caminho, list(self._selecao), len(self._itens), pasta))
        if pasta == 'carinae:entrada':
            pasta = self._entrada_destino()
            depurar('  a Entrada recebe na pasta: %s' % pasta)
            if pasta:
                self._entrada_reabrir([self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)], pasta)
        if not pasta or pasta.startswith('carinae:') or not e_pasta(pasta):
            depurar('  parou: o destino não é uma pasta')
            return
        p = verdadeiro(pasta)
        origens = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        origens = [o for o in origens if verdadeiro(os.path.dirname(o.rstrip('/'))) != p]
        depurar('  origens: %s' % origens)
        if origens:
            self._colar_fundo(origens, bool(mover), pasta)
        else:
            self.aviso.emit('Nada para enviar: escolha primeiro um ficheiro deste lado')

    @Slot(str)
    def registarDepuracao(self, texto):
        depurar(texto)

    @Slot(str)
    def avisar(self, texto):
        self.aviso.emit(texto)

    @Slot()
    def abrirNovaJanela(self):
        subprocess.Popen([sys.executable, os.path.abspath(__file__),
                          self._caminho if not self._caminho.startswith('carinae:') else HOME], start_new_session=True)

    @Slot(result=str)
    def urlsDaSelecao(self):
        return '\n'.join(QUrl.fromLocalFile(self._itens[i]['caminho']).toString()
                         for i in self._selecao if 0 <= i < len(self._itens))

    @Slot()
    def selecionarTudo(self):
        self._selecao = list(range(len(self._itens)))
        self.mudou.emit()

    @Slot()
    def inverterSelecao(self):
        self._selecao = [i for i in range(len(self._itens)) if i not in self._selecao]
        self.mudou.emit()

    @Slot(str)
    def abrirTerminal(self, caminho):
        pasta = caminho or (self._caminho if not self._caminho.startswith('carinae:') else HOME)
        for t in ('carinae-terminal', 'x-terminal-emulator', 'gnome-terminal', 'xterm'):
            if shutil.which(t):
                args = [t, '--workdir', pasta] if t == 'carinae-terminal' else [t]
                subprocess.Popen(args, cwd=pasta, start_new_session=True)
                return

    @Slot(result=str)
    def tema(self):
        return 'escuro' if self._escuro else 'claro'


def religar_partilhas():
    """Ao entrar na sessão: liga as partilhas marcadas "voltar a ligar" (as senhas estão no chaveiro)."""
    try:
        redes = json.load(open(Arquivos.CFG_REDES, encoding='utf-8'))
    except Exception:
        return 0
    redes = [r for r in redes if r.get('religar') and r.get('url')]
    if not redes:
        return 0
    # ao entrar na sessão a rede pode ainda não estar pronta: espera por ela (até 60 s)
    import time
    try:
        subprocess.run(['nm-online', '-q', '-t', '60'], timeout=70)
    except Exception:
        time.sleep(10)
    for r in redes:
        for tentativa in range(12):       # 16/12: até ~2 min (antes 4 x 8 s não chegava ao arrancar)
            ok, erro = Arquivos._montar_gio(r['url'], r.get('utilizador', ''), '', r.get('dominio', ''))
            baixo = (erro or '').lower()
            if ok or not any(t in baixo for t in ('alcance', 'unreachable', 'timed out', 'tempo', 'resolve', 'host',
                                                  'rota', 'route', 'refused', 'recusad')):
                break
            time.sleep(10)       # rede ainda a subir: tenta outra vez
        print('%s: %s' % (r['url'], 'ligada' if ok else erro))
    return 0


def pasta_inicial(argumentos):
    """Interpreta o que o atalho/portal passa: caminho ou file:///...

    Devolve (pasta, ficheiro_a_selecionar) — ou (None, None) se não houver nada útil.
    """
    import urllib.parse
    for a in argumentos:
        if not a or a.startswith('-'):
            continue
        caminho = urllib.parse.unquote(a[7:]) if a.startswith('file://') else a
        caminho = os.path.expanduser(caminho)
        if os.path.isdir(caminho):
            return os.path.abspath(caminho), None
        # ficheiro (mesmo que ainda não exista): abre a pasta e tenta selecioná-lo
        pai = os.path.dirname(os.path.abspath(caminho))
        if pai and os.path.isdir(pai) and pai != os.path.abspath(caminho):
            return pai, os.path.basename(caminho)
    return None, None


# ---- registo para diagnóstico: ~/.cache/carinaeos/documentos.log -------------------------------------
# Tempos do arranque e, se a janela ficar presa mais de 4 s, ONDE ficou presa (a pilha do Python).
_REG = None
_T0 = time.monotonic()


def _abrir_registo():
    global _REG
    try:
        import faulthandler
        c = os.path.join(HOME, '.cache/carinaeos/documentos.log')
        os.makedirs(os.path.dirname(c), exist_ok=True)
        if os.path.exists(c) and os.path.getsize(c) > 2_000_000:
            os.replace(c, c + '.anterior')
        _REG = open(c, 'a', buffering=1, encoding='utf-8')
        _REG.write('\n== Documentos %s (pid %d, %s) argumentos=%s\n' % (
            time.strftime('%d/%m %H:%M:%S'), os.getpid(), os.environ.get('XDG_SESSION_TYPE', '?'), sys.argv[1:]))
        faulthandler.enable(file=_REG)          # se o programa cair, fica a pilha
    except Exception:
        _REG = None


def marca(texto):
    if _REG:
        try:
            _REG.write('  %6.0f ms  %s\n' % ((time.monotonic() - _T0) * 1000, texto))
        except Exception:
            pass


def _vigia_presa(app):
    """De segundo a segundo o programa diz "estou vivo"; se não disser durante 4 s, escreve-se onde está preso."""
    if not _REG:
        return
    import faulthandler
    def vivo():
        faulthandler.cancel_dump_traceback_later()
        faulthandler.dump_traceback_later(4, repeat=False, file=_REG)
    t = QTimer(app)
    t.timeout.connect(vivo)
    t.start(1000)
    vivo()
    app._vigia = t


class VigiaCofre(QObject):
    """Com o Cofre aberto, de 3 em 3 s: fecha-o sozinho quando passa o tempo escolhido, quando o ecrã é bloqueado
    ou quando o computador vai suspender (o logind espera por nós uns segundos: inibidor "delay")."""
    BLOQUEIOS = {'carinae-bloqueio-wl', 'carinae-bloqueio', 'i3lock', 'xsecurelock', 'swaylock'}

    def __init__(self, arq):
        super().__init__()
        self.arq = arq
        self.inibidor = None
        self.relogios = None
        self.uid = os.getuid()
        self.marca = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/run/user/%d' % self.uid), 'carinaeos-bloqueado')
        self.t = QTimer(self)
        self.t.timeout.connect(self.ver)
        self.t.start(3000)
        try:
            from PySide6.QtDBus import QDBusConnection
            from PySide6.QtCore import SLOT
            self.dbus_ok = QDBusConnection.systemBus().connect(
                'org.freedesktop.login1', '/org/freedesktop/login1', 'org.freedesktop.login1.Manager',
                'PrepareForSleep', self, SLOT('dormir(bool)'))
        except Exception as e:
            self.dbus_ok = False
            depurar('cofre: sem aviso de suspensão pelo logind (%s)' % e)

    @staticmethod
    def _relogios():
        return time.clock_gettime(time.CLOCK_BOOTTIME) - time.monotonic()

    def _inibir(self, sim):
        if sim and (self.inibidor is None or self.inibidor.poll() is not None) and shutil.which('systemd-inhibit'):
            try:
                self.inibidor = subprocess.Popen(
                    ['systemd-inhibit', '--what=sleep', '--mode=delay', '--who=Cofre do Documentos',
                     '--why=Fechar e trancar o Cofre antes de suspender', 'sleep', 'infinity'],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except OSError:
                self.inibidor = None
        elif not sim and self.inibidor is not None:
            try:
                self.inibidor.terminate(); self.inibidor.wait(3)
            except Exception:
                pass
            self.inibidor = None

    def ecra_bloqueado(self):
        if os.path.exists(self.marca):
            return True
        try:
            pids = [p for p in os.listdir('/proc') if p.isdigit()]
        except OSError:
            return False
        for p in pids:
            try:
                if os.stat('/proc/' + p).st_uid != self.uid:
                    continue
                with open('/proc/%s/cmdline' % p, 'rb') as f:
                    a = f.read(4096).split(b'\0')
            except OSError:
                continue
            nomes = {os.path.basename(x.decode(errors='ignore')) for x in a[:2] if x}
            if nomes & self.BLOQUEIOS:
                return True
        return False

    @Slot()
    def ver(self):
        if not COFRE_SESSAO['aberto']:
            self._inibir(False)
            self.relogios = None
            return
        self._inibir(True)
        r = self._relogios()
        if self.relogios is not None and r - self.relogios > 5:       # o relógio "de parede" andou sem nós: suspendeu
            self.relogios = r
            self.arq.cofre_fechar_sozinho('o computador suspendeu')
            return
        self.relogios = r
        if self.ecra_bloqueado():
            self.arq.cofre_fechar_sozinho('ecrã bloqueado')
            return
        c = cofre_conf_ler()
        if c['fecharSozinho'] and COFRE_SESSAO['desde'] and time.time() - COFRE_SESSAO['desde'] >= c['minutos'] * 60:
            self.arq.cofre_fechar_sozinho('%s' % ('1 h' if c['minutos'] == 60 else '%d min' % c['minutos']))

    @Slot(bool)
    def dormir(self, vai):
        if vai and COFRE_SESSAO['aberto']:
            # fecha e só depois larga o inibidor (o logind espera no máximo uns 5 s)
            self.arq.cofre_fechar_sozinho('o computador vai suspender', depois=lambda: self._inibir(False))

    def parar(self):
        self._inibir(False)


class Paineis(QObject):
    """Os dois painéis do aspeto Carinae: o segundo é outro Arquivos, criado só quando se liga
    (até lá não gasta nada)."""

    def __init__(self):
        super().__init__()
        self._b = None

    @Slot(str, result=QObject)
    def criar(self, caminho):
        if self._b is None:
            self._b = Arquivos()
            self._b.setParent(self)
        c = caminho if caminho and not caminho.startswith('carinae:') and e_pasta(caminho) else HOME
        self._b.entrar(c)
        return self._b


def main():
    if '--religar' in sys.argv:
        return religar_partilhas()
    _abrir_registo()
    marca('a começar')
    QGuiApplication.setHighDpiScaleFactorRoundingPolicy(Qt.HighDpiScaleFactorRoundingPolicy.PassThrough)
    # a pré-visualização rápida (Espaço) lê ficheiros de texto pelo XMLHttpRequest do QML
    os.environ.setdefault('QML_XHR_ALLOW_FILE_READ', '1')
    app = QGuiApplication(sys.argv)
    app.setApplicationName('Carinae Arquivos')
    app.setApplicationDisplayName('Documentos')
    app.setDesktopFileName('carinaeos-arquivos')
    proprio = os.path.join(AQUI, 'carinaeos-arquivos.svg')
    app.setWindowIcon(QIcon(proprio) if os.path.isfile(proprio) else QIcon.fromTheme('system-file-manager'))

    # as pastas especiais (Documentos, Imagens…) têm o seu desenho
    for f in Arquivos.pastas_utilizador():
        PASTAS_ESPECIAIS[f['caminho']] = f['icone']

    marca('QGuiApplication pronta')
    arquivos = Arquivos()
    marca('Arquivos() pronto (barra lateral e página inicial lidas)')
    # ícones dos ficheiros: no tema escuro, o tema da sessão; no claro, a versão clara dele
    QIcon.setThemeSearchPaths(['/usr/share/icons', '/usr/local/share/icons'] + QIcon.themeSearchPaths())
    atual = QIcon.themeName()
    tentativas = []
    if not arquivos.escuro and atual and 'dark' in atual.lower():
        tentativas.append(re.sub(r'[-_]?dark', '', atual, flags=re.I))
    tentativas += [atual, 'WhiteSur-dark' if arquivos.escuro else 'WhiteSur', 'Papirus-Dark', 'Adwaita']
    for nome in tentativas:
        if not nome:
            continue
        QIcon.setThemeName(nome)
        if not QIcon.fromTheme('text-x-generic').isNull():
            break
    QIcon.setFallbackThemeName('hicolor')

    motor = QQmlApplicationEngine()
    icones = Icones()
    motor.addImageProvider('icones', icones)
    motor.addImageProvider('arrasto', Arrasto(icones))
    # copiar noutra janela (ou noutro programa) acende o "Colar" desta na hora
    QGuiApplication.clipboard().dataChanged.connect(arquivos.areaMudou)
    motor.addImageProvider('miniaturas', Miniaturas())
    motor.rootContext().setContextProperty('arquivos', arquivos)
    paineis = Paineis()
    motor.rootContext().setContextProperty('paineis', paineis)
    # «Entregar por QR» (entregar.py, ao lado deste ficheiro): o telemóvel descarrega daqui pela rede de casa
    entrega = None
    try:
        if AQUI not in sys.path:
            sys.path.insert(0, AQUI)
        from entregar import Entrega
        entrega = Entrega()
        app.aboutToQuit.connect(entrega.parar)
        app._entrega = entrega
    except Exception as e:
        print('Entregar por QR indisponível: %s' % e, file=sys.stderr)
    motor.rootContext().setContextProperty('entrega', entrega)

    qml = os.path.join(AQUI, 'Finder.qml')
    novo = os.path.join(AQUI, 'Carinae.qml')
    if ESTILO == 'carinae' and os.path.isfile(novo):
        motor.load(novo)
        if not motor.rootObjects():
            print('Carinae.qml não carregou; a usar o Finder.qml', file=sys.stderr)
            marca('Carinae.qml não carregou')
            motor.load(qml)
    elif ESTILO == 'finder' and os.path.isfile(qml):
        motor.load(qml)
        if not motor.rootObjects():
            # se o novo aspeto falhar (Qt antigo, ficheiro estragado), abre-se o de antes
            print('Finder.qml não carregou; a usar o Main.qml', file=sys.stderr)
            motor.load(os.path.join(AQUI, 'Main.qml'))
    else:
        motor.load(os.path.join(AQUI, 'Main.qml'))
    if not motor.rootObjects():
        marca('o QML não carregou')
        return 1
    marca('QML carregado: janela aberta')
    _vigia_presa(app)

    # pasta nos argumentos (caminho, file:///..., smb://, \\\\servidor ou carinae:rede): abre lá
    especial = next((a for a in sys.argv[1:] if a.startswith(('carinae:', 'smb://', '\\\\'))), None)
    pasta, ficheiro = (None, None) if especial else pasta_inicial(sys.argv[1:])
    if ESCOLHER:
        # a janela de Abrir/Salvar: a pasta que o programa pediu, senão a última usada, senão a pasta pessoal
        especial, ficheiro = None, ESCOLHER.get('selecionar') or None
        pasta = ESCOLHER.get('pasta') or ''
        if not os.path.isdir(pasta):
            try:
                with open(ULTIMA_ESCOLHA, encoding='utf-8') as f:
                    pasta = f.read().strip()
            except OSError:
                pasta = ''
        if not os.path.isdir(pasta) or e_rede(pasta):
            pasta = HOME
    if especial == 'carinae:cofre':           # (Configurações → Cadeado → Cofre do Documentos)
        arquivos.entrar('carinae:inicio')
        arquivos.abrirCofre()
    elif especial:
        arquivos.entrar(especial)
    if pasta:
        arquivos.entrar(pasta)
        if ficheiro:
            arquivos.selecionarPorNome(ficheiro)

    marca('pronto (pasta inicial lida)')
    app.aboutToQuit.connect(arquivos.ao_sair)     # o Cofre aberto fecha e tranca tudo antes de sair
    vigia_cofre = VigiaCofre(arquivos)            # fechar sozinho: tempo, ecrã bloqueado, suspensão
    app._vigia_cofre = vigia_cofre
    app.aboutToQuit.connect(vigia_cofre.parar)
    r = app.exec()
    marca('fechou (%d)' % r)
    try:
        import faulthandler
        faulthandler.cancel_dump_traceback_later()
    except Exception:
        pass
    # apagar o motor do QML antes do objeto "arquivos": assim ao fechar já não aparecem os erros
    # "Cannot read property 'casa'/'caminho' of null" (o 'arquivos' ia-se antes das ligações do QML)
    del motor
    return r


if __name__ == '__main__':
    sys.exit(main())
