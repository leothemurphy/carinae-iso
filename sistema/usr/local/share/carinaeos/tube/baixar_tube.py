# CarinaeOS — Carinae Tube: baixar vídeos e músicas (com o yt-dlp, a ferramenta livre do costume).
#   * vídeo → ~/Vídeos/Carinae Tube (MP4, até 1080p, H.264 de preferência: a Intel desta máquina descodifica na placa)
#   * som / música → ~/Músicas/Carinae Tube (MP3 com capa, título, artista e álbum)
#   * álbum ou lista inteira → uma pasta com o nome da lista
# O yt-dlp: usa o do sistema se houver; senão o Tube oferece instalá-lo em ~/.local/share/carinaeos/tube/yt-dlp
# (o oficial do GitHub, conferido pela soma SHA-256 publicada) e atualiza-o sozinho de 7 em 7 dias.
# Usa a sessão do Tube (os cookies do perfil) para o YouTube não pedir «confirme que não é um robô».
import hashlib
import os
import re
import shutil
import time
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, QProcess, QProcessEnvironment, Signal

CASA = os.path.expanduser('~')
DADOS = os.path.join(CASA, '.local', 'share', 'carinaeos', 'tube')
YTDLP_NOSSO = os.path.join(DADOS, 'yt-dlp')
COOKIES = os.path.join(DADOS, 'cookies-baixar.txt')
URL_YTDLP = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp'
URL_SOMAS = 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/SHA2-256SUMS'


def pasta_xdg(chave, padrao):
    """A pasta Vídeos/Músicas do utilizador (user-dirs.dirs), com «Carinae Tube» dentro."""
    base = os.path.join(CASA, padrao)
    try:
        for ln in open(os.path.join(CASA, '.config', 'user-dirs.dirs'), encoding='utf-8'):
            m = re.match(r'\s*XDG_%s_DIR="(.+)"' % chave, ln)
            if m:
                base = m.group(1).replace('$HOME', CASA)
    except OSError:
        pass
    return os.path.join(base, 'Carinae Tube')


def ytdlp():
    """O yt-dlp a usar (o nosso, que se atualiza, tem preferência), ou None."""
    if os.access(YTDLP_NOSSO, os.X_OK):
        return YTDLP_NOSSO
    return shutil.which('yt-dlp')


def instalar_ytdlp():
    """Descarrega o yt-dlp oficial e confere a soma SHA-256. Devolve (ok, mensagem). Corre fora do fio da janela."""
    os.makedirs(DADOS, exist_ok=True)
    tmp = YTDLP_NOSSO + '.novo'
    try:
        somas = urllib.request.urlopen(URL_SOMAS, timeout=30).read().decode()
        esperado = next((ln.split()[0] for ln in somas.splitlines() if ln.strip().endswith(' yt-dlp')), '')
        dados = urllib.request.urlopen(URL_YTDLP, timeout=120).read()
    except Exception as e:
        return False, 'Não consegui descarregar o yt-dlp (%s). Há internet?' % e
    if not esperado or hashlib.sha256(dados).hexdigest() != esperado:
        return False, 'O yt-dlp descarregado não confere com a soma publicada. Não o instalei.'
    with open(tmp, 'wb') as f:
        f.write(dados)
    os.chmod(tmp, 0o755)
    os.replace(tmp, YTDLP_NOSSO)
    return True, 'yt-dlp instalado.'


def id_de(url):
    """O id do vídeo e da lista de um endereço do YouTube / YouTube Music."""
    u = urllib.parse.urlparse(url)
    q = urllib.parse.parse_qs(u.query)
    vid = (q.get('v') or [''])[0]
    if not vid and u.netloc.endswith('youtu.be'):
        vid = u.path.strip('/')
    m = re.match(r'^/(shorts|live)/([\w-]{6,})', u.path)
    if not vid and m:
        vid = m.group(2)
    lista = (q.get('list') or [''])[0]
    return vid, lista


class Baixador(QObject):
    """Uma fila de transferências; uma de cada vez. Sinais para a faixa de progresso da janela."""
    progresso = Signal(str, float, str)   # título, 0..100 (-1 = sem saber), texto (velocidade · falta)
    acabou = Signal(bool, str, str)       # ok, mensagem, pasta
    fila_mudou = Signal(int)              # quantas faltam (incluindo a que está a correr)

    def __init__(self, cookies_fn, pai=None):
        super().__init__(pai)
        self.cookies_fn = cookies_fn      # devolve a lista de QNetworkCookie do perfil
        self.fila = []
        self.proc = None
        self.atual = None
        self.cancelado = False

    # ---- cookies do perfil → ficheiro do yt-dlp (formato Netscape), só os do YouTube/Google ------------------
    def _gravar_cookies(self):
        linhas = ['# Netscape HTTP Cookie File', '# CarinaeOS: a sessão do Carinae Tube, só para o yt-dlp']
        for c in self.cookies_fn():
            dom = c.domain() if isinstance(c.domain(), str) else bytes(c.domain()).decode()
            if not re.search(r'(^|\.)(youtube\.com|google\.com)$', dom.lstrip('.')):
                continue
            nome = bytes(c.name()).decode('utf-8', 'replace')
            valor = bytes(c.value()).decode('utf-8', 'replace')
            expira = 0 if c.isSessionCookie() else int(c.expirationDate().toSecsSinceEpoch())
            # domínio | vale para os subdomínios | caminho | só https | expira (0 = da sessão) | nome | valor
            linhas.append('\t'.join([dom, 'TRUE' if dom.startswith('.') else 'FALSE', c.path() or '/',
                                     'TRUE' if c.isSecure() else 'FALSE', str(expira), nome, valor]))
        os.makedirs(DADOS, exist_ok=True)
        fd = os.open(COOKIES, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            f.write('\n'.join(linhas) + '\n')

    # ---- pedir ---------------------------------------------------------------------------------------------
    def pedir(self, tipo, url, titulo=''):
        """tipo: video | som | lista-video | lista-som."""
        self.fila.append(dict(tipo=tipo, url=url, titulo=titulo or url))
        self.fila_mudou.emit(len(self.fila) + (1 if self.proc else 0))
        if not self.proc:
            self._seguinte()

    def cancelar(self):
        self.fila.clear()
        if self.proc:
            self.cancelado = True
            self.proc.kill()

    def _args(self, t):
        musica = t['tipo'] in ('som', 'lista-som')
        lista = t['tipo'].startswith('lista')
        pasta = pasta_xdg('MUSIC', 'Músicas') if musica else pasta_xdg('VIDEOS', 'Vídeos')
        os.makedirs(pasta, exist_ok=True)
        nome = ('%(artist,creator,uploader)s - %(title)s.%(ext)s' if musica else '%(title)s [%(id)s].%(ext)s')
        if lista:
            nome = os.path.join('%(playlist_title,playlist_id)s', '%(playlist_index)02d - ' + nome)
        # o --print cala o yt-dlp: o --no-quiet e o --progress devolvem o progresso e o «já tinha baixado»
        a = ['--no-quiet', '--progress', '--progress-delta', '0.5', '--newline', '--no-mtime', '--no-colors', '--ignore-config', '--windows-filenames',
             '--progress-template', 'download:@@p %(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(info.title)s',
             '--print', 'before_dl:@@t %(title)s', '--print', 'after_move:@@f %(filepath)s',
             '-o', os.path.join(pasta, nome), '--yes-playlist' if lista else '--no-playlist']
        if shutil.which('node'):
            a += ['--js-runtimes', 'node']
        if self.cookies_fn:
            self._gravar_cookies()
            a += ['--cookies', COOKIES]
        if musica:
            a += ['-f', 'ba/b', '-x', '--audio-format', 'mp3', '--audio-quality', '0',
                  '--embed-thumbnail', '--convert-thumbnails', 'jpg', '--embed-metadata']
            if lista:   # numa lista sem álbum (ex.: «Gostos»), o nome da lista fica como álbum
                a += ['--parse-metadata', '%(album,playlist_title)s:%(album)s']
        else:
            a += ['-f', 'bv*+ba/b', '-S', 'res:1080,vcodec:h264,acodec:aac', '--merge-output-format', 'mp4',
                  '--embed-metadata', '--embed-thumbnail']
        return a + [t['url']], pasta

    def _seguinte(self):
        if not self.fila:
            self.proc, self.atual = None, None
            self.fila_mudou.emit(0)
            return
        t = self.fila.pop(0)
        exe = ytdlp()
        if not exe:
            self.acabou.emit(False, 'Falta o yt-dlp.', '')
            self.fila.clear()
            return
        if not shutil.which('ffmpeg'):
            self.acabou.emit(False, 'Falta o ffmpeg (junta o vídeo ao som e faz os MP3).', '')
            self.fila.clear()
            return
        args, pasta = self._args(t)
        # o nosso yt-dlp atualiza-se antes, se tiver mais de 7 dias (o YouTube muda muito)
        if exe == YTDLP_NOSSO and time.time() - os.path.getmtime(exe) > 7 * 86400:
            self.progresso.emit(t['titulo'], -1, 'a atualizar o yt-dlp…')
            u = QProcess()
            u.start(exe, ['-U'])
            u.waitForFinished(120000)
            os.utime(exe)
        self.atual, self.cancelado, self._pasta, self._feito, self._erros, self._ja = t, False, pasta, [], [], []
        self._antes = self._ficheiros(pasta)          # para, se falhar, tirar só o que esta transferência deixou
        p = QProcess(self)
        env = QProcessEnvironment.systemEnvironment()
        env.insert('LC_ALL', 'C.UTF-8')
        env.insert('PYTHONIOENCODING', 'utf-8')
        p.setProcessEnvironment(env)
        p.readyReadStandardOutput.connect(self._ler)
        p.readyReadStandardError.connect(self._ler_erro)
        p.finished.connect(self._fim)
        self.proc = p
        self.progresso.emit(t['titulo'], -1, 'a começar…')
        p.start(exe, args)

    @staticmethod
    def _ficheiros(pasta):
        r = set()
        for d, _s, fs in os.walk(pasta):
            r.update(os.path.join(d, f) for f in fs)
        return r

    def _limpar_restos(self):
        """Tira os ficheiros a meio (.part, miniaturas, pedaços .fNNN) que a transferência deixou ao falhar."""
        feitos = set(self._feito) | set(self._ja)
        for p in self._ficheiros(self._pasta) - self._antes - feitos:
            if self.cancelado or not feitos or re.search(r'\.(part|ytdl|temp|webp|jpg|jpeg|png)$|\.f\d+\.\w+$|\.part-Frag\d+$', p):
                try:
                    os.unlink(p)
                except OSError:
                    pass
        for d, subs, fs in os.walk(self._pasta, topdown=False):   # pastas de listas que ficaram vazias
            if d != self._pasta and not os.listdir(d):
                try:
                    os.rmdir(d)
                except OSError:
                    pass

    def _ler(self):
        for ln in bytes(self.proc.readAllStandardOutput()).decode('utf-8', 'replace').splitlines():
            if ln.startswith('@@t '):
                self.atual['titulo'] = ln[4:].strip() or self.atual['titulo']
            elif ln.startswith('@@p '):
                pc, vel, falta, tit = (ln[4:].split('|') + ['', '', '', ''])[:4]
                try:
                    n = float(pc.strip().rstrip('%'))
                except ValueError:
                    n = -1
                txt = ' · '.join(x for x in (vel.strip(), ('falta ' + falta.strip()) if falta.strip() not in ('', 'NA', 'Unknown') else '') if x and x != 'NA')
                self.progresso.emit(tit.strip() or self.atual['titulo'], n, txt)
            elif ln.startswith('@@f '):
                self._feito.append(ln[4:].strip())
                self.progresso.emit(self.atual['titulo'], 100, 'a acabar…')
            elif re.match(r'\[download\] (.+) has already been downloaded', ln):
                f = re.match(r'\[download\] (.+) has already been downloaded', ln).group(1)
                self._ja.append(f)
                self.progresso.emit(self.atual['titulo'], 100, 'já estava baixado')
            elif '[ExtractAudio]' in ln or '[Merger]' in ln or '[EmbedThumbnail]' in ln:
                self.progresso.emit(self.atual['titulo'], 100, 'a preparar o ficheiro…')

    def _ler_erro(self):
        for ln in bytes(self.proc.readAllStandardError()).decode('utf-8', 'replace').splitlines():
            if ln.startswith('ERROR:'):
                self._erros.append(ln[6:].strip())

    def _fim(self, codigo, _estado):
        t, feito, erros, pasta = self.atual, self._feito, self._erros, self._pasta
        self._limpar_restos()
        if self.cancelado:
            self.acabou.emit(False, 'Transferência cancelada.', '')
        elif feito:
            nome = os.path.basename(feito[-1]) if len(feito) == 1 else '%d ficheiros' % len(feito)
            extra = (' (%d com erro)' % len(erros)) if erros else ''
            self.acabou.emit(True, 'Baixado: %s%s' % (nome, extra), os.path.dirname(feito[-1]) if len(feito) == 1 else pasta)
        elif self._ja and not erros:
            self.acabou.emit(True, 'Já tinhas baixado: %s' % os.path.basename(self._ja[-1]),
                             os.path.dirname(self._ja[-1]) if len(self._ja) == 1 else pasta)
        else:
            e = erros[-1] if erros else 'o yt-dlp terminou com o código %d' % codigo
            if 'Sign in' in e or 'not a bot' in e:
                e = 'o YouTube pediu para entrar na conta: entra no Tube (👤 Conta) e tenta de novo.'
            elif 'Private video' in e or 'unavailable' in e:
                e = 'o vídeo não está disponível (privado ou retirado).'
            self.acabou.emit(False, 'Não deu para baixar «%s»: %s' % (t['titulo'], e[:220]), '')
        self.proc.deleteLater()
        self.proc = None
        self._seguinte()
