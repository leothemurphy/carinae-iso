#!/usr/bin/python3
"""CarinaeOS — o instalador (a janela, em ecrã inteiro). O trabalho nos discos é do /usr/lib/carinaeos/instalador
(como root, pelo pkexec; na sessão ao vivo não pede senha). Só existe na ISO."""
import json
import os
import re
import sys
import unicodedata
import zoneinfo
from datetime import datetime

from PySide6.QtCore import Property, QObject, QProcess, QTimer, Signal, Slot
from PySide6.QtGui import QFontDatabase, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
FERRAMENTA = os.environ.get('CARINAEOS_INSTALADOR') or '/usr/lib/carinaeos/instalador'

# idioma: (código, nome, teclado por omissão, variante, fuso por omissão)
IDIOMAS = [
    ('pt_PT.UTF-8', 'Português (Portugal)', 'pt', '', 'Europe/Lisbon'),
    ('pt_BR.UTF-8', 'Português (Brasil)', 'br', '', 'America/Sao_Paulo'),
    ('en_US.UTF-8', 'English (United States)', 'us', '', 'America/New_York'),
    ('en_GB.UTF-8', 'English (United Kingdom)', 'gb', '', 'Europe/London'),
    ('es_ES.UTF-8', 'Español', 'es', '', 'Europe/Madrid'),
    ('fr_FR.UTF-8', 'Français', 'fr', '', 'Europe/Paris'),
    ('de_DE.UTF-8', 'Deutsch', 'de', '', 'Europe/Berlin'),
    ('it_IT.UTF-8', 'Italiano', 'it', '', 'Europe/Rome'),
]
TECLADOS = [
    ('pt', '', 'Português'),
    ('br', '', 'Português do Brasil (ABNT2)'),
    ('us', '', 'Inglês (EUA)'),
    ('us', 'intl', 'Inglês (EUA, internacional, com acentos)'),
    ('gb', '', 'Inglês (Reino Unido)'),
    ('es', '', 'Espanhol'),
    ('fr', '', 'Francês'),
    ('de', '', 'Alemão'),
    ('it', '', 'Italiano'),
    ('ch', '', 'Suíço'),
    ('be', '', 'Belga'),
]
CONTINENTES = {'Europe': 'Europa', 'America': 'América', 'Africa': 'África', 'Asia': 'Ásia',
               'Atlantic': 'Atlântico', 'Australia': 'Austrália', 'Pacific': 'Pacífico', 'Indian': 'Índico'}


# as cidades com nome português (o resto fica como no fuso)
NOMES_PT = {'Lisbon': 'Lisboa', 'Azores': 'Açores', 'Madeira': 'Madeira', 'Sao Paulo': 'São Paulo', 'Luanda': 'Luanda',
            'Maputo': 'Maputo', 'Bissau': 'Bissau', 'Cape Verde': 'Cabo Verde', 'Sao Tome': 'São Tomé', 'Dili': 'Díli',
            'Macau': 'Macau', 'London': 'Londres', 'Paris': 'Paris', 'Madrid': 'Madrid', 'Berlin': 'Berlim',
            'Rome': 'Roma', 'Brussels': 'Bruxelas', 'Zurich': 'Zurique', 'Geneva': 'Genebra', 'Amsterdam': 'Amesterdão',
            'Luxembourg': 'Luxemburgo', 'Dublin': 'Dublim', 'Athens': 'Atenas', 'Warsaw': 'Varsóvia', 'Vienna': 'Viena',
            'Prague': 'Praga', 'Copenhagen': 'Copenhaga', 'Stockholm': 'Estocolmo', 'Moscow': 'Moscovo',
            'New York': 'Nova Iorque', 'Rio Branco': 'Rio Branco', 'Fortaleza': 'Fortaleza', 'Recife': 'Recife',
            'Bahia': 'Baía (Salvador)', 'Belem': 'Belém', 'Manaus': 'Manaus', 'Cuiaba': 'Cuiabá', 'Noronha': 'Fernando de Noronha',
            'Sao Paulo ': 'São Paulo', 'Mexico City': 'Cidade do México', 'Tokyo': 'Tóquio', 'Shanghai': 'Xangai',
            'Johannesburg': 'Joanesburgo', 'Cairo': 'Cairo', 'Canary': 'Canárias'}


def legivel(n):
    n = float(n or 0)
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if n < 1000 or u == 'TB':
            return ('%.0f %s' if u in ('B', 'KB', 'MB') else '%.0f %s' if n >= 100 else '%.1f %s') % (n, u)
        n /= 1000


def sem_acentos(s):
    return ''.join(c for c in unicodedata.normalize('NFKD', s) if not unicodedata.combining(c))


def fusos():
    r = []
    for z in sorted(zoneinfo.available_timezones()):
        parte = z.split('/')
        if len(parte) < 2 or parte[0] not in CONTINENTES:
            continue
        cidade = parte[-1].replace('_', ' ')
        cidade = NOMES_PT.get(cidade, cidade)
        try:
            dt = datetime.now(zoneinfo.ZoneInfo(z))
        except Exception:
            continue
        off = dt.utcoffset().total_seconds() / 3600
        r.append(dict(id=z, cidade=cidade, regiao=CONTINENTES[parte[0]] + (' · ' + parte[1].replace('_', ' ') if len(parte) > 2 else ''),
                      continente=parte[0], utc='UTC%+g' % off if off else 'UTC',
                      procura=sem_acentos((cidade + ' ' + z.replace('_', ' ')).lower())))
    return r


class Instalador(QObject):
    mudou = Signal()

    def __init__(self):
        super().__init__()
        self._discos, self._passo, self._erro = [], '', ''
        self._progresso, self._ocupado, self._feito, self._resultado = -1.0, False, False, {}
        self._windows = {}
        self._fusos = fusos()
        self._proc = None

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
                self._erro = 'Algo correu mal (código %d). O registo está em /var/log/carinaeos-instalador.log.' % codigo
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
                d['titulo'] = d.get('modelo') or ('Disco ' + d['nome'])
                d['tipo'] = 'Pen ou disco externo' if d.get('removivel') or d.get('ligacao') == 'usb' else 'Disco interno'
                for p in d.get('particoes', []):
                    p['tamanhoTexto'] = legivel(p.get('bytes'))
                    p['descricao'] = ('Windows' if p.get('windows') is True else
                                      'Windows cifrado (BitLocker)' if p.get('windows') == 'cifrado' else
                                      'Partição EFI' if p.get('esp') else (p.get('fs') or 'sem formato')) + \
                                     ((' · «%s»' % p['rotulo']) if p.get('rotulo') else '')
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
        self._feito, self._progresso, self._passo = False, 0.0, 'A começar…'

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
    @Slot(str, result=str)
    def utilizadorDe(self, nome):
        p = sem_acentos(nome.strip().split(' ')[0] if nome.strip() else '').lower()
        p = re.sub(r'[^a-z0-9_-]', '', p)
        return p if p and p[0].isalpha() else ('u' + p if p else '')

    @Slot(str, result=str)
    def procuraDe(self, texto):
        return sem_acentos(texto.lower().strip())

    @Slot(str, result=str)
    def horaEm(self, fuso):
        try:
            return datetime.now(zoneinfo.ZoneInfo(fuso)).strftime('%H:%M')
        except Exception:
            return ''

    @Slot(float, result=str)
    def legivel(self, n):
        return legivel(n)

    # ---- propriedades -------------------------------------------------------------------------------------------
    @Property('QVariantList', constant=True)
    def idiomas(self):
        return [dict(id=a, nome=b, teclado=c, variante=d, fuso=e) for a, b, c, d, e in IDIOMAS]

    @Property('QVariantList', constant=True)
    def teclados(self):
        return [dict(id=a, variante=b, nome=c) for a, b, c in TECLADOS]

    @Property('QVariantList', constant=True)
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

    @Property(float, constant=True)
    def minimoLinux(self):
        """O espaço que o CarinaeOS precisa (o mesmo cálculo do ajudante: a imagem × 3 + 4 GiB)."""
        img = os.environ.get('CARINAEOS_INSTALADOR_IMAGEM') or '/run/live/medium/live/filesystem.squashfs'
        try:
            return float(os.path.getsize(img) * 3 + 4 * 1024 ** 3)
        except OSError:
            return 20e9

    @Property(bool, constant=True)
    def uefi(self):
        return os.path.isdir('/sys/firmware/efi')


def main():
    os.environ.setdefault('QT_QUICK_CONTROLS_STYLE', 'Basic')
    app = QGuiApplication(sys.argv)
    app.setApplicationDisplayName('Instalar o CarinaeOS')
    app.setDesktopFileName('carinaeos-instalador')
    app.setWindowIcon(QIcon.fromTheme('carinaeos'))
    for f in ('/usr/share/fonts/opentype/inter/Inter-Regular.otf',):
        if os.path.isfile(f):
            QFontDatabase.addApplicationFont(f)
    i = Instalador()
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty('inst', i)
    motor.rootContext().setContextProperty('marca', 'file://' + (os.environ.get('CARINAEOS_MARCA') or '/usr/share/carinaeos/marca'))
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
