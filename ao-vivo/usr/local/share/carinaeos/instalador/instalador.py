#!/usr/bin/python3
"""CarinaeOS — o instalador (a janela, em ecrã inteiro). O trabalho nos discos é do /usr/lib/carinaeos/instalador
(como root, pelo pkexec; na sessão ao vivo não pede senha). Só existe na ISO.

Tudo o que o Calamares tinha: língua (todas as do Debian) e formatos, mapa com os fusos horários e deteção pelo IP,
teclado (modelo, disposição, variante, desenho e experimentar — muda na hora na sessão ao vivo), disco (com o
antes/depois), conta (com a senha do administrador opcional), resumo, apresentação e fim. As janelas em 8 línguas."""
import gettext
import json
import math
import os
import re
import subprocess
import sys
import unicodedata
import zoneinfo
from datetime import datetime

from PySide6.QtCore import Property, QObject, QProcess, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QFontDatabase, QGuiApplication, QIcon
from PySide6.QtNetwork import QNetworkAccessManager, QNetworkReply, QNetworkRequest
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
FERRAMENTA = os.environ.get('CARINAEOS_INSTALADOR') or '/usr/lib/carinaeos/instalador'
RAIZ = os.environ.get('CARINAEOS_INSTALADOR_RAIZ', '')      # (ensaios: onde estão os dados do sistema)
GEOIP = 'https://geoip.kde.org/v1/calamares'                 # o mesmo serviço que o Calamares usa


def caminho(p):
    return RAIZ + p if RAIZ and os.path.exists(RAIZ + p) else p


# as línguas das janelas do instalador (as outras línguas do sistema ficam com as janelas em inglês)
LINGUAS_JANELA = ('pt_PT', 'pt_BR', 'en_US', 'en_GB', 'es', 'fr', 'de', 'it')


def janela_de(locale):
    """A língua das janelas para uma língua do sistema (pt_BR.UTF-8 -> pt_BR, de_AT.UTF-8 -> de, ja_JP -> en_US)."""
    base = locale.split('.')[0].split('@')[0]
    lang, _, pais = base.partition('_')
    if lang == 'pt':
        return 'pt_BR' if pais == 'BR' else 'pt_PT'
    if lang == 'en':
        return 'en_US' if pais in ('US', 'CA', 'PH', '') else 'en_GB'
    return lang if lang in ('es', 'fr', 'de', 'it') else 'en_US'


def _tradutor(dominio, ui):
    pref = {'pt_PT': ['pt'], 'pt_BR': ['pt_BR', 'pt'], 'en_US': [], 'en_GB': ['en_GB']}.get(ui, [ui])
    if not pref:
        return lambda s: s
    return gettext.translation(dominio, localedir=caminho('/usr/share/locale'), languages=pref, fallback=True).gettext


def sem_acentos(s):
    return ''.join(c for c in unicodedata.normalize('NFKD', s) if not unicodedata.combining(c)).lower()


def maiuscula(s):
    return s[:1].upper() + s[1:]


def legivel(n):
    n = float(n or 0)
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if n < 1000 or u == 'TB':
            return ('%.0f %s' if u in ('B', 'KB', 'MB') or n >= 100 else '%.1f %s') % (n, u)
        n /= 1000


# ---- as línguas (todas as do Debian, em UTF-8), com o nome na própria língua ------------------------------------
def _iso(ficheiro, chave):
    try:
        return json.load(open(caminho('/usr/share/iso-codes/json/' + ficheiro), encoding='utf-8'))[chave]
    except (OSError, ValueError, KeyError):
        return []


def linguas():
    nomes = {}
    for x in _iso('iso_639-3.json', '639-3'):
        nomes[x.get('alpha_2') or x['alpha_3']] = (x['name'], 'iso_639-3')
    for x in _iso('iso_639-2.json', '639-2'):
        nomes.setdefault(x.get('alpha_2') or x['alpha_3'], (x['name'], 'iso_639-2'))
    paises = {x['alpha_2']: x['name'] for x in _iso('iso_3166-1.json', '3166-1')}
    r = []
    try:
        linhas = open(caminho('/usr/share/i18n/SUPPORTED'), encoding='utf-8').read().splitlines()
    except OSError:
        linhas = ['pt_PT.UTF-8 UTF-8', 'pt_BR.UTF-8 UTF-8', 'en_US.UTF-8 UTF-8']
    tr_cache = {}
    for ln in linhas:
        cod, _, cs = ln.partition(' ')
        if cs.strip() != 'UTF-8' or '.UTF-8' not in cod:
            continue
        base = cod.split('.')[0]
        lang, _, pais = base.partition('_')
        if lang not in nomes:
            continue
        nome_en, dom = nomes[lang]
        if lang not in tr_cache:
            l1 = gettext.translation(dom, localedir=caminho('/usr/share/locale'), languages=[lang], fallback=True)
            l2 = gettext.translation('iso_3166-1', localedir=caminho('/usr/share/locale'), languages=[lang], fallback=True)
            tr_cache[lang] = (l1.gettext, l2.gettext)
        tl, tp = tr_cache[lang]
        nativo = maiuscula(tl(nome_en).split(';')[0].strip())
        pnome = tp(paises.get(pais, pais)) if pais else ''
        mod = cod.split('@')[1] if '@' in cod else ''
        nome = nativo + (' (%s)' % pnome if pnome else '') + (' — %s' % mod if mod else '')
        r.append(dict(id=cod, nome=nome, ingles=nome_en + (' (%s)' % paises.get(pais, pais) if pais else ''),
                      lang=lang, pais=pais, procura=sem_acentos(nome + ' ' + nome_en + ' ' + cod)))
    r.sort(key=lambda x: sem_acentos(x['nome']))
    return r


# ---- o teclado: modelos, disposições e variantes (nomes traduzidos), o desenho e aplicar na hora ------------------
def teclados(ui):
    tr = _tradutor('xkeyboard-config', ui)
    modelos, disp, var, secao = [], [], {}, ''
    try:
        for ln in open(caminho('/usr/share/X11/xkb/rules/evdev.lst'), encoding='utf-8'):
            if ln.startswith('!'):
                secao = ln[1:].strip()
                continue
            ln = ln.strip()
            if not ln:
                continue
            cod, _, resto = ln.partition(' ')
            resto = resto.strip()
            if secao == 'model':
                modelos.append(dict(id=cod, nome=tr(resto)))
            elif secao == 'layout':
                disp.append(dict(id=cod, nome=tr(resto), procura=sem_acentos(tr(resto) + ' ' + resto + ' ' + cod)))
            elif secao == 'variant':
                b, _, nome = resto.partition(': ')
                var.setdefault(b, []).append(dict(id=cod, nome=tr(nome)))
    except OSError:
        pass
    disp.sort(key=lambda x: sem_acentos(x['nome']))
    modelos.sort(key=lambda x: (x['id'] not in ('pc105', 'pc104'), sem_acentos(x['nome'])))
    for v in var.values():
        v.sort(key=lambda x: sem_acentos(x['nome']))
    return modelos, disp, var


def teclado_de(locale, disposicoes):
    """A disposição que costuma ir com uma língua (pt_PT -> pt, pt_BR -> br, en_GB -> gb, de_CH -> ch)."""
    base = locale.split('.')[0].split('@')[0]
    lang, _, pais = base.partition('_')
    ids = {d['id'] for d in disposicoes}
    for c in ({'en_US': 'us', 'en_GB': 'gb', 'pt_BR': 'br'}.get(base), pais.lower(), lang):
        if c and c in ids:
            return c
    return 'us'


MORTAS = dict(dead_acute='´', dead_grave='`', dead_tilde='~', dead_circumflex='^', dead_diaeresis='¨',
              dead_cedilla='¸', dead_abovering='°', dead_caron='ˇ', dead_breve='˘', dead_ogonek='˛',
              dead_doubleacute='˝', dead_abovedot='˙', dead_macron='¯', dead_belowdot='.', dead_stroke='/',
              dead_greek='µ', dead_hook='?', dead_horn='+')
# as teclas (códigos da consola) de um teclado de 105 teclas, linha a linha
LINHAS = [[41, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13],
          [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27],
          [30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 43],
          [86, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53]]


def _simbolo(s):
    s = s.lstrip('+')
    if s.startswith('U+'):
        try:
            c = chr(int(s[2:], 16))
            return c if c.isprintable() and not c.isspace() else ''
        except ValueError:
            return ''
    if s.startswith('dead_'):
        return MORTAS.get(s, '')
    return s if len(s) == 1 else ''


def desenho(disposicao, variante, modelo):
    """As três camadas de cada tecla (normal, Shift, AltGr), pelo ckbcomp (o que o Debian usa na consola)."""
    try:
        r = subprocess.run(['ckbcomp', '-model', modelo or 'pc105', '-layout', disposicao, '-variant', variante or ''],
                           capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return []
    teclas = {}
    for ln in r.stdout.splitlines():
        m = re.match(r'keycode\s+(\d+)\s*=\s*(.*)', ln)
        if m:
            s = m.group(2).split()
            teclas[int(m.group(1))] = [_simbolo(x) for x in (s + ['', '', ''])[:3]]
    if not teclas:
        return []
    vazio = ['', '', '']
    return [[dict(n=teclas.get(k, vazio)[0], s=teclas.get(k, vazio)[1], a=teclas.get(k, vazio)[2]) for k in linha]
            for linha in LINHAS]


def aplicar_teclado(disposicao, variante, modelo):
    """Muda já o teclado da sessão ao vivo (para a senha ser escrita com as teclas certas): no Wayland pelo
    ~/.config/carinaeos/teclado.json (a Gravidade-wl aplica-o na hora), no X11 com o setxkbmap."""
    if os.environ.get('WAYLAND_DISPLAY'):
        cfg = os.path.join(os.path.expanduser('~'), '.config', 'carinaeos')
        p = os.path.join(cfg, 'teclado.json')
        try:
            t = json.load(open(p, encoding='utf-8'))
        except (OSError, ValueError):
            t = dict(trocar='grp:alt_shift_toggle', numlock=True, atraso=600, ritmo=25, capsCtrl=False)
        t['disposicoes'], t['variantes'] = [disposicao], [variante or '']
        os.makedirs(cfg, exist_ok=True)
        with open(p + '.tmp', 'w', encoding='utf-8') as f:
            json.dump(t, f)
        os.replace(p + '.tmp', p)
    elif os.environ.get('DISPLAY'):
        subprocess.run(['setxkbmap', '-model', modelo or 'pc105', '-layout', disposicao, '-variant', variante or ''],
                       capture_output=True, timeout=10)


# ---- os fusos horários (com as coordenadas, para o mapa) ---------------------------------------------------------
NOMES_PT = {'Lisbon': 'Lisboa', 'Azores': 'Açores', 'Sao Paulo': 'São Paulo', 'Cape Verde': 'Cabo Verde',
            'Sao Tome': 'São Tomé', 'Dili': 'Díli', 'London': 'Londres', 'Berlin': 'Berlim', 'Rome': 'Roma',
            'Brussels': 'Bruxelas', 'Zurich': 'Zurique', 'Amsterdam': 'Amesterdão', 'Luxembourg': 'Luxemburgo',
            'Dublin': 'Dublim', 'Athens': 'Atenas', 'Warsaw': 'Varsóvia', 'Vienna': 'Viena', 'Prague': 'Praga',
            'Copenhagen': 'Copenhaga', 'Stockholm': 'Estocolmo', 'Moscow': 'Moscovo', 'New York': 'Nova Iorque',
            'Bahia': 'Baía (Salvador)', 'Belem': 'Belém', 'Cuiaba': 'Cuiabá', 'Noronha': 'Fernando de Noronha',
            'Mexico City': 'Cidade do México', 'Tokyo': 'Tóquio', 'Shanghai': 'Xangai', 'Johannesburg': 'Joanesburgo',
            'Canary': 'Canárias', 'Maceio': 'Maceió', 'Araguaina': 'Araguaína', 'Santarem': 'Santarém'}
CONTINENTES = {
    'pt': dict(Europe='Europa', America='América', Africa='África', Asia='Ásia', Atlantic='Atlântico',
               Australia='Austrália', Pacific='Pacífico', Indian='Índico', Antarctica='Antártida', Arctic='Ártico'),
    'en': dict(Europe='Europe', America='America', Africa='Africa', Asia='Asia', Atlantic='Atlantic',
               Australia='Australia', Pacific='Pacific', Indian='Indian Ocean', Antarctica='Antarctica', Arctic='Arctic'),
    'es': dict(Europe='Europa', America='América', Africa='África', Asia='Asia', Atlantic='Atlántico',
               Australia='Australia', Pacific='Pacífico', Indian='Índico', Antarctica='Antártida', Arctic='Ártico'),
    'fr': dict(Europe='Europe', America='Amérique', Africa='Afrique', Asia='Asie', Atlantic='Atlantique',
               Australia='Australie', Pacific='Pacifique', Indian='Océan Indien', Antarctica='Antarctique', Arctic='Arctique'),
    'de': dict(Europe='Europa', America='Amerika', Africa='Afrika', Asia='Asien', Atlantic='Atlantik',
               Australia='Australien', Pacific='Pazifik', Indian='Indischer Ozean', Antarctica='Antarktis', Arctic='Arktis'),
    'it': dict(Europe='Europa', America='America', Africa='Africa', Asia='Asia', Atlantic='Atlantico',
               Australia='Australia', Pacific='Pacifico', Indian='Oceano Indiano', Antarctica='Antartide', Arctic='Artico')}


def _coord(s, graus):
    sinal = -1 if s[0] == '-' else 1
    s = s[1:]
    g, m, sec = int(s[:graus]), int(s[graus:graus + 2]), int(s[graus + 2:graus + 4] or 0)
    return sinal * (g + m / 60 + sec / 3600)


def fusos(ui):
    tr = _tradutor('iso_3166-1', ui)
    paises = {x['alpha_2']: tr(x['name']) for x in _iso('iso_3166-1.json', '3166-1')}
    cont = CONTINENTES.get(ui[:2], CONTINENTES['en'])
    r = []
    try:
        linhas = open(caminho('/usr/share/zoneinfo/zone.tab'), encoding='utf-8').read().splitlines()
    except OSError:
        linhas = []
    for ln in linhas:
        if ln.startswith('#') or not ln.strip():
            continue
        c = ln.split('\t')
        if len(c) < 3:
            continue
        pais, coords, z = c[0], c[1], c[2]
        m = re.match(r'([+-]\d+)([+-]\d+)', coords)
        if not m:
            continue
        lat, lon = _coord(m.group(1), 2), _coord(m.group(2), 3)
        cidade = z.split('/')[-1].replace('_', ' ')
        if ui.startswith('pt'):
            cidade = NOMES_PT.get(cidade, cidade)
        try:
            off = datetime.now(zoneinfo.ZoneInfo(z)).utcoffset().total_seconds() / 3600
        except Exception:
            continue
        h = int(abs(off))
        mi = int(round((abs(off) - h) * 60))
        utc = 'UTC' if not off else 'UTC%s%d%s' % ('+' if off > 0 else '−', h, ':%02d' % mi if mi else '')
        r.append(dict(id=z, cidade=cidade, pais=paises.get(pais, pais), codigoPais=pais,
                      regiao=cont.get(z.split('/')[0], z.split('/')[0]), lat=lat, lon=lon, utc=utc,
                      procura=sem_acentos(' '.join((cidade, z.replace('_', ' '), paises.get(pais, ''), pais)))))
    r.sort(key=lambda x: sem_acentos(x['cidade']))
    return r


# o fuso principal dos países com vários (os outros: o primeiro do zone.tab)
FUSO_PRINCIPAL = {'PT': 'Europe/Lisbon', 'BR': 'America/Sao_Paulo', 'US': 'America/New_York', 'ES': 'Europe/Madrid',
                  'CA': 'America/Toronto', 'AU': 'Australia/Sydney', 'RU': 'Europe/Moscow', 'MX': 'America/Mexico_City',
                  'AR': 'America/Argentina/Buenos_Aires', 'CN': 'Asia/Shanghai', 'DE': 'Europe/Berlin', 'ID': 'Asia/Jakarta',
                  'KZ': 'Asia/Almaty', 'CL': 'America/Santiago', 'EC': 'America/Guayaquil', 'UA': 'Europe/Kyiv',
                  'FR': 'Europe/Paris', 'IT': 'Europe/Rome', 'GB': 'Europe/London', 'NZ': 'Pacific/Auckland',
                  'MN': 'Asia/Ulaanbaatar', 'CD': 'Africa/Kinshasa', 'PG': 'Pacific/Port_Moresby', 'MY': 'Asia/Kuala_Lumpur',
                  'UZ': 'Asia/Tashkent', 'GL': 'America/Nuuk', 'PF': 'Pacific/Tahiti', 'KI': 'Pacific/Tarawa'}


# ---- o exemplo dos formatos (das definições de língua, que existem mesmo sem a língua estar gerada) ---------------
def _categoria(nome, cat, fundo=0):
    """As chaves de uma categoria (LC_TIME…) de /usr/share/i18n/locales/NOME, seguindo os «copy»."""
    if fundo > 6:
        return {}
    try:
        linhas = open(caminho('/usr/share/i18n/locales/' + nome), encoding='utf-8', errors='replace').read().splitlines()
    except OSError:
        return {}
    esc, com = '\\', '#'
    for ln in linhas[:30]:
        if ln.startswith('escape_char'):
            esc = ln.split()[1]
        elif ln.startswith('comment_char'):
            com = ln.split()[1]
    dentro, d = False, {}
    for ln in linhas:
        s = ln.strip()
        if not s or s.startswith(com):
            continue
        if s == cat:
            dentro = True
            continue
        if dentro and s.startswith('END ' + cat):
            break
        if dentro:
            k, _, v = s.partition(' ')
            v = v.strip()
            if k == 'copy':
                return _categoria(v.strip('"'), cat, fundo + 1)
            v = re.sub(r'<U([0-9A-Fa-f]{4,6})>', lambda m: chr(int(m.group(1), 16)), v)
            d[k] = v.replace(esc + esc, '\0').replace(esc, '').replace('\0', esc)
    return d


def exemplo_formatos(locale):
    nome = locale.replace('.UTF-8', '')
    tempo, num, mon = _categoria(nome, 'LC_TIME'), _categoria(nome, 'LC_NUMERIC'), _categoria(nome, 'LC_MONETARY')
    if not tempo or not num:
        return ''
    hoje = datetime.now()
    meses = [x.strip().strip('"') for x in tempo.get('mon', '').split(';')]
    abmeses = [x.strip().strip('"') for x in tempo.get('abmon', '').split(';')]
    f = tempo.get('d_fmt', '"%Y-%m-%d"').strip('"')
    if len(meses) == 12:
        f = f.replace('%B', meses[hoje.month - 1])
    if len(abmeses) == 12:
        f = f.replace('%b', abmeses[hoje.month - 1])
    try:
        data = hoje.strftime(f)
    except ValueError:
        data = hoje.strftime('%Y-%m-%d')
    dp = num.get('decimal_point', '"."').strip('"') or '.'
    ts = num.get('thousands_sep', '""').strip('"')
    numero = '{:,}'.format(1234567).replace(',', ts) + dp + '89'
    return '  ·  '.join(x for x in (data, numero, mon.get('currency_symbol', '').strip('"')) if x)

class Instalador(QObject):
    mudou = Signal()
    textosMudaram = Signal()
    fusoDetetado = Signal(str)

    def __init__(self):
        super().__init__()
        self._discos, self._passo, self._erro = [], '', ''
        self._progresso, self._ocupado, self._feito, self._resultado = -1.0, False, False, {}
        self._windows = {}
        self._proc = None
        self._linguas = linguas()
        self._ui = 'pt_PT'
        self._internet = False
        self._geoip_feito = False
        self._carregar_ui()
        self._rede = QNetworkAccessManager(self)
        QTimer.singleShot(200, self._geoip)

    def _carregar_ui(self):
        self._modelos, self._disposicoes, self._variantes = teclados(self._ui)
        self._fusos = fusos(self._ui)
        try:
            self._ordem_zonas = [ln.split('\t')[0:3:2] for ln in open(caminho('/usr/share/zoneinfo/zone.tab'), encoding='utf-8')
                                 if ln.strip() and not ln.startswith('#')]
        except OSError:
            self._ordem_zonas = []

    # ---- a deteção do fuso pelo IP (só se houver internet; como o Calamares) -----------------------------------
    def _geoip(self):
        if os.environ.get('CARINAEOS_INSTALADOR_SEM_REDE') == '1':
            self._geoip_feito = True
            self.mudou.emit()
            return
        req = QNetworkRequest(QUrl(GEOIP))
        req.setTransferTimeout(5000)
        resp = self._rede.get(req)

        def fim():
            try:
                if resp.error() == QNetworkReply.NetworkError.NoError:
                    self._internet = True
                    z = json.loads(bytes(resp.readAll()).decode('utf-8', 'replace')).get('time_zone', '')
                    if z and any(f['id'] == z for f in self._fusos):
                        self.fusoDetetado.emit(z)
            except (ValueError, AttributeError):
                pass
            self._geoip_feito = True
            resp.deleteLater()
            self.mudou.emit()
        resp.finished.connect(fim)

    # ---- o ajudante (root) ---------------------------------------------------------------------------------
    def _correr(self, args, entrada, fim):
        self._erro = ''
        self._ocupado = True
        self.mudou.emit()
        p = QProcess(self)
        cmd = [FERRAMENTA] + args
        if os.geteuid() != 0:
            cmd = ['pkexec'] + cmd
        linhas = []
        resto = ['']

        def ler():
            dados = resto[0] + bytes(p.readAllStandardOutput()).decode('utf-8', 'replace')
            *completas, resto[0] = dados.split('\n')
            for ln in completas:
                if ln.startswith('@passo '):
                    self._passo = ln[7:]
                elif ln.startswith('@progresso '):
                    try:
                        self._progresso = max(0.0, min(1.0, int(ln[11:]) / 100.0))
                    except ValueError:
                        pass
                elif ln.startswith('@erro '):
                    self._erro = ln[6:]
                elif ln.startswith('@json '):
                    try:
                        linhas.append(json.loads(ln[6:]))
                    except ValueError:
                        pass
            self.mudou.emit()

        def acabou(codigo, _e):
            ler()
            self._ocupado = False
            if codigo != 0 and not self._erro:
                self._erro = 'código %d — /var/log/carinaeos-instalador.log' % codigo
            fim(codigo == 0 and not self._erro, linhas)
            self.mudou.emit()
        p.readyReadStandardOutput.connect(ler)
        p.finished.connect(acabou)
        p.start(cmd[0], cmd[1:])
        if entrada is not None:
            p.write(entrada.encode('utf-8'))
            p.closeWriteChannel()
        self._proc = p

    @Slot()
    def listarDiscos(self):
        def fim(ok, linhas):
            for d in linhas:
                d['tamanhoTexto'] = legivel(d.get('bytes'))
                d['titulo'] = d.get('modelo') or d['nome']
                for p in d.get('particoes', []):
                    p['tamanhoTexto'] = legivel(p.get('bytes'))
            self._discos = linhas
        self._correr(['discos'], None, fim)

    @Slot(str)
    def medirWindows(self, particao):
        def fim(ok, linhas):
            if ok and linhas:
                self._windows = dict(linhas[0], particao=particao)
        self._windows = {}
        self._correr(['minimo', particao], None, fim)

    @Slot(str)
    def instalar(self, pedido):
        self._feito, self._progresso, self._passo = False, 0.0, ''

        def fim(ok, linhas):
            self._feito = ok
            if linhas:
                self._resultado = linhas[-1]
        self._correr(['instalar'], pedido + '\n', fim)

    @Slot()
    def reiniciar(self):
        QProcess.startDetached('systemctl', ['reboot'])

    @Slot()
    def sair(self):
        if self._ocupado and self._proc is not None and self._proc.state() != QProcess.NotRunning:
            return          # nunca a meio de uma tarefa nos discos
        QGuiApplication.quit()

    # ---- utilidades para a janela ------------------------------------------------------------------------------
    @Slot(str)
    def mudarJanela(self, ui):
        """A língua das janelas mudou: os nomes dos teclados e dos países também."""
        if ui in LINGUAS_JANELA and ui != self._ui:
            self._ui = ui
            self._carregar_ui()
            self.textosMudaram.emit()

    @Slot(str, result=str)
    def janelaDe(self, locale):
        return janela_de(locale)

    @Slot(str, result=str)
    def tecladoDe(self, locale):
        return teclado_de(locale, self._disposicoes)

    @Slot(str, str, str, result='QVariantList')
    def desenhoTeclado(self, disposicao, variante, modelo):
        return desenho(disposicao, variante, modelo)

    @Slot(str, str, str)
    def aplicarTeclado(self, disposicao, variante, modelo):
        try:
            aplicar_teclado(disposicao, variante, modelo)
        except (OSError, subprocess.TimeoutExpired):
            pass

    @Slot(float, float, result=str)
    def fusoPerto(self, lon, lat):
        """O fuso da cidade mais perto de um clique no mapa."""
        def dist(f):
            dl = math.radians(f['lon'] - lon)
            a, b = math.radians(lat), math.radians(f['lat'])
            return math.acos(max(-1.0, min(1.0, math.sin(a) * math.sin(b) + math.cos(a) * math.cos(b) * math.cos(dl))))
        return min(self._fusos, key=dist)['id'] if self._fusos else ''

    @Slot(str, result=str)
    def utilizadorDe(self, nome):
        p = sem_acentos(nome.strip().split(' ')[0] if nome.strip() else '')
        p = re.sub(r'[^a-z0-9_-]', '', p)
        return p if p and p[0].isalpha() else ('u' + p if p else '')

    @Slot(str, result=str)
    def procuraDe(self, texto):
        return sem_acentos(texto.strip())

    @Slot(str, result=str)
    def horaEm(self, fuso):
        try:
            return datetime.now(zoneinfo.ZoneInfo(fuso)).strftime('%H:%M')
        except Exception:
            return ''

    @Slot(str, result=str)
    def exemploFormatos(self, locale):
        """Como ficam a data, os números e a moeda nessa língua."""
        try:
            return exemplo_formatos(locale)
        except Exception:
            return ''

    @Slot(str, result=str)
    def fusoDoPais(self, pais):
        """O fuso principal de um país (para a língua escolhida, quando não há internet)."""
        if pais in FUSO_PRINCIPAL and any(f['id'] == FUSO_PRINCIPAL[pais] for f in self._fusos):
            return FUSO_PRINCIPAL[pais]
        for z in self._ordem_zonas:
            if len(z) == 2 and z[0] == pais:
                return z[1].strip()
        return ''

    @Slot(float, result=str)
    def legivel(self, n):
        return legivel(n)

    @Slot(str, result=str)
    def icone(self, nome):
        """O ícone de uma app do CarinaeOS (SVG), para a apresentação."""
        for base in ('/usr/local/share/icons/hicolor/scalable/apps/', '/usr/share/icons/hicolor/scalable/apps/'):
            p = caminho(base + nome + '.svg')
            if os.path.isfile(p):
                return QUrl.fromLocalFile(p).toString()
        return ''

    @Slot(str, result=int)
    def forcaSenha(self, s):
        """0 fraca · 1 razoável · 2 boa · 3 forte (comprimento e variedade, como o indicador do Calamares)."""
        if len(s) < 4:
            return 0
        tipos = sum(bool(re.search(x, s)) for x in (r'[a-z]', r'[A-Z]', r'[0-9]', r'[^A-Za-z0-9]'))
        pts = (len(s) >= 8) + (len(s) >= 12) + (tipos >= 2) + (tipos >= 3)
        return 0 if pts == 0 else 1 if pts <= 1 else 2 if pts <= 3 else 3

    # ---- propriedades -------------------------------------------------------------------------------------------
    @Property('QVariantList', constant=True)
    def linguas(self):
        return self._linguas

    @Property('QVariantList', notify=textosMudaram)
    def modelos(self):
        return self._modelos

    @Property('QVariantList', notify=textosMudaram)
    def disposicoes(self):
        return self._disposicoes

    @Property('QVariantMap', notify=textosMudaram)
    def variantes(self):
        return self._variantes

    @Property('QVariantList', notify=textosMudaram)
    def listaFusos(self):
        return self._fusos

    @Property('QVariantList', notify=mudou)
    def discos(self):
        return self._discos

    @Property('QVariantMap', notify=mudou)
    def windows(self):
        return self._windows

    @Property(str, notify=mudou)
    def passo(self):
        return self._passo

    @Property(str, notify=mudou)
    def erro(self):
        return self._erro

    @Property(float, notify=mudou)
    def progresso(self):
        return self._progresso

    @Property(bool, notify=mudou)
    def ocupado(self):
        return self._ocupado

    @Property(bool, notify=mudou)
    def feito(self):
        return self._feito

    @Property('QVariantMap', notify=mudou)
    def resultado(self):
        return self._resultado

    @Property(bool, constant=True)
    def uefi(self):
        return os.path.isdir('/sys/firmware/efi')

    @Property(bool, notify=mudou)
    def internet(self):
        return self._internet

    @Property(bool, notify=mudou)
    def internetVerificada(self):
        return self._geoip_feito

    @Property(float, constant=True)
    def memoria(self):
        try:
            for ln in open('/proc/meminfo'):
                if ln.startswith('MemTotal:'):
                    return float(int(ln.split()[1]) * 1024)
        except OSError:
            pass
        return 0.0

    @Property(int, constant=True)
    def corrente(self):
        """1 ligado à corrente · 0 só a bateria · -1 sem bateria (computador de secretária)."""
        base = '/sys/class/power_supply'
        bateria = ac = False
        try:
            for n in os.listdir(base):
                tipo = open(os.path.join(base, n, 'type')).read().strip()
                if tipo == 'Battery':
                    bateria = True
                elif tipo == 'Mains' and open(os.path.join(base, n, 'online')).read().strip() == '1':
                    ac = True
        except OSError:
            pass
        return -1 if not bateria else (1 if ac else 0)

    @Property(float, constant=True)
    def minimoLinux(self):
        """O espaço que o CarinaeOS precisa (o mesmo cálculo do ajudante: a imagem × 3 + 4 GiB)."""
        img = os.environ.get('CARINAEOS_INSTALADOR_IMAGEM') or '/run/live/medium/live/filesystem.squashfs'
        try:
            return float(os.path.getsize(img) * 3 + 4 * 1024 ** 3)
        except OSError:
            return 20e9


def main():
    os.environ.setdefault('QT_QUICK_CONTROLS_STYLE', 'Basic')
    app = QGuiApplication(sys.argv)
    app.setApplicationDisplayName('CarinaeOS')
    app.setDesktopFileName('carinaeos-instalador')
    app.setWindowIcon(QIcon.fromTheme('carinaeos'))
    for f in ('/usr/share/fonts/opentype/inter/Inter-Regular.otf',):
        if os.path.isfile(f):
            QFontDatabase.addApplicationFont(f)
    i = Instalador()
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty('inst', i)
    motor.rootContext().setContextProperty('marca', QUrl.fromLocalFile(
        os.environ.get('CARINAEOS_MARCA') or '/usr/share/carinaeos/marca').toString())
    # o fundo: o papel de parede principal do CarinaeOS (o Lago), como na área de trabalho
    papel = os.environ.get('CARINAEOS_INSTALADOR_PAPEL') or caminho('/usr/share/wallpapers/CarinaeOS-Lago/contents/images/2560x1440.jpg')
    motor.rootContext().setContextProperty('papel', QUrl.fromLocalFile(papel).toString() if os.path.isfile(papel) else '')
    motor.rootContext().setContextProperty('ecraInteiro', os.environ.get('CARINAEOS_INSTALADOR_JANELA') != '1')
    motor.load(os.path.join(AQUI, 'Main.qml'))
    if not motor.rootObjects():
        return 1
    QTimer.singleShot(0, i.listarDiscos)
    r = app.exec()
    del motor          # o ecrã sai antes do «inst» (senão o QML queixa-se de «inst» nulo ao fechar)
    return r


if __name__ == '__main__':
    sys.exit(main())
