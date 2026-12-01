#!/usr/bin/python3
"""CarinaeOS - Restaurar uma cópia: volta a pôr um computador como estava num ponto de restauro guardado
(Atualizações › Pontos de restauro › Guardar cópia…). Feito para a sessão ao vivo (ISO).
O trabalho é do /usr/lib/carinaeos/restaurar (como root, pelo pkexec)."""
import json
import os
import sys

from PySide6.QtCore import Property, QObject, QProcess, Signal, Slot
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
FERRAMENTA = os.environ.get('CARINAEOS_RESTAURAR') or '/usr/lib/carinaeos/restaurar'


def legivel(n):
    n = float(n or 0)
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if n < 1024 or u == 'TB':
            return ('%.0f %s' if u in ('B', 'KB') else '%.1f %s') % (n, u)
        n /= 1024


class Restaurar(QObject):
    mudou = Signal()

    def __init__(self):
        super().__init__()
        self._copias, self._discos = [], []
        self._passo, self._erro, self._estado = '', '', 'procurar'   # procurar|escolher|senha|disco|aplicar|feito
        self._proc = None
        self._copia = None

    def _correr(self, args, entrada, fim):
        self._erro = ''
        p = QProcess(self)
        cmd = [FERRAMENTA] + args
        if os.geteuid() != 0:
            cmd = ['pkexec'] + cmd
        linhas = []

        def ler():
            for ln in bytes(p.readAllStandardOutput()).decode('utf-8', 'replace').splitlines():
                if ln.startswith('@passo '):
                    self._passo = ln[7:]
                    self.mudou.emit()
                elif ln.startswith('@erro '):
                    self._erro = ln[6:]
                elif ln.startswith('@json '):
                    try:
                        linhas.append(json.loads(ln[6:]))
                    except ValueError:
                        pass
                elif ln.startswith('@feito'):
                    pass

        p.readyReadStandardOutput.connect(ler)
        p.finished.connect(lambda codigo, _e: (ler(), fim(codigo == 0 and not self._erro, linhas), self.mudou.emit()))
        p.start(cmd[0], cmd[1:])
        if entrada is not None:
            p.write(entrada.encode('utf-8'))
            p.closeWriteChannel()
        self._proc = p

    # ---- o que a janela mostra ------------------------------------------------------------------------
    @Property(str, notify=mudou)
    def estado(self):
        return self._estado

    @Property(str, notify=mudou)
    def passo(self):
        return self._passo

    @Property(str, notify=mudou)
    def erro(self):
        return self._erro

    @Property('QVariantList', notify=mudou)
    def copias(self):
        return self._copias

    @Property('QVariantList', notify=mudou)
    def discos(self):
        return self._discos

    @Property('QVariantMap', notify=mudou)
    def copia(self):
        return self._copia or {}

    # ---- os passos -----------------------------------------------------------------------------------
    @Slot()
    def procurar(self):
        self._estado, self._passo, self._copias = 'procurar', 'A procurar cópias nos discos e pens…', []
        self.mudou.emit()

        def fim(ok, linhas):
            for d in linhas:
                d['tamanhoTexto'] = legivel(d.get('tamanho_copia', 0))
                d['sistemaTexto'] = legivel(d.get('sistema_bytes', 0))
                p = d.get('ponto', '')
                d['data'] = ('%s/%s/%s às %s:%s' % (p[8:10], p[5:7], p[0:4], p[11:13], p[14:16])) if len(p) >= 16 else p
            self._copias = sorted(linhas, key=lambda d: d.get('ponto', ''), reverse=True)
            self._estado = 'escolher'
        self._correr(['procurar'], None, fim)

    @Slot(int)
    def escolher(self, i):
        self._copia = self._copias[i]
        self._estado, self._erro = 'senha', ''
        self.mudou.emit()

    @Slot(str)
    def confirmarSenha(self, senha):
        self._senha = senha
        self._passo = 'A confirmar a senha…'
        self.mudou.emit()

        def fim(ok, _l):
            if ok:
                self._estado = 'disco'
                self._listar_discos()
        self._correr(['senha', self._copia['copia']], senha + '\n', fim)

    def _listar_discos(self):
        def fim(ok, linhas):
            for d in linhas:
                d['tamanhoTexto'] = legivel(d.get('bytes', 0))
                d['tipo'] = 'Pen ou disco externo' if d.get('removivel') or d.get('ligacao') == 'usb' else 'Disco interno'
                d['cabe'] = d.get('bytes', 0) > self._copia.get('sistema_bytes', 0) * 1.2 + 2 * 1024 ** 3
            self._discos = linhas
        self._correr(['discos'], None, fim)

    @Slot(str)
    def restaurarEm(self, disco):
        self._estado, self._passo = 'aplicar', 'A começar…'
        self.mudou.emit()

        def fim(ok, _l):
            self._estado = 'feito' if ok else 'disco'
            self._senha = '' if ok else self._senha
        self._correr(['restaurar', self._copia['copia'], disco], self._senha + '\nAPAGAR DISCO\n', fim)

    @Slot()
    def voltar(self):
        self._erro = ''
        self._estado = {'senha': 'escolher', 'disco': 'senha'}.get(self._estado, 'escolher')
        self.mudou.emit()

    @Slot()
    def reiniciar(self):
        QProcess.startDetached('systemctl', ['reboot'])


def main():
    app = QGuiApplication(sys.argv)
    app.setApplicationDisplayName('Restaurar uma cópia')
    app.setDesktopFileName('carinaeos-restaurar')
    app.setWindowIcon(QIcon.fromTheme('carinaeos'))
    r = Restaurar()
    motor = QQmlApplicationEngine()
    motor.rootContext().setContextProperty('restaurar', r)
    motor.load(os.path.join(AQUI, 'Main.qml'))
    if not motor.rootObjects():
        return 1
    r.procurar()
    return app.exec()


if __name__ == '__main__':
    sys.exit(main())
