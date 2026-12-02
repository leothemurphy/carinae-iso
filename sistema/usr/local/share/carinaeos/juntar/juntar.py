#!/usr/bin/python3
"""CarinaeOS - Juntar discos (a janela). O trabalho é do /usr/lib/carinaeos/juntar (MergerFS)."""
import json
import os
import subprocess
import sys

from PySide6.QtCore import Property, QObject, QProcess, QUrl, Signal, Slot
from PySide6.QtGui import QDesktopServices, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
MOTOR = os.environ.get('CARINAEOS_JUNTAR') or '/usr/lib/carinaeos/juntar'
VER = '/usr/lib/carinaeos/juntar-ver'


def legivel(n):
    n = float(n or 0)
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if n < 1024 or u == 'TB':
            return ('%.0f %s' if u in ('B', 'KB') else '%.1f %s') % (n, u)
        n /= 1024


class Juntar(QObject):
    mudou = Signal()

    def __init__(self):
        super().__init__()
        self._parts, self._juntos, self._discos = [], [], []
        self._passo, self._erro, self._ocupado = '', '', False

    def _ler(self, acao):
        """O que o motor diz; se ele falhar, o erro aparece na janela (em vez de uma lista vazia).
        A lista lê-se pela ajuda de administrador (só leitura, sem senha): assim vê-se dentro de todas
        as partições e as que têm sistemas nem chegam a aparecer."""
        if acao == 'listar' and not os.environ.get('CARINAEOS_JUNTAR') and os.path.exists(VER):
            try:
                r = subprocess.run(['pkexec', VER], capture_output=True, text=True, timeout=120)
                if r.returncode == 0:
                    return json.loads(r.stdout or '[]')
            except (subprocess.SubprocessError, OSError, ValueError):
                pass
        try:
            r = subprocess.run([sys.executable, MOTOR, acao], capture_output=True, text=True, timeout=60)
        except (subprocess.SubprocessError, OSError) as e:
            self._erro = 'Não consegui ler os discos: %s' % e
            return []
        try:
            return json.loads(r.stdout or '[]')
        except ValueError:
            ultima = (r.stderr.strip().splitlines() or ['sem resposta'])[-1]
            self._erro = 'Não consegui ler os discos: %s' % ultima
            return []

    @Slot()
    def atualizar(self):
        self._erro = ''
        self._recarregar()

    def _recarregar(self):
        todas = self._ler('listar')
        for p in todas:
            p['tamanho'] = legivel(p['bytes'])
            p['uso'] = (1 - p['livre'] / p['bytes']) if p.get('livre', -1) >= 0 and p.get('bytes') else -1
            p['livreTexto'] = legivel(p['livre']) + ' livres' if p.get('livre', -1) >= 0 else ''
            if p.get('junto'):
                p['tipo'], p['estado'] = 'junto', 'No disco junto «%s»' % p['junto']
            elif p.get('pode') and not p.get('verificar'):
                p['tipo'], p['estado'] = 'livre', 'Pode juntar-se'
            else:
                p['tipo'], p['estado'] = 'fora', (p.get('motivo') or 'Não deu para ver o que tem') + ' — fica de fora'
        # só aparecem para escolher as partições que se podem mesmo juntar (as outras ficam de fora, sem avisos)
        self._parts = [p for p in todas if p['tipo'] == 'livre']
        # os discos físicos, como no "Discos": cada um com as suas partições e o espaço que sobra
        discos, ordem = {}, []
        for p in todas:
            k = p.get('disco_dev') or p['disco']
            if k not in discos:
                ordem.append(k)
                discos[k] = dict(dev=k, modelo=p.get('disco') or os.path.basename(k), bytes=p.get('disco_bytes') or 0,
                                 externo=p.get('externo'), partes=[])
            discos[k]['partes'].append(p)
        self._discos = []
        for k in ordem:
            d = discos[k]
            ocupado = sum(p['bytes'] for p in d['partes'])
            d['bytes'] = max(d['bytes'], ocupado)
            d['sobra'] = d['bytes'] - ocupado
            d['tamanho'] = legivel(d['bytes'])
            d['sobraTexto'] = legivel(d['sobra'])
            self._discos.append(d)
        juntos = self._ler('estado')
        for j in juntos:
            j['tamanho'] = legivel(j.get('bytes', 0))
            j['livreTexto'] = legivel(j.get('livre', 0))
            j['uso'] = (1 - j['livre'] / j['bytes']) if j.get('montado') and j.get('bytes') else -1
            for p in j.get('particoes', []):
                p['nome'] = os.path.basename(p['dispositivo'])
                p['tamanho'] = legivel(p.get('bytes', 0))
                p['uso'] = (1 - p['livre'] / p['bytes']) if p.get('ligada') and p.get('bytes') and 'livre' in p else -1
                p['livreTexto'] = legivel(p['livre']) + ' livres' if p.get('ligada') and 'livre' in p else 'não está ligada'
            j['pastas'] = [p.get('pasta') or p.get('etiqueta') or p['nome'] for p in j.get('particoes', [])]
            j['lista'] = ', '.join((p.get('etiqueta') or p['nome']) for p in j.get('particoes', []))
        self._juntos = juntos
        self.mudou.emit()

    def _correr(self, args, fim):
        self._erro, self._ocupado = '', True
        self.mudou.emit()
        p = QProcess(self)

        def ler():
            for ln in bytes(p.readAllStandardOutput()).decode('utf-8', 'replace').splitlines():
                if ln.startswith('@passo '):
                    self._passo = ln[7:]
                    self.mudou.emit()

        def acabou(codigo, _e):
            ler()
            err = bytes(p.readAllStandardError()).decode('utf-8', 'replace').strip()
            if codigo != 0:
                linha = [x for x in err.splitlines() if x.startswith('@erro ')]
                self._erro = linha[-1][6:] if linha else (err.splitlines()[-1] if err else 'Não foi possível (cancelado?).')
            self._ocupado, self._passo = False, ''
            self._recarregar()            # (sem apagar o erro: tem de ficar à vista)
            fim(codigo == 0)
        p.readyReadStandardOutput.connect(ler)
        p.finished.connect(acabou)
        p.start('pkexec', [MOTOR] + args)
        self._proc = p

    partes = Property('QVariantList', lambda s: s._parts, notify=mudou)
    juntos = Property('QVariantList', lambda s: s._juntos, notify=mudou)
    discos = Property('QVariantList', lambda s: s._discos, notify=mudou)
    passo = Property(str, lambda s: s._passo, notify=mudou)
    erro = Property(str, lambda s: s._erro, notify=mudou)
    ocupado = Property(bool, lambda s: s._ocupado, notify=mudou)
    feito = Signal(str)

    @Slot(str, 'QVariantList')
    def criar(self, nome, nomes):
        self._correr(['criar', nome] + [str(n) for n in nomes], lambda ok: ok and self.feito.emit('criado'))

    @Slot(str)
    def desfazer(self, nome):
        self._correr(['desfazer', nome], lambda ok: ok and self.feito.emit('desfeito'))

    @Slot(str)
    def abrir(self, ponto):
        subprocess.Popen(['carinaeos-arquivos', ponto], start_new_session=True)


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationDisplayName('Juntar discos')
    app.setDesktopFileName('carinaeos-juntar')
    app.setWindowIcon(QIcon.fromTheme('drive-multidisk'))
    j = Juntar()
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty('juntar', j)
    motor.load(os.path.join(AQUI, 'Main.qml'))
    if not motor.rootObjects():
        return 1
    j.atualizar()
    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
