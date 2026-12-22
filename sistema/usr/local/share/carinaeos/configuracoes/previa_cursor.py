# CarinaeOS — prévia de um tema de cursor (lê os ficheiros Xcursor de verdade, de qualquer tema instalado)
# Desenha seta, mão, texto e "a abrir" lado a lado num PNG pequeno (para a escolha nas Configurações).
import os
import struct

PASTAS_ICONES = ['/usr/share/icons', '/usr/local/share/icons',
                 os.path.expanduser('~/.local/share/icons'), os.path.expanduser('~/.icons')]
NOMES = [('default', 'left_ptr'), ('pointer', 'hand2', 'hand1'), ('text', 'xterm'), ('progress', 'left_ptr_watch', 'watch')]


def ler_xcursor(caminho, tamanho=32):
    """devolve (largura, altura, bytes ARGB32) da primeira imagem do tamanho mais próximo"""
    with open(caminho, 'rb') as f:
        d = f.read()
    if d[:4] != b'Xcur':
        return None
    _, _, ntoc = struct.unpack_from('<III', d, 4)
    imagens = []
    for i in range(ntoc):
        tipo, sub, pos = struct.unpack_from('<III', d, 16 + i * 12)
        if tipo == 0xfffd0002:
            imagens.append((abs(sub - tamanho), pos))
    if not imagens:
        return None
    pos = sorted(imagens)[0][1]
    _, _, _, _, w, h, _, _, _ = struct.unpack_from('<IIIIIIIII', d, pos)
    return w, h, d[pos + 36: pos + 36 + w * h * 4]


def achar(tema, nomes, visto=None):
    """procura o cursor no tema e nos que ele herda"""
    visto = visto or set()
    if tema in visto:
        return None
    visto.add(tema)
    for base in PASTAS_ICONES:
        for n in nomes:
            p = os.path.join(base, tema, 'cursors', n)
            if os.path.exists(p):
                return p
    for base in PASTAS_ICONES:
        idx = os.path.join(base, tema, 'index.theme')
        try:
            for l in open(idx, encoding='utf-8', errors='ignore'):
                if l.startswith('Inherits='):
                    for pai in l.split('=', 1)[1].strip().split(','):
                        r = achar(pai.strip(), nomes, visto)
                        if r:
                            return r
        except OSError:
            pass
    return None


def gerar_previa(tema, destino, tamanho=32):
    from PySide6.QtGui import QImage, QPainter, QColor
    largura, altura = 4 * (tamanho + 12) + 12, tamanho + 16
    img = QImage(largura, altura, QImage.Format_ARGB32_Premultiplied)
    img.fill(QColor(0, 0, 0, 0))
    p = QPainter(img)
    x = 12
    algum = False
    for nomes in NOMES:
        c = achar(tema, nomes)
        r = ler_xcursor(c, tamanho) if c else None
        if r:
            w, h, px = r
            im = QImage(px, w, h, w * 4, QImage.Format_ARGB32_Premultiplied).copy()
            if w != tamanho:
                im = im.scaled(tamanho, tamanho)
            p.drawImage(x, 8, im)
            algum = True
        x += tamanho + 12
    p.end()
    if not algum:
        return False
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    return img.save(destino)


def temas_instalados():
    """[(id, nome)] dos temas que têm cursores; os do CarinaeOS primeiro"""
    vistos = {}
    for base in PASTAS_ICONES:
        try:
            nomes = sorted(os.listdir(base))
        except OSError:
            continue
        for t in nomes:
            if t == 'default' or t in vistos or not os.path.isdir(os.path.join(base, t, 'cursors')):
                continue
            nome = t
            try:
                for l in open(os.path.join(base, t, 'index.theme'), encoding='utf-8', errors='ignore'):
                    if l.startswith('Name='):
                        nome = l.split('=', 1)[1].strip() or t
                        break
            except OSError:
                pass
            vistos[t] = nome
    ordem = ['CarinaeOS-Cursor', 'CarinaeOS-Cursor-Claro', 'CarinaeOS-Cursor-Lotus', 'CarinaeOS-Cursor-Aurora',
             'CarinaeOS-Cursor-Contraste', 'CarinaeOS-Cursor-Ponta']
    nossos = [(t, vistos[t]) for t in ordem if t in vistos]
    outros = sorted([(t, n) for t, n in vistos.items() if t not in ordem], key=lambda x: x[1].lower())
    return nossos + outros
