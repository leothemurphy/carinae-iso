# CarinaeOS — Documentos › «Entregar por QR»: dar ficheiros a qualquer telemóvel da mesma rede, sem nuvem e sem app.
# Botão direito num ficheiro (ou em vários; pastas não) › Entregar por QR. Aparece um código QR; a câmara do
# telemóvel abre uma página com os ficheiros (fotos e vídeos vêem-se lá mesmo) e um botão para descarregar.
# - o endereço leva um segredo de 128 bits e só serve os ficheiros escolhidos;
# - só respondemos a endereços da rede de casa (a firewall também só deixa entrar esses, na porta 8767);
# - o link morre: 60 s depois de tudo descarregado, ao fim de 15 minutos, ou ao fechar a janela.
# SPDX-License-Identifier: GPL-2.0-or-later
import html
import ipaddress
import mimetypes
import os
import secrets
import socket
import subprocess
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from PySide6.QtCore import Property, QObject, QTimer, Signal, Slot

PORTA = int(os.environ.get('CARINAEOS_ENTREGAR_PORTA', '8767'))
VIDA = 15 * 60          # segundos que um link dura, no máximo
DEPOIS = 60             # segundos que fica vivo depois de tudo entregue
BLOCO = 256 * 1024
TIPOS = {'.apk': 'application/vnd.android.package-archive', '.heic': 'image/heic', '.heif': 'image/heif',
         '.mkv': 'video/x-matroska', '.webm': 'video/webm', '.mp4': 'video/mp4', '.mov': 'video/quicktime'}


def tipo_de(caminho):
    ext = os.path.splitext(caminho)[1].lower()
    return TIPOS.get(ext) or mimetypes.guess_type(caminho)[0] or 'application/octet-stream'


def tamanho_legivel(n):
    for u in ('B', 'KB', 'MB', 'GB'):
        if n < 1024 or u == 'GB':
            return ('%d %s' % (n, u)) if u == 'B' else ('%.1f %s' % (n, u)).replace('.', ',')
        n /= 1024.0
    return ''


def ip_de_casa():
    """O endereço deste PC na rede de casa (o que o telemóvel consegue alcançar), ou ''."""
    candidatos = []
    try:     # o caminho da rota por omissão (não envia nada)
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(('192.0.2.1', 9))
        candidatos.append(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    try:
        candidatos += subprocess.run(['hostname', '-I'], capture_output=True, text=True, timeout=3).stdout.split()
    except (OSError, subprocess.SubprocessError):
        pass
    for c in candidatos:
        try:
            ip = ipaddress.ip_address(c)
        except ValueError:
            continue
        if ip.version == 4 and ip.is_private and not ip.is_loopback and not c.startswith(('172.17.', '192.168.122.')):
            return c
    return ''


def de_casa(endereco):
    try:
        ip = ipaddress.ip_address(endereco.split('%')[0])
    except ValueError:
        return False
    if ip.version == 6 and ip.ipv4_mapped:
        ip = ip.ipv4_mapped
    return (ip.is_private or ip.is_link_local) and not ip.is_loopback


def matriz_qr(texto):
    """A matriz do código QR (lista de linhas '0'/'1'), com a biblioteca que houver; [] se não houver nenhuma."""
    try:
        import qrcode
        q = qrcode.QRCode(border=0, error_correction=qrcode.constants.ERROR_CORRECT_M)
        q.add_data(texto)
        q.make(fit=True)
        return [''.join('1' if c else '0' for c in linha) for linha in q.get_matrix()]
    except ImportError:
        pass
    try:
        import segno
        return [''.join('1' if c else '0' for c in linha) for linha in segno.make(texto, error='m', boost_error=False).matrix]
    except ImportError:
        return []


PAGINA = '''<!doctype html><html lang="pt"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Do CarinaeOS</title>
<style>
body{margin:0;background:#16141c;color:#f2f0f6;font:16px system-ui,-apple-system,Roboto,sans-serif}
header{padding:22px 18px 8px}h1{font-size:20px;margin:0}p.de{color:#a9a3b8;margin:4px 0 0;font-size:14px}
.f{margin:12px;padding:14px;border-radius:16px;background:#221f2b;border:1px solid #34303f}
.n{font-weight:600;word-break:break-word}.t{color:#a9a3b8;font-size:13px;margin-top:2px}
img,video{display:block;width:100%%;max-height:60vh;object-fit:contain;border-radius:10px;margin-top:10px;background:#000}
a.b{display:block;text-align:center;margin-top:12px;padding:14px;border-radius:12px;background:#9b7bff;color:#fff;
text-decoration:none;font-weight:600}footer{color:#77708a;font-size:12px;text-align:center;padding:18px}
</style></head><body><header><h1>%(titulo)s</h1><p class="de">Enviado de %(pc)s pelo Documentos do CarinaeOS</p></header>
%(itens)s<footer>Este endereço deixa de funcionar daqui a pouco.</footer></body></html>'''


class Entrega(QObject):
    mudou = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._lock = threading.Lock()
        self._servidor = None
        self._fio = None
        self._token = ''
        self._ficheiros = []        # [{caminho, nome, tamanho, enviado, entregue}]
        self._url = ''
        self._qr = []
        self._erro = ''
        self._inicio = 0.0
        self._fim_em = 0.0          # quando o link morre
        self._vistos = 0            # pedidos da página (o telemóvel abriu o link)
        self._estado_ant = None
        self._relogio = QTimer(self)
        self._relogio.setInterval(300)
        self._relogio.timeout.connect(self._tique)

    # ---- o que a janela mostra -------------------------------------------------------------------------
    @Property(bool, notify=mudou)
    def ativo(self):
        return self._servidor is not None

    @Property(str, notify=mudou)
    def url(self):
        return self._url

    @Property('QVariantList', notify=mudou)
    def qr(self):
        return self._qr

    @Property(str, notify=mudou)
    def erro(self):
        return self._erro

    @Property('QVariantList', notify=mudou)
    def ficheiros(self):
        with self._lock:
            return [dict(nome=f['nome'], tamanho=tamanho_legivel(f['tamanho']), entregue=f['entregue'],
                         progresso=(f['enviado'] / f['tamanho']) if f['tamanho'] else (1.0 if f['entregue'] else 0.0))
                    for f in self._ficheiros]

    @Property(str, notify=mudou)
    def estado(self):
        with self._lock:
            if self._erro:
                return self._erro
            if not self._servidor:
                return 'O link já não funciona.' if self._ficheiros else ''
            n = len(self._ficheiros)
            feitos = sum(1 for f in self._ficheiros if f['entregue'])
            a_enviar = [f for f in self._ficheiros if 0 < f['enviado'] < f['tamanho'] and not f['entregue']]
            if feitos == n:
                return 'Entregue ✓' if n == 1 else 'Todos entregues ✓ (%d)' % n
            if a_enviar:
                f = a_enviar[0]
                return 'A enviar %s… %d %%' % (f['nome'], int(100 * f['enviado'] / max(1, f['tamanho'])))
            if feitos:
                return '%d de %d entregues' % (feitos, n)
            if self._vistos:
                return 'O telemóvel abriu a página'
            return 'Aponte a câmara do telemóvel para o código'

    @Property(int, notify=mudou)
    def restante(self):
        return max(0, int(self._fim_em - time.time())) if self._servidor else 0

    # ---- começar e parar ---------------------------------------------------------------------------
    @Slot('QVariantList')
    def entregar(self, caminhos):
        self.parar()
        ficheiros = []
        for c in caminhos or []:
            c = str(c)
            if c.startswith('file://'):
                c = urllib.parse.unquote(c[7:])
            if os.path.isfile(c) and os.access(c, os.R_OK):          # pastas não
                ficheiros.append(dict(caminho=c, nome=os.path.basename(c), tamanho=os.path.getsize(c), enviado=0, entregue=False))
        self._erro = ''
        if not ficheiros:
            self._erro = 'Escolha um ou mais ficheiros (as pastas não se entregam).'
            self.mudou.emit()
            return
        ip = ip_de_casa()
        if not ip:
            self._erro = 'Este computador não está numa rede de casa (Wi-Fi ou cabo).'
            self.mudou.emit()
            return
        try:
            srv = ThreadingHTTPServer(('0.0.0.0', PORTA), self._fazer_tratador())
        except OSError as e:
            self._erro = 'Não consegui abrir a porta %d (%s).' % (PORTA, e.strerror or e)
            self.mudou.emit()
            return
        srv.daemon_threads = True
        with self._lock:
            self._ficheiros = ficheiros
            self._token = secrets.token_urlsafe(16)
            self._vistos = 0
        self._url = 'http://%s:%d/%s/' % (ip, PORTA, self._token)
        self._qr = matriz_qr(self._url)
        self._inicio = time.time()
        self._fim_em = self._inicio + VIDA
        self._servidor = srv
        self._fio = threading.Thread(target=srv.serve_forever, kwargs={'poll_interval': 0.3}, daemon=True)
        self._fio.start()
        self._relogio.start()
        self.mudou.emit()

    @Slot()
    def parar(self):
        srv, self._servidor = self._servidor, None
        self._relogio.stop()
        if srv:
            with self._lock:
                self._token = ''          # pedidos que ainda cheguem já não servem nada
            threading.Thread(target=lambda: (srv.shutdown(), srv.server_close()), daemon=True).start()
        self.mudou.emit()

    def _tique(self):
        agora = time.time()
        with self._lock:
            todos = bool(self._ficheiros) and all(f['entregue'] for f in self._ficheiros)
            estado = (tuple((f['enviado'], f['entregue']) for f in self._ficheiros), self._vistos, int(self._fim_em - agora))
        if todos and self._fim_em > agora + DEPOIS:
            self._fim_em = agora + DEPOIS
        if agora >= self._fim_em:
            self.parar()
            return
        if estado != self._estado_ant:
            self._estado_ant = estado
            self.mudou.emit()

    # ---- o servidor ------------------------------------------------------------------------------------
    def _fazer_tratador(self):
        dono = self

        class Tratador(BaseHTTPRequestHandler):
            server_version = 'CarinaeOS'
            sys_version = ''

            def log_message(self, *a):
                pass

            def _recusar(self, codigo, texto):
                corpo = texto.encode('utf-8')
                self.send_response(codigo)
                self.send_header('Content-Type', 'text/plain; charset=utf-8')
                self.send_header('Content-Length', str(len(corpo)))
                self.end_headers()
                if self.command != 'HEAD':
                    self.wfile.write(corpo)

            def do_HEAD(self):
                self.do_GET()

            def do_GET(self):
                if not de_casa(self.client_address[0]):
                    return self._recusar(403, 'Só para a rede de casa.')
                partes = urllib.parse.urlsplit(self.path).path.strip('/').split('/')
                with dono._lock:
                    token = dono._token
                if not token or not partes or not secrets.compare_digest(partes[0], token):
                    return self._recusar(410, 'Este endereço já não funciona. Peça outro código QR.')
                if len(partes) == 1:
                    return self._pagina()
                if len(partes) == 3 and partes[1] in ('f', 'v') and partes[2].isdigit():
                    return self._ficheiro(int(partes[2]), descarregar=partes[1] == 'f')
                return self._recusar(404, 'Não existe.')

            def _pagina(self):
                with dono._lock:
                    dono._vistos += 1
                    fs = list(enumerate(dono._ficheiros))
                itens = []
                for i, f in fs:
                    t = tipo_de(f['caminho'])
                    nome = html.escape(f['nome'])
                    ver = ''
                    if t.startswith('image/') and t not in ('image/heic', 'image/heif'):
                        ver = '<img src="v/%d" alt="" loading="lazy">' % i
                    elif t.startswith('video/'):
                        ver = '<video src="v/%d" controls playsinline preload="metadata"></video>' % i
                    itens.append('<div class="f"><div class="n">%s</div><div class="t">%s</div>%s'
                                 '<a class="b" href="f/%d" download="%s">Descarregar</a></div>'
                                 % (nome, tamanho_legivel(f['tamanho']), ver, i, nome))
                titulo = fs[0][1]['nome'] if len(fs) == 1 else '%d ficheiros' % len(fs)
                corpo = (PAGINA % dict(titulo=html.escape(titulo), pc=html.escape(socket.gethostname()),
                                       itens='\n'.join(itens))).encode('utf-8')
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(corpo)))
                self.send_header('Cache-Control', 'no-store')
                self.send_header('Referrer-Policy', 'no-referrer')
                self.end_headers()
                if self.command != 'HEAD':
                    self.wfile.write(corpo)

            def _ficheiro(self, i, descarregar):
                with dono._lock:
                    if i >= len(dono._ficheiros):
                        f = None
                    else:
                        f = dono._ficheiros[i]
                if not f:
                    return self._recusar(404, 'Não existe.')
                try:
                    h = open(f['caminho'], 'rb')
                except OSError:
                    return self._recusar(404, 'O ficheiro já não está no computador.')
                with h:
                    total = os.fstat(h.fileno()).st_size
                    ini, fim = 0, total - 1
                    parcial = False
                    m = (self.headers.get('Range') or '').strip()
                    if m.startswith('bytes=') and ',' not in m:
                        a, _, b = m[6:].partition('-')
                        try:
                            if a:
                                ini = int(a)
                                fim = min(int(b), total - 1) if b else total - 1
                            elif b:
                                ini = max(0, total - int(b))
                            parcial = True
                        except ValueError:
                            parcial = False
                        if parcial and (ini > fim or ini >= total):
                            self.send_response(416)
                            self.send_header('Content-Range', 'bytes */%d' % total)
                            self.end_headers()
                            return
                    self.send_response(206 if parcial else 200)
                    self.send_header('Content-Type', tipo_de(f['caminho']))
                    self.send_header('Accept-Ranges', 'bytes')
                    self.send_header('Content-Length', str(fim - ini + 1 if total else 0))
                    if parcial:
                        self.send_header('Content-Range', 'bytes %d-%d/%d' % (ini, fim, total))
                    nome = urllib.parse.quote(f['nome'])
                    self.send_header('Content-Disposition', ('attachment' if descarregar else 'inline')
                                     + "; filename*=UTF-8''" + nome)
                    self.send_header('Cache-Control', 'no-store')
                    self.end_headers()
                    if self.command == 'HEAD' or not total:
                        if descarregar and not total:
                            with dono._lock:
                                f['entregue'] = True
                        return
                    h.seek(ini)
                    falta = fim - ini + 1
                    enviados = 0
                    try:
                        while falta > 0:
                            bloco = h.read(min(BLOCO, falta))
                            if not bloco:
                                break
                            self.wfile.write(bloco)
                            falta -= len(bloco)
                            enviados += len(bloco)
                            if descarregar:
                                with dono._lock:
                                    f['enviado'] = max(f['enviado'], ini + enviados)
                    except (BrokenPipeError, ConnectionResetError, OSError):
                        return
                    if descarregar and ini + enviados >= total:
                        with dono._lock:
                            f['enviado'] = total
                            f['entregue'] = True
        return Tratador
