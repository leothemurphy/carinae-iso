#!/usr/bin/python3
"""CarinaeOS - Restaurar uma cópia: volta a pôr um computador como estava num ponto de restauro guardado
(Atualizações › Pontos de restauro › Guardar cópia…). Feito para a sessão ao vivo (ISO).
O trabalho é do /usr/lib/carinaeos/restaurar (como root, pelo pkexec)."""
import json
import os
import re
import shlex
import sys
import tempfile
import urllib.parse

from PySide6.QtCore import Property, QObject, QProcess, Signal, Slot
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

AQUI = os.path.dirname(os.path.abspath(__file__))
FERRAMENTA = os.environ.get('CARINAEOS_RESTAURAR') or '/usr/lib/carinaeos/restaurar'


def progresso_de(passo):
    """A barra (0 a 1) a partir do passo do /usr/lib/carinaeos/restaurar; -1 = a trabalhar, sem saber quanto falta."""
    m = re.search(r'(\d+)%', passo)
    if 'restaurar o sistema' in passo:
        return 0.03 + 0.87 * (int(m.group(1)) / 100.0) if m else 0.03
    for chave, v in (('preparar o disco', 0.01), ('ajustar o arranque', 0.92), ('initramfs', 0.95), ('GRUB', 0.98)):
        if chave in passo:
            return v
    return -1.0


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
        self._progresso, self._ocupado = -1.0, False

    def _correr(self, args, entrada, fim, fluxo=None):
        """fluxo: as partes de uma cópia escolhida à mão; são lidas por este utilizador (que chega aos
        discos na rede) e passadas ao restaurar pela entrada, a seguir às linhas da senha."""
        self._erro = ''
        self._ocupado, self._progresso = True, -1.0
        self.mudou.emit()
        p = QProcess(self)
        cmd = [FERRAMENTA] + args
        if os.geteuid() != 0:
            cmd = ['pkexec'] + cmd
        if fluxo:
            import PySide6.QtCore as QC
            e = QC.QProcessEnvironment.systemEnvironment()
            e.insert('CARINAEOS_LINHAS', entrada or '')
            p.setProcessEnvironment(e)
            cmd = ['bash', '-c', '{ printf "%s" "$CARINAEOS_LINHAS"; cat ' + ' '.join(shlex.quote(x) for x in fluxo)
                   + '; } | ' + ' '.join(shlex.quote(x) for x in cmd)]
            entrada = None
        linhas = []

        def ler():
            for ln in bytes(p.readAllStandardOutput()).decode('utf-8', 'replace').splitlines():
                if ln.startswith('@passo '):
                    self._passo = ln[7:]
                    self._progresso = progresso_de(self._passo)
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
        def acabou(codigo, _e):
            ler()
            self._ocupado = False
            if codigo == 0 and not self._erro and self._estado == 'aplicar':
                self._progresso = 1.0
            fim(codigo == 0 and not self._erro, linhas)
            self.mudou.emit()
        p.finished.connect(acabou)
        p.start(cmd[0], cmd[1:])
        if entrada is not None:
            p.write(entrada.encode('utf-8'))
            p.closeWriteChannel()
        self._proc = p

    # ---- o que a janela mostra ------------------------------------------------------------------------
    @Property(str, notify=mudou)
    def estado(self):
        return self._estado

    @Property(float, notify=mudou)
    def progresso(self):
        return self._progresso

    @Property(bool, notify=mudou)
    def ocupado(self):
        return self._ocupado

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

    @Slot()
    def escolherFicheiro(self):
        """Abre o Documentos para indicar onde está a cópia (um disco, uma pen ou um disco na rede)."""
        fd, resposta = tempfile.mkstemp(prefix='restaurar-', suffix='.json')
        os.close(fd)
        os.unlink(resposta)
        pedido = dict(modo='abrir', titulo='Onde está a cópia do CarinaeOS?', botao='Escolher', multiplos=False,
                      pastas=False, filtros=[['Cópias do CarinaeOS', [[0, '*.carinae'], [0, '*.carinae.000']]],
                                             ['Todos os ficheiros', [[0, '*']]]],
                      filtro=0, pasta='', nome='', ficheiros=[], resposta=resposta)
        p = QProcess(self)
        import PySide6.QtCore as QC
        e = QC.QProcessEnvironment.systemEnvironment()
        e.insert('CARINAEOS_ESCOLHER', json.dumps(pedido))
        p.setProcessEnvironment(e)

        def fim(*_):
            try:
                uris = json.load(open(resposta)).get('uris', [])
                os.unlink(resposta)
            except (OSError, ValueError):
                return
            if uris:
                self._usar_ficheiro(urllib.parse.unquote(uris[0][7:]) if uris[0].startswith('file://') else uris[0])
        p.finished.connect(fim)
        p.start(sys.executable, ['/usr/local/share/carinaeos/arquivos/arquivos.py'])
        self._escolha = p

    def _usar_ficheiro(self, caminho):
        base = caminho[:-4] if caminho.endswith('.000') else caminho
        if base.endswith('.json'):
            base = base[:-5]
        if base.endswith('.sha256'):
            base = base[:-7]
        try:
            d = json.load(open(base + '.json'))
        except (OSError, ValueError):
            self._erro = 'Ao lado da cópia tem de estar o ficheiro %s.json (é feito junto com ela).' % os.path.basename(base)
            self.mudou.emit()
            return
        partes = [base] if os.path.isfile(base) else sorted(
            os.path.join(os.path.dirname(base), n) for n in os.listdir(os.path.dirname(base) or '.')
            if n.startswith(os.path.basename(base) + '.') and n[len(os.path.basename(base)) + 1:].isdigit())
        if not partes:
            self._erro = 'Não encontrei a cópia ao lado de %s.json.' % os.path.basename(base)
            self.mudou.emit()
            return
        d.update(copia=base, partes=partes, dispositivo=os.path.dirname(base),
                 tamanho_copia=sum(os.path.getsize(x) for x in partes))
        d['tamanhoTexto'] = legivel(d['tamanho_copia'])
        d['sistemaTexto'] = legivel(d.get('sistema_bytes', 0))
        pt = d.get('ponto', '')
        d['data'] = ('%s/%s/%s às %s:%s' % (pt[8:10], pt[5:7], pt[0:4], pt[11:13], pt[14:16])) if len(pt) >= 16 else pt
        self._copia = d
        self._estado, self._erro = 'senha', ''
        self.mudou.emit()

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
        c = self._copia
        if c.get('partes'):
            self._correr(['senha', '-', c.get('compressao', 'zstd')], senha + '\n', fim, c['partes'])
        else:
            self._correr(['senha', c['copia']], senha + '\n', fim)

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
        c = self._copia
        if c.get('partes'):
            total = c.get('sistema_bytes', 0) + sum(x.get('bytes', 0) for x in c.get('pessoais', []))
            self._correr(['restaurar', '-', disco, c.get('compressao', 'zstd'), str(total)],
                         self._senha + '\nAPAGAR DISCO\n', fim, c['partes'])
        else:
            self._correr(['restaurar', c['copia'], disco], self._senha + '\nAPAGAR DISCO\n', fim)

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
