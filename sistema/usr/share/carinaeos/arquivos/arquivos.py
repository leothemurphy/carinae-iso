#!/usr/bin/python3
# CarinaeOS - Carinae Arquivos: o gestor de ficheiros do sistema.
#
# Visual do Explorador do Windows (barra de endereço, barra lateral, lista com
# colunas), mas feito em casa: cada pixel e cada comportamento sao nossos.
#
#   carinaeos-arquivos            abre em ~
#   carinaeos-arquivos /caminho   abre nessa pasta
#
# Este ficheiro e o "motor": lista pastas, abre ficheiros, move para a lixeira,
# renomeia, cria pastas e copia/cola. O desenho esta no Main.qml ao lado.

import json
import os
import re
import shutil
import subprocess
import sys
import time

sys.path.insert(0, '/usr/share/carinaeos/comum')
from base import correr  # noqa: E402

from PySide6.QtCore import (Property, Q_ARG, QMetaObject, QObject, QSize, Qt,  # noqa: E402
                            Signal, Slot)
from PySide6.QtCore import QPointF, QRectF  # noqa: E402
from PySide6.QtGui import (QColor, QGuiApplication, QIcon, QImage, QImageReader,  # noqa: E402
                           QPainter, QPen, QPixmap)
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickImageProvider  # noqa: E402

AQUI = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser('~')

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


def icone_de(caminho, pasta):
    if pasta:
        return "folder"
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
            for alternativa in ('folder', 'text-x-generic', 'application-x-executable'):
                ic = QIcon.fromTheme(alternativa)
                if not ic.isNull():
                    break
        return ic

    def requestImage(self, nome, tamanho, pedido):
        # desenhar grande e deixar o QML reduzir: nítido a 14 px e a 76 px
        lado = 96
        chave = nome.split('/')[0].split('?')[0]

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
            return QImage()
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


class Arquivos(QObject):
    mudou = Signal()
    caminhoMudou = Signal()
    aviso = Signal(str)
    temaMudou = Signal()
    pedeSenha = Signal(int, str)
    sistemaMudou = Signal()
    velocidadePronta = Signal(str)

    def __init__(self):
        super().__init__()
        self._caminho = HOME
        self._itens = []
        self._filtro = ""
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
        self.entrar(HOME)

    # ---- aparência (claro/escuro) -------------------------------------------
    def _ler_cfg(self):
        try:
            with open(self._cfg, encoding='utf-8') as f:
                d = json.load(f)
            escuro = bool(d.get('escuro', False))
        except Exception:
            escuro = False
        Icones.TINTA = '#e8e8ea' if escuro else '#3a3a3a'
        try:
            with open(self._cfg, encoding='utf-8') as f:
                self._modo = json.load(f).get('modo', 'detalhes')
        except Exception:
            self._modo = 'detalhes'
        return escuro, (1 if escuro else 0)

    def _gravar_cfg(self):
        try:
            os.makedirs(os.path.dirname(self._cfg), exist_ok=True)
            with open(self._cfg, 'w', encoding='utf-8') as f:
                json.dump({'escuro': self._escuro, 'modo': self._modo}, f)
        except Exception:
            pass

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
                    if os.path.isdir(p) and os.path.ismount(p):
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
                                  etiqueta=True, etqIndice=i))
        saida.append(dict(nome='Nova etiqueta…', acao='novaEtiqueta', icone='list-add'))
        saida += [dict(titulo='Rede')]
        if True:
            for i, r in enumerate(self._redes):
                ponto = self._ponto_gvfs(r.get('url', ''))
                ligado = bool(ponto) and os.path.isdir(ponto)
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
    def etiquetas(self):
        return self._etiquetas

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
        caminho = os.path.abspath(os.path.expanduser(caminho or HOME))
        if not os.path.isdir(caminho):
            self.aviso.emit("Não consigo abrir: %s" % caminho)
            return
        self._caminho = caminho
        self._filtro = ""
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
        pai = os.path.dirname(self._caminho.rstrip('/')) or '/'
        if pai != self._caminho:
            self.entrar(pai)

    @Slot()
    def recarregar(self):
        self._listar()

    @Slot(str)
    def filtrar(self, texto):
        self._filtro = (texto or '').strip().lower()
        self._listar()

    def _listar(self):
        # manter o Cofre em dia mesmo que o desbloqueio tenha sido feito noutro programa
        try:
            self._sincronizar_cofre()
        except Exception:
            pass
        itens = []
        try:
            nomes = sorted(os.listdir(self._caminho),
                           key=lambda n: (not os.path.isdir(os.path.join(self._caminho, n)), n.lower()))
        except PermissionError:
            self.aviso.emit("Sem permissão para ler esta pasta")
            nomes = []
        for nome in nomes:
            if nome.startswith('.') and not self._ocultos:
                continue          # ocultos: só com Ctrl+H
            if self._filtro and self._filtro not in nome.lower():
                continue
            p = os.path.join(self._caminho, nome)
            try:
                pasta = os.path.isdir(p)
                st = os.stat(p)
            except OSError:
                continue
            trancado = self._esta_trancado(p)
            if trancado and not pasta:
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
                etiquetas=self._tags_do_item(p),
            ))
        if self._ordem == 'tamanho':
            itens.sort(key=lambda i: i['tamanhoNum'], reverse=not self._crescente)
        elif self._ordem == 'data':
            itens.sort(key=lambda i: i['dataNum'], reverse=not self._crescente)
        elif self._ordem == 'tipo':
            itens.sort(key=lambda i: (i['tipo'].lower(), i['nome'].lower()), reverse=not self._crescente)
        else:
            itens.sort(key=lambda i: (not i['pasta'], i['nome'].lower()), reverse=not self._crescente)
        self._itens = itens
        if self._selecao:
            self._selecao = [i for i in self._selecao if i < len(itens)]
        self.mudou.emit()

    # ---- etiquetas (nome, cor e ícone próprios) --------------------------------
    ETQ_CFG = os.path.join(HOME, '.config/carinaeos/arquivos-etiquetas.json')
    CORES_ETQ_PADRAO = [('Vermelho', '#e74c3c'), ('Laranja', '#e67e22'), ('Amarelo', '#f1c40f'),
                        ('Verde', '#2ecc71'), ('Azul', '#3498db'), ('Roxo', '#9b59b6'),
                        ('Cinzento', '#95a5a6')]

    def _ler_etiquetas(self):
        try:
            with open(self.ETQ_CFG, encoding='utf-8') as f:
                dados = json.load(f)
            if isinstance(dados, list):
                return [e for e in dados if isinstance(e, dict) and e.get('nome')]
        except Exception:
            pass
        # primeira vez: parte das pastas que já existem em ~/Etiquetas
        saida = []
        pasta = os.path.join(HOME, 'Etiquetas')
        cores = dict(self.CORES_ETQ_PADRAO)
        if os.path.isdir(pasta):
            for n in sorted(os.listdir(pasta)):
                if os.path.isdir(os.path.join(pasta, n)):
                    saida.append(dict(nome=n, cor=cores.get(n, '#95a5a6'), icone='folder'))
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
                     caminho=self._pasta_etq(e['nome'])) for e in self._etq]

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
                                 icone=icone or self._etq[indice].get('icone', 'folder'))
        self._gravar_etiquetas()
        self.mudou.emit()
        self.aviso.emit('Etiqueta atualizada: %s' % novo)

    @Slot(int)
    def removerEtiqueta(self, indice):
        if not (0 <= indice < len(self._etq)):
            return
        nome = self._etq.pop(indice)['nome']
        self._gravar_etiquetas()
        self.mudou.emit()
        self.aviso.emit('Etiqueta removida da lista: %s (a pasta ficou)' % nome)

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
        for caminho in list(d.keys()):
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

        def pedir():
            try:
                r = subprocess.run(['carinaeos-cadeado', 'verificar', 'Cofre do CarinaeOS',
                                    'Esta pasta está protegida. Escreve a senha para entrar.'],
                                   capture_output=True, timeout=300)
                ok = r.returncode == 0
            except Exception:
                ok = False
            if ok:
                QMetaObject.invokeMethod(self, '_entrarNoCofre', Qt.QueuedConnection)
            else:
                QMetaObject.invokeMethod(self, '_cofreFechado', Qt.QueuedConnection)

        threading.Thread(target=pedir, daemon=True).start()

    @Slot()
    def _cofreFechado(self):
        self.aviso.emit('Cofre fechado')

    @Slot()
    def _entrarNoCofre(self):
        self._sincronizar_cofre()
        try:
            os.makedirs(self.COFRE, exist_ok=True)
        except OSError:
            pass
        self.entrar(self.COFRE)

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
                if trancar and os.path.exists(caminho):
                    self._registar_no_cofre(caminho, True, etiquetas_antes)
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
            base = os.path.join(os.environ.get('XDG_RUNTIME_DIR', '/run/user/1000'), 'gvfs')
            nome = 'smb-share:server=%s' % host
            if share:
                nome += ',share=%s' % share
            return os.path.join(base, nome)
        except Exception:
            return ''

    @Property('QVariantList', notify=mudou)
    def redes(self):
        saida = []
        for r in self._redes:
            ponto = self._ponto_gvfs(r.get('url', ''))
            saida.append(dict(nome=r.get('nome') or r.get('url'), url=r.get('url', ''),
                              ligado=bool(ponto) and os.path.isdir(ponto),
                              caminho=ponto if ponto and os.path.isdir(ponto) else ''))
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
        if ponto and os.path.isdir(ponto):
            self.entrar(ponto)
            return
        usuario = ''
        if '@' in url.split('://', 1)[1]:
            usuario = url.split('://', 1)[1].split('@', 1)[0]
        self.aviso.emit('A ligar a %s…' % url)

        def tentar():
            ok, erro = self._montar_gio(url, usuario, '')
            QMetaObject.invokeMethod(self, '_fimLigarRede', Qt.QueuedConnection,
                                     Q_ARG(int, indice), Q_ARG(str, '' if ok else erro))

        threading.Thread(target=tentar, daemon=True).start()

    @staticmethod
    def _montar_gio(url, usuario='', senha=''):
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
        if senha:
            op.set_password(senha)
            op.set_password_save(Gio.PasswordSave.PERMANENTLY)

        def perguntar(operacao, mensagem, utilizador_padrao, dominio, bandeiras):
            operacao.reply(Gio.MountOperationResult.HANDLED)

        op.connect('ask-password', perguntar)

        def terminou(ficheiro, resultado):
            try:
                ficheiro.mount_enclosing_volume_finish(resultado)
                estado['ok'] = True
            except GLib.Error as e:
                estado['erro'] = e.message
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
            if ponto and os.path.isdir(ponto):
                self.entrar(ponto)
                self.mudou.emit()
                return
        baixo = (erro or '').lower()
        if any(t in baixo for t in ('password', 'senha', 'autentic', 'authentic', 'logon', 'credential')):
            self.pedeSenha.emit(indice, self._redes[indice].get('nome') or self._redes[indice]['url'])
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
    @staticmethod
    def _esta_trancado(caminho):
        if caminho.endswith('.trancado'):
            return True
        try:
            with open(caminho, 'rb') as f:
                cab = f.read(16)
            return cab.startswith(CAB_PASTA) or cab.startswith(CAB_ARQUI)
        except OSError:
            return False

    def _tags_do_item(self, caminho):
        nomes = []
        try:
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
        if m in ('detalhes', 'icones', 'medios', 'lista') and m != self._modo:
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
        self._listar()

    @Slot()
    def alternarOcultos(self):
        self._ocultos = not self._ocultos
        self._listar()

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

    @Slot(int, int)
    def selecionarIntervalo(self, de, ate):
        a, b = sorted((de, ate))
        self._selecao = list(range(max(0, a), min(len(self._itens), b + 1)))
        self.mudou.emit()

    @Slot(str)
    def selecionarPorNome(self, nome):
        for i, item in enumerate(self._itens):
            if item['nome'] == nome:
                self._selecao = [i]
                self.mudou.emit()
                return

    @Slot()
    def limparSelecao(self):
        self._selecao = []
        self.mudou.emit()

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
                cfg = os.path.join(HOME, '.config', 'carinaeos-shell.json')
                try:
                    j = json.load(open(cfg, encoding='utf-8'))
                except (OSError, ValueError):
                    j = {}
                j['papel'] = imagem
                with open(cfg + '.tmp', 'w', encoding='utf-8') as f:
                    json.dump(j, f, ensure_ascii=False, indent=1)
                os.replace(cfg + '.tmp', cfg)
            else:
                subprocess.Popen(['plasma-apply-wallpaperimage', imagem], start_new_session=True)
            self.aviso.emit('Papel de parede: %s' % os.path.basename(os.path.dirname(os.path.dirname(imagem))))
        except Exception as e:
            self.aviso.emit('Não consegui mudar o papel: %s' % e)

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

    @Slot(bool)
    def apagarSelecao(self, permanente):
        alvos = [self._itens[i]['caminho'] for i in self._selecao if 0 <= i < len(self._itens)]
        for caminho in alvos:
            try:
                if permanente:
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
        if os.path.islink(item['caminho']):
            real = os.path.realpath(item['caminho'])
            if os.path.exists(real):
                item = dict(item, caminho=real)
        if item['trancado']:
            try:
                subprocess.Popen(['carinaeos-cadeado', 'abrir', item['caminho']], start_new_session=True)
                self.aviso.emit('A pedir a senha… (F5 para atualizar depois)')
            except Exception as e:
                self.aviso.emit('Não consegui chamar o cadeado: %s' % e)
            return
        if item['pasta']:
            self.entrar(item['caminho'])
        else:
            # abrir com o programa predefinido do sistema (xdg-open), sem bloquear
            correr(['xdg-open', item['caminho']], espera=False)

    @Slot(int)
    def lixeira(self, indice):
        if not (0 <= indice < len(self._itens)):
            return
        caminho = self._itens[indice]['caminho']
        try:
            subprocess.run(['gio', 'trash', caminho], check=True, timeout=30)
        except Exception:
            self.aviso.emit("Não consegui mover para a lixeira: %s" % os.path.basename(caminho))
        self._listar()

    @Slot(int, str)
    def renomear(self, indice, novo):
        if not (0 <= indice < len(self._itens)) or not novo.strip():
            return
        item = self._itens[indice]
        destino = os.path.join(self._caminho, novo.strip())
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

    def _destino_livre(self, nome):
        """Como no Windows: se o nome já existe, cria 'nome - Cópia'."""
        destino = os.path.join(self._caminho, nome)
        if not os.path.exists(destino):
            return destino
        raiz, ext = os.path.splitext(nome)
        candidato = '%s - Cópia%s' % (raiz, ext)
        n = 1
        while os.path.exists(os.path.join(self._caminho, candidato)):
            n += 1
            candidato = '%s - Cópia (%d)%s' % (raiz, n, ext)
        return os.path.join(self._caminho, candidato)

    @Slot()
    def colar(self):
        if not self._copiados:
            return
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


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationName('Carinae Arquivos')
    app.setDesktopFileName('carinaeos-arquivos')

    # ícones claros: o tema da sessão é escuro (ícones brancos) e esta janela é
    # branca — sem isto os ícones ficariam invisíveis. Só afeta este programa.
    QIcon.setThemeSearchPaths(['/usr/share/icons', '/usr/local/share/icons'] +
                              QIcon.themeSearchPaths())
    atual = QIcon.themeName()
    tentativas = []
    if atual and 'dark' in atual.lower():
        tentativas.append(re.sub(r'[-_]?dark', '', atual, flags=re.I))
    tentativas += [atual, 'WhiteSur', 'breeze', 'Adwaita']
    for nome in tentativas:
        if not nome:
            continue
        QIcon.setThemeName(nome)
        if not QIcon.fromTheme('folder').isNull():
            break
    QIcon.setFallbackThemeName('hicolor')

    motor = QQmlApplicationEngine()
    motor.addImageProvider('icones', Icones())
    motor.addImageProvider('miniaturas', Miniaturas())
    arquivos = Arquivos()
    motor.rootContext().setContextProperty('arquivos', arquivos)

    motor.load(os.path.join(AQUI, 'Main.qml'))
    if not motor.rootObjects():
        return 1

    # pasta nos argumentos (caminho ou file:///...): abre lá e seleciona o ficheiro
    pasta, ficheiro = pasta_inicial(sys.argv[1:])
    if pasta:
        arquivos.entrar(pasta)
        if ficheiro:
            arquivos.selecionarPorNome(ficheiro)

    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
