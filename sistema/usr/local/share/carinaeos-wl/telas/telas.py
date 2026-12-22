#!/usr/bin/env python3
# CarinaeOS — Telas: posição, resolução, frequência, rotação e tela principal (sessão Wayland: carinae-monitores-wl)
#   carinae-telas            abre a janela
#   carinae-telas --aplicar  repõe a configuração guardada para os monitores ligados (usado no arranque)
import json
import os
import re
import subprocess
import sys

CONFIG = os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config'),
                      'carinaeos', 'telas-wl.json')
MONITORES = os.environ.get('CARINAE_MONITORES', 'carinae-monitores-wl')
PRINCIPAL = os.path.join(os.path.dirname(CONFIG), 'ecra-principal-wl')   # a Aurora-wl lê este
ROTACOES = ('normal', 'left', 'inverted', 'right')


# ---------------------------------------------------------------- xrandr ----
def _nome_edid(hexa):
    try:
        b = bytes.fromhex(hexa)
    except ValueError:
        return ''
    for i in (54, 72, 90, 108):
        bloco = b[i:i + 18]
        if len(bloco) == 18 and bloco[0:3] == b'\0\0\0' and bloco[3] == 0xFC:
            return bloco[5:].split(b'\n')[0].decode('ascii', 'ignore').strip()
    return ''


def _principal():
    try:
        with open(PRINCIPAL, encoding='utf-8') as f:
            return f.read().strip()
    except OSError:
        return ''


def ler():
    """Os monitores, pela Gravidade-wl (carinae-monitores-wl --listar)."""
    try:
        r = subprocess.run([MONITORES, '--listar'], capture_output=True, text=True, timeout=15)
        saidas = json.loads(r.stdout or '[]')
    except Exception:
        return []
    p = _principal()
    for s in saidas:
        s['principal'] = bool(p) and s['ativo'] and s['nome'] == p
    ativas = [s for s in saidas if s['ativo']]
    if ativas and not any(s['principal'] for s in saidas):
        # como a Aurora-wl: sem escolha, o maior monitor
        max(ativas, key=lambda s: tamanho(s)[0] * tamanho(s)[1])['principal'] = True
    return saidas


def tamanho(s):
    try:
        w, h = (int(v) for v in s['modo'].rstrip('i').split('x'))
    except ValueError:
        w, h = 1024, 768
    return (h, w) if s.get('rotacao') in ('left', 'right') else (w, h)


def correr_xrandr(saidas):
    """(o nome ficou do X11) Aplica pela Gravidade-wl: carinae-monitores-wl --aplicar."""
    ativas = [s for s in saidas if s['ativo']]
    if not ativas:
        return False, 'Tem de ficar pelo menos uma tela ligada.'
    x0 = min(s['x'] for s in ativas)
    y0 = min(s['y'] for s in ativas)
    if not any(s['principal'] for s in ativas):
        max(ativas, key=lambda s: tamanho(s)[0] * tamanho(s)[1])['principal'] = True
    cmd = [MONITORES, '--aplicar']
    for s in saidas:
        cmd += [s['nome'], '1' if s['ativo'] else '0', s.get('modo') or '0x0', str(s.get('taxa') or '0'),
                str(s['x'] - x0), str(s['y'] - y0), s.get('rotacao', 'normal')]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
    except Exception as e:
        return False, str(e)
    ok = r.returncode == 0
    if ok:
        principal = next(s['nome'] for s in ativas if s['principal'])
        try:
            os.makedirs(os.path.dirname(PRINCIPAL), exist_ok=True)
            with open(PRINCIPAL, 'w', encoding='utf-8') as f:
                f.write(principal + '\n')
        except OSError:
            pass
    msg = (r.stdout or r.stderr).strip()
    return ok, msg[6:] if msg.startswith('erro: ') else msg


def chave(saidas):
    return '+'.join(sorted(s['nome'] + ('=' + s['monitor'] if s.get('monitor') else '') for s in saidas))


def carregar():
    try:
        with open(CONFIG, encoding='utf-8') as f:
            return json.load(f)
    except Exception:
        return {}


def guardar(saidas):
    tudo = carregar()
    tudo[chave(saidas)] = [{k: s[k] for k in ('nome', 'ativo', 'principal', 'x', 'y', 'modo', 'taxa', 'rotacao')}
                           for s in saidas]
    os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
    tmp = CONFIG + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(tudo, f, indent=1, ensure_ascii=False)
    os.replace(tmp, CONFIG)


def _edid_de(nome):
    """(placa, EDID) da saída, lidos do kernel; (None, b'') se não houver."""
    import glob
    for p in glob.glob('/sys/class/drm/card[0-9]*-%s/edid' % nome):
        try:
            with open(p, 'rb') as f:
                return p.split('/')[4].split('-')[0], f.read(128)
        except OSError:
            pass
    return None, b''


def _identidade(edid):
    """O que distingue um monitor de outro igual: fabricante, produto, nº de série (base e texto).
    Sem nenhum número de série não se consegue distinguir dois monitores do mesmo modelo: devolve None."""
    if len(edid) < 128 or edid[:8] != b'\x00\xff\xff\xff\xff\xff\xff\x00':
        return None
    serie_txt = b''
    for i in (54, 72, 90, 108):
        b = edid[i:i + 18]
        if b[0:3] == b'\0\0\0' and b[3] == 0xFF:
            serie_txt = b[5:].split(b'\n')[0].strip()
    if edid[12:16] == b'\0\0\0\0' and not serie_txt:
        return None
    return edid[8:16] + serie_txt


def duplicados(saidas):
    """O MESMO monitor ligado por dois cabos (ex.: um à Intel e outro à NVIDIA) aparecia como dois ecrãs,
    um deles invisível (o monitor só mostra uma entrada): janelas e rato perdiam-se lá e o som ia para a
    entrada errada. Fica ligada a saída da placa que desenha (a 1.ª de WLR_DRM_DEVICES); as outras desligam-se."""
    desenha = (os.environ.get('WLR_DRM_DEVICES', '').split(':')[0].rsplit('/', 1)[-1]) or None
    grupos = {}
    for s in saidas:
        placa, edid = _edid_de(s['nome'])
        ident = _identidade(edid)
        if ident:
            grupos.setdefault(ident, []).append((placa, s))
    desligar = []
    for membros in grupos.values():
        if len(membros) < 2:
            continue
        fica = next((s for p, s in membros if p == desenha), None) or next((s for p, s in membros if s['ativo']), membros[0][1])
        desligar += [s['nome'] for p, s in membros if s is not fica]
    return desligar


def _partes_da_chave(k):
    """'HDMI-A-2=HISENSE+VGA-1=M198WA' -> {'HDMI-A-2': 'HISENSE', 'VGA-1': 'M198WA'}"""
    d = {}
    for parte in k.split('+'):
        nome, _, mon = parte.partition('=')
        d[nome] = mon
    return d


def procurar_guardado(saidas):
    """A disposição guardada para estes monitores. Primeiro pelos nomes das saídas (como sempre); se não houver,
    pelos MONITORES (14/12: a Hisense passou da entrada HDMI-A-2 para a HDMI-A-1 e a disposição guardada perdia-se,
    as telas ficavam em posição automática e a tela do S20 deixava de ficar em cima da Hisense). As telas virtuais
    (HEADLESS, o S20) não contam: a Gravidade-wl encosta-as sozinha ao monitor delas."""
    tudo = carregar()
    g = tudo.get(chave(saidas))
    if g:
        return g
    reais = [s for s in saidas if not s['nome'].startswith('HEADLESS')]
    monitores = sorted(s.get('monitor') or '' for s in reais)
    if not reais or '' in monitores or len(set(monitores)) != len(monitores):
        return None                       # sem nome, ou dois monitores iguais: não dá para saber qual é qual
    escolhido = None
    for sem_virtual in (False, True):     # de preferência uma guardada sem telas virtuais; a última guardada ganha
        for k, lista in tudo.items():
            d = _partes_da_chave(k)
            if sem_virtual and any(n.startswith('HEADLESS') for n in d):
                continue
            if sorted(m for n, m in d.items() if not n.startswith('HEADLESS')) == monitores:
                escolhido = (lista, d)
    if not escolhido:
        return None
    lista, d = escolhido
    agora = {s['monitor']: s['nome'] for s in reais}
    novo = []
    for g in lista:
        mon = d.get(g['nome'])
        if g['nome'].startswith('HEADLESS') or mon not in agora:
            continue
        novo.append(dict(g, nome=agora[mon]))
    return novo or None


def aplicar_guardado():
    saidas = ler()
    if not saidas:
        return 1
    guardado = procurar_guardado(saidas)
    if not guardado:
        fora = [s for s in saidas if s['nome'] in duplicados(saidas) and s['ativo']]
        if not fora:
            return 0
        for s in fora:
            s['ativo'] = False
            s['principal'] = False
            print('carinae-telas: %s é o mesmo monitor que outra saída: desligada' % s['nome'], file=sys.stderr)
        ok, msg = correr_xrandr(saidas)
        if not ok:
            print('carinae-telas:', msg, file=sys.stderr)
        return 0 if ok else 1
    por_nome = {g['nome']: g for g in guardado}
    antes = [dict(x) for x in saidas]
    for s in saidas:
        g = por_nome.get(s['nome'])
        if not g:
            continue
        mod = next((m for m in s['modos'] if m['res'] == g.get('modo')), None)
        if g.get('ativo') and not mod:
            continue                      # o modo já não existe: deixa como está
        s.update({k: g[k] for k in ('ativo', 'principal', 'x', 'y', 'modo', 'rotacao') if k in g})
        s['taxa'] = g.get('taxa') if mod and g.get('taxa') in mod['taxas'] else (mod['taxas'][0] if mod else '')
    # já está tudo como guardado? então não se mexe nos monitores (não vale a pena piscar os monitores)
    def chave_estado(x):
        try:
            taxa = round(float(x.get('taxa') or 0), 1)
        except ValueError:
            taxa = 0
        return (x['nome'], bool(x['ativo']), x['ativo'] and x['modo'], x['ativo'] and taxa, x['ativo'] and x['x'],
                x['ativo'] and x['y'], x['ativo'] and x.get('rotacao', 'normal'), x['ativo'] and bool(x['principal']))
    if [chave_estado(x) for x in antes] == [chave_estado(x) for x in saidas]:
        return 0
    ok, msg = correr_xrandr(saidas)
    if not ok:
        print('carinae-telas:', msg, file=sys.stderr)
    return 0 if ok else 1


# ------------------------------------------------------------------- GUI ----
def janela():
    sys.path.insert(0, os.environ.get('CARINAE_COMUM') or next((d for d in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum') if os.path.isdir(d)), '/usr/share/carinaeos/comum'))
    from base import iniciar
    from PySide6.QtCore import QObject, Property, Signal, Slot

    class Telas(QObject):
        mudou = Signal()

        def __init__(self):
            super().__init__()
            self._saidas = ler()
            self._anterior = None

        @Property('QVariantList', notify=mudou)
        def saidas(self):
            return self._saidas

        @Slot()
        def recarregar(self):
            self._saidas = ler()
            self.mudou.emit()

        @Slot('QVariantList', result=str)
        def aplicar(self, novas):
            novas = [dict(s) for s in novas]
            self._anterior = [dict(s) for s in ler()]
            ok, msg = correr_xrandr(novas)
            if not ok:
                return msg or 'A Gravidade-wl recusou esta configuração.'
            return ''

        @Slot()
        def manter(self):
            self._saidas = ler()
            guardar(self._saidas)
            self._anterior = None
            self.mudou.emit()

        @Slot()
        def reverter(self):
            if self._anterior:
                correr_xrandr(self._anterior)
            self._anterior = None
            self.recarregar()

    aqui = os.path.dirname(os.path.abspath(__file__))
    return iniciar('carinae-telas', 'Carinae Telas', 'preferences-desktop-display',
                   os.path.join(aqui, 'Main.qml'), {'telas': Telas})


if __name__ == '__main__':
    if '--aplicar' in sys.argv:
        sys.exit(aplicar_guardado())
    if '--listar' in sys.argv:
        print(json.dumps(ler(), indent=1, ensure_ascii=False))
        sys.exit(0)
    sys.exit(janela())
