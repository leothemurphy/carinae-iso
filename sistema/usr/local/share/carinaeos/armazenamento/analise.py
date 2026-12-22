#!/usr/bin/python3
"""CarinaeOS — Armazenamento: o que se lê e o que se limpa SEM senha.

Usado pela janela (armazenamento.py) e pela ajuda de administrador (armazenamento-root), que só importa
daqui as funções de leitura. Também corre sozinho, para testes:
    python3 analise.py discos | analisar PONTO | ferramentas | grandes | instaladores | duplicados
    python3 analise.py --limpeza-automatica
"""
import hashlib
import heapq
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse

HOME = os.path.expanduser('~')
UID = os.getuid()
ENV_C = dict(os.environ, LC_ALL='C.UTF-8', LANG='C.UTF-8')

# ───────────────────────────────────────────────────────── categorias (como no Android)
CATS = [
    ('apps', 'Aplicativos', '#7c4dff'),
    ('imagens', 'Imagens', '#2fb67c'),
    ('videos', 'Vídeos', '#e0566b'),
    ('audio', 'Áudio', '#f0a33a'),
    ('documentos', 'Documentos', '#3a8dde'),
    ('arquivos', 'Arquivos e instaladores', '#14b8c4'),
    ('copias', 'Cópias de segurança', '#8a9a2b'),
    ('dados', 'Dados de apps', '#c064e8'),
    ('cache', 'Cache', '#e8b93a'),
    ('lixeira', 'Lixeira', '#9e9aa8'),
    ('sistema', 'Sistema', '#5b6b8c'),
    ('outros', 'Outros', '#b0a8c0'),
]
EXT = {}
for _c, _l in (
        ('imagens', 'jpg jpeg png gif webp bmp tif tiff heic heif svg raw cr2 nef arw dng psd xcf ico avif jxl'),
        ('videos', 'mp4 mkv avi mov webm m4v mpg mpeg wmv flv 3gp m2ts mts vob ogv'),
        ('audio', 'mp3 flac ogg oga opus m4a aac wav wma aiff aif alac mid midi ape'),
        ('documentos', 'pdf txt md odt ods odp odg doc docx xls xlsx xlsm ppt pptx csv rtf epub tex djvu xps'),
        ('arquivos', 'zip rar 7z tar gz tgz xz bz2 zst lz4 iso img deb rpm appimage exe msi run flatpak '
                     'flatpakref flatpakrepo dmg apk jar cab'),
        ('copias', 'carinae bak backup')):
    for _e in _l.split():
        EXT[_e] = _c

INSTALADOR_EXT = ('.deb', '.rpm', '.appimage', '.exe', '.msi', '.run', '.iso', '.flatpakref', '.flatpak', '.apk', '.dmg')


def pl(n, um, varios):
    return '%d %s' % (n, um if n == 1 else varios)


def legivel(n):
    n = float(n or 0)
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if abs(n) < 1024 or u == 'TB':
            return (('%.0f %s' if u in ('B', 'KB') else '%.1f %s') % (n, u)).replace('.', ',')
        n /= 1024
    return '%d B' % n


def correr(cmd, timeout=60, entrada=None):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=ENV_C, input=entrada)
        return r.returncode, r.stdout, r.stderr
    except (OSError, subprocess.SubprocessError) as e:
        return 1, '', str(e)


def _desescapar(x):
    """Os caminhos de /proc/mounts vêm com espaços e afins em octal (\\040)."""
    return re.sub(r'\\([0-7]{3})', lambda m: chr(int(m.group(1), 8)), x)


def tamanho(caminho):
    """Bytes ocupados no disco (blocos), sem seguir ligações e sem sair do disco."""
    try:
        st = os.lstat(caminho)
    except OSError:
        return 0
    if not os.path.isdir(caminho) or os.path.islink(caminho):
        return st.st_blocks * 512
    total, dev, vistos = 0, st.st_dev, set()
    pilha = [caminho]
    while pilha:
        d = pilha.pop()
        try:
            it = os.scandir(d)
        except OSError:
            continue
        with it:
            for e in it:
                try:
                    s = e.stat(follow_symlinks=False)
                except OSError:
                    continue
                if s.st_dev != dev:
                    continue
                if e.is_dir(follow_symlinks=False):
                    pilha.append(e.path)
                    total += s.st_blocks * 512
                elif s.st_nlink > 1:
                    if (s.st_ino) in vistos:
                        continue
                    vistos.add(s.st_ino)
                    total += s.st_blocks * 512
                else:
                    total += s.st_blocks * 512
    return total + st.st_blocks * 512


# ───────────────────────────────────────────────────────── discos
def _df(ponto, timeout=3):
    """(total, usado, livre, reservado) — por df, com tempo limite (um disco de rede pode não responder)."""
    rc, out, _ = correr(['df', '-B1', '--output=size,used,avail', ponto], timeout=timeout)
    if rc != 0:
        return None
    try:
        t, u, a = (int(x) for x in out.strip().splitlines()[-1].split())
    except ValueError:
        return None
    return t, u, a, max(0, t - u - a)


def _sysblock(nome):
    d = '/sys/block/%s' % nome
    def ler(f, padrao=''):
        try:
            return open(os.path.join(d, f)).read().strip()
        except OSError:
            return padrao
    return dict(rotacional=ler('queue/rotational', '1') == '1',
                trim=int(ler('queue/discard_max_bytes', '0') or 0) > 0,
                removivel=ler('removable', '0') == '1')


def discos():
    """Os discos com sistema de ficheiros montado (e as partilhas de rede, só com o espaço)."""
    saida = []
    rc, out, _ = correr(['lsblk', '-J', '-b', '-o', 'NAME,PATH,PKNAME,LABEL,FSTYPE,SIZE,MOUNTPOINTS,MODEL,TRAN,TYPE'])
    arvore = json.loads(out or '{}').get('blockdevices', []) if rc == 0 else []
    modelos = {}

    def percorrer(nos, pai=None):
        for n in nos:
            if n.get('type') == 'disk':
                modelos[n['name']] = dict(modelo=(n.get('model') or '').strip(), tran=n.get('tran') or '')
            pontos = [p for p in (n.get('mountpoints') or []) if p]
            if pontos and n.get('fstype') not in (None, 'swap', 'squashfs'):
                ponto = '/' if '/' in pontos else sorted(pontos, key=len)[0]
                if ponto in ('/boot', '/boot/efi', '/efi') or ponto.startswith(('/snap/', '/run/')) and '/media/' not in ponto:
                    pass
                elif ponto != '/' and any(ponto.startswith(x) for x in ('/boot', '/home', '/var', '/usr', '/opt', '/tmp')):
                    pass   # partições do próprio sistema contam dentro do disco do sistema
                else:
                    disco = n.get('pkname') or (pai or {}).get('name') or n['name']
                    saida.append(dict(ponto=ponto, dispositivo=n.get('path') or '', disco=disco, fs=n.get('fstype') or '',
                                      rotulo=n.get('label') or '', rede=False))
            percorrer(n.get('children') or [], n if n.get('type') == 'disk' else pai)
    percorrer(arvore)
    # partilhas de rede montadas (só o espaço; não se analisam)
    try:
        for ln in open('/proc/mounts'):
            p = ln.split()
            if len(p) > 2 and p[2] in ('cifs', 'smb3', 'nfs', 'nfs4'):
                ponto = _desescapar(p[1])
                saida.append(dict(ponto=ponto, dispositivo=_desescapar(p[0]), disco='', fs=p[2], rotulo='', rede=True))
    except OSError:
        pass
    vistos, fim = set(), []
    for d in saida:
        if d['ponto'] in vistos:
            continue
        vistos.add(d['ponto'])
        esp = _df(d['ponto'], 3 if d['rede'] else 10)
        if not esp:
            continue
        d['total'], d['usado'], d['livre'], d['reservado'] = esp
        d['uso'] = d['usado'] / max(1, d['usado'] + d['livre'])
        info = modelos.get(d['disco'], {})
        d['modelo'] = info.get('modelo', '')
        d['usb'] = info.get('tran') == 'usb'
        d.update(_sysblock(d['disco']) if d['disco'] else dict(rotacional=False, trim=False, removivel=False))
        if d['ponto'] == '/':
            d['nome'], d['icone'] = 'Sistema CarinaeOS', 'sistema'
        elif d['rede']:
            d['nome'], d['icone'] = os.path.basename(d['ponto']) or d['dispositivo'], 'rede'
        else:
            d['nome'] = d['rotulo'] or os.path.basename(d['ponto']) or d['dispositivo']
            d['icone'] = 'usb' if d['usb'] else 'disco'
        d['tipo'] = 'Disco de rede' if d['rede'] else ('Pen / disco USB' if d['usb'] else ('SSD' if not d['rotacional'] else 'Disco rígido'))
        fim.append(d)
    fim.sort(key=lambda d: (d['ponto'] != '/', d['rede'], d['usb'], d['nome'].lower()))
    return fim


def saude(disco):
    """Saúde do disco pelo UDisks (sem senha e sem instalar nada). disco: 'sda'."""
    rc, out, _ = correr(['udisksctl', 'info', '-b', '/dev/' + disco], timeout=8)
    m = re.search(r"^\s*Drive:\s*'?(/org/freedesktop/UDisks2/drives/[^'\s]+)", out or '', re.M)
    if rc != 0 or not m:
        return dict(sabe=False)
    rc, out, _ = correr(['udisksctl', 'info', '-d', m.group(1).rsplit('/', 1)[-1]], timeout=8)
    v = {}
    for ln in (out or '').splitlines():
        if ':' in ln:
            k, _, x = ln.strip().partition(':')
            v[k.strip()] = x.strip()
    if v.get('SmartSupported') != 'true' or v.get('SmartEnabled') != 'true':
        return dict(sabe=False, motivo='Este disco não dá a informação de saúde (SMART).')
    def num(k):
        try:
            return float(v.get(k, '0') or 0)
        except ValueError:
            return 0
    temp = num('SmartTemperature')
    horas = int(num('SmartPowerOnSeconds') // 3600)
    maus = int(num('SmartNumBadSectors'))
    falha = v.get('SmartFailing') == 'true'
    estado = 'Com problemas: faça já uma cópia de segurança' if falha else ('Atenção: tem setores danificados' if maus else 'Boa')
    return dict(sabe=True, falha=falha, maus=maus, horas=horas, temperatura=round(temp - 273.15) if temp > 200 else 0,
                estado=estado, bom=not falha and not maus)


# ───────────────────────────────────────────────────────── análise de um disco
def _classe_home(rel):
    """Categoria de um caminho relativo à pasta pessoal, pela pasta (None = decide a extensão)."""
    if rel.startswith('.cache/') or rel == '.cache':
        return 'cache'
    if rel.startswith(('.local/share/Trash/', '.Trash')):
        return 'lixeira'
    if rel.startswith(('.var/app/', '.local/share/flatpak/', 'Aplicativos/', '.local/share/carinaeos/aplicativos/',
                       '.local/share/carinaeos/windows/', '.wine/')):
        return 'apps'
    if rel.startswith(('.npm/_cacache/', '.cargo/registry/cache/', '.nvm/.cache/', '.gradle/caches/')):
        return 'cache'
    if rel.startswith('.'):
        return 'dados'
    return None


def _classe_sistema(caminho):
    if caminho.startswith(('/var/lib/flatpak/', '/opt/')):
        return 'apps'
    if caminho.startswith('/var/cache/'):
        return 'cache'
    if caminho.startswith(('/var/lib/carinaeos/limpeza-arquivo/', '/var/tmp/')):
        return 'lixeira'
    if caminho.startswith('/timeshift/'):
        return 'copias'
    return 'sistema'


def analisar(ponto, progresso=None, parar=None):
    """Percorre um disco e soma o que há por categoria. No disco do sistema percorre a pasta pessoal e algumas
    pastas do sistema; o resto do espaço usado é «Sistema»."""
    t0 = time.time()
    esp = _df(ponto) or (0, 0, 0, 0)
    try:
        dev = os.stat(ponto).st_dev
    except OSError:
        return dict(ponto=ponto, erro='O disco não está acessível.')
    som = {c[0]: 0 for c in CATS}
    nfich = {c[0]: 0 for c in CATS}
    topo = {c[0]: [] for c in CATS}           # heap (bytes, caminho)
    pastas = {c[0]: {} for c in CATS}
    vistos = set()
    contador = [0, time.time()]

    def percorrer(raiz, classe_de, base_pasta):
        pilha = [raiz]
        while pilha:
            if parar and parar():
                return
            d = pilha.pop()
            try:
                it = os.scandir(d)
            except OSError:
                continue
            with it:
                for e in it:
                    try:
                        s = e.stat(follow_symlinks=False)
                    except OSError:
                        continue
                    if s.st_dev != dev:
                        continue
                    caminho = e.path
                    cat = classe_de(caminho, e.name)
                    if e.is_dir(follow_symlinks=False):
                        pilha.append(caminho)
                        som[cat or 'outros'] += s.st_blocks * 512
                        continue
                    if s.st_nlink > 1:
                        if s.st_ino in vistos:
                            continue
                        vistos.add(s.st_ino)
                    b = s.st_blocks * 512
                    if cat is None:
                        nome = e.name.lower()
                        ext = nome.rsplit('.', 1)[-1] if '.' in nome else ''
                        cat = EXT.get(ext, 'outros')
                    som[cat] += b
                    nfich[cat] += 1
                    h = topo[cat]
                    if len(h) < 40:
                        heapq.heappush(h, (b, caminho))
                    elif b > h[0][0]:
                        heapq.heapreplace(h, (b, caminho))
                    rel = caminho[len(base_pasta):].lstrip('/').split('/')
                    k = os.path.join(base_pasta, *rel[:min(3, len(rel) - 1)]) if len(rel) > 1 else base_pasta
                    pastas[cat][k] = pastas[cat].get(k, 0) + b
                    contador[0] += 1
                    if progresso and time.time() - contador[1] > 0.4:
                        contador[1] = time.time()
                        progresso(contador[0], caminho)

    if ponto == '/':
        def classe_casa(caminho, _nome):
            return _classe_home(caminho[len(HOME) + 1:])
        percorrer(HOME, classe_casa, HOME)
        for raiz in ('/var/lib/flatpak', '/opt', '/var/cache', '/var/lib/carinaeos/limpeza-arquivo', '/var/tmp', '/timeshift'):
            if os.path.isdir(raiz):
                cat = _classe_sistema(raiz + '/')
                percorrer(raiz, lambda c, n, k=cat: k, raiz)
        medido = sum(som.values())
        som['sistema'] = max(0, esp[1] - medido)
    else:
        def classe_outro(caminho, nome):
            rel = caminho[len(ponto):].lstrip('/')
            if rel.startswith(('.Trash-', '.Trash/', '$RECYCLE.BIN')) or rel in ('.Trash', '$RECYCLE.BIN'):
                return 'lixeira'
            if rel.startswith(('System Volume Information', 'timeshift')) or nome.endswith('.carinae'):
                return 'copias' if not rel.startswith('System Volume') else 'sistema'
            return None
        percorrer(ponto, classe_outro, ponto)
        resto = esp[1] - sum(som.values())
        if resto > 0:
            som['sistema'] += resto      # metadados do sistema de ficheiros e o que não se pôde ler
    cats = []
    for cid, nome, cor in CATS:
        cats.append(dict(id=cid, nome=nome, cor=cor, bytes=som[cid], ficheiros=nfich[cid],
                         topo=[dict(caminho=c, bytes=b) for b, c in sorted(topo[cid], reverse=True)],
                         pastas=[dict(caminho=k, bytes=v) for k, v in sorted(pastas[cid].items(), key=lambda x: -x[1])[:15]]))
    return dict(ponto=ponto, total=esp[0], usado=esp[1], livre=esp[2], reservado=esp[3], cats=cats,
                quando=time.time(), segundos=round(time.time() - t0, 1), ficheiros=contador[0],
                interrompido=bool(parar and parar()))


# ───────────────────────────────────────────────────────── ficheiros em uso (para não apagar a cache de um app aberto)
def abertos_em(raiz):
    """Conjunto de caminhos (ficheiros abertos pelos meus processos) dentro de raiz."""
    abertos = set()
    raiz = raiz.rstrip('/') + '/'
    for pid in os.listdir('/proc'):
        if not pid.isdigit():
            continue
        d = '/proc/%s/fd' % pid
        try:
            if os.stat('/proc/' + pid).st_uid != UID:
                continue
            for fd in os.listdir(d):
                try:
                    alvo = os.readlink(os.path.join(d, fd))
                except OSError:
                    continue
                if alvo.startswith(raiz):
                    abertos.add(alvo)
        except OSError:
            continue
    try:   # e as bibliotecas e bases de dados mapeadas (mmap) — ex.: caches de shaders
        for pid in os.listdir('/proc'):
            if pid.isdigit():
                try:
                    if os.stat('/proc/' + pid).st_uid != UID:
                        continue
                    for ln in open('/proc/%s/maps' % pid):
                        i = ln.find(raiz)
                        if i >= 0:
                            abertos.add(ln[i:].strip())
                except OSError:
                    continue
    except OSError:
        pass
    return abertos


# ───────────────────────────────────────────────────────── ferramentas: o que se pode limpar
CACHE = os.path.join(HOME, '.cache')
# na cache, isto nunca se toca: as filas da Dock, o código da Aurora para recompilar, o cache das nossas apps,
# e os «runtimes» que alguns apps descarregam para correr (não são cache: o app deixava de abrir até os repor)
CACHE_PROTEGIDA = re.compile(r'^(carinae|codex-runtimes$|kdeconnect|ksycoca)', re.I)

DEV_CACHES = [
    # (id, nome, caminho, comando oficial para limpar ou None)
    ('npm', 'npm (JavaScript)', '.npm/_cacache', ['npm', 'cache', 'clean', '--force']),
    ('cargo', 'Cargo (Rust): pacotes descarregados', '.cargo/registry/cache', None),
    ('cargo-src', 'Cargo (Rust): pacotes descompactados', '.cargo/registry/src', None),
    ('nvm', 'nvm: instaladores do Node', '.nvm/.cache', None),
    ('gradle', 'Gradle (Java)', '.gradle/caches', None),
    ('go', 'Go', '.cache/go-build', None),
]


def cache_itens():
    """As pastas de ~/.cache com o tamanho; as que estão a ser usadas por um app aberto ficam de fora."""
    if not os.path.isdir(CACHE):
        return []
    abertos = abertos_em(CACHE)
    itens = []
    for e in sorted(os.scandir(CACHE), key=lambda e: e.name.lower()):
        if CACHE_PROTEGIDA.search(e.name):
            continue
        b = tamanho(e.path)
        if b < 64 * 1024:
            continue
        em_uso = any(a == e.path or a.startswith(e.path + '/') for a in abertos)
        itens.append(dict(nome=e.name, caminho=e.path, bytes=b, emUso=em_uso, marcado=not em_uso,
                          nota='em uso por um app aberto: fecha-o para limpar' if em_uso else ''))
    itens.sort(key=lambda x: -x['bytes'])
    return itens


def dev_itens():
    itens = []
    for i, nome, rel, _cmd in DEV_CACHES:
        p = os.path.join(HOME, rel)
        if os.path.isdir(p):
            b = tamanho(p)
            if b > 1024 * 1024:
                itens.append(dict(nome=nome, caminho=p, bytes=b, id=i, marcado=True, emUso=False, nota=''))
    return itens


def _lixeiras():
    """As lixeiras do utilizador: a da pasta pessoal e as dos outros discos ligados."""
    l = [os.path.join(HOME, '.local/share/Trash')]
    try:
        for ln in open('/proc/mounts'):
            p = ln.split()
            if len(p) < 3 or p[2] in ('cifs', 'smb3', 'nfs', 'nfs4', 'proc', 'sysfs', 'tmpfs', 'devtmpfs') or p[2].startswith('fuse.'):
                continue
            ponto = _desescapar(p[1])
            if ponto in ('/', '/boot', '/boot/efi') or ponto.startswith(('/proc', '/sys', '/dev', '/run/user')):
                continue
            for t in (os.path.join(ponto, '.Trash-%d' % UID), os.path.join(ponto, '.Trash', str(UID))):
                if os.path.isdir(t):
                    l.append(t)
    except OSError:
        pass
    return l


def lixeira_itens():
    itens = []
    for t in _lixeiras():
        b = sum(tamanho(os.path.join(t, x)) for x in ('files', 'info', 'expunged') if os.path.isdir(os.path.join(t, x)))
        if b > 0:
            n = len(os.listdir(os.path.join(t, 'files'))) if os.path.isdir(os.path.join(t, 'files')) else 0
            ponto = os.path.dirname(os.path.dirname(t)) if os.path.basename(t) == str(UID) else os.path.dirname(t)
            nome = 'Lixeira da pasta pessoal' if t.startswith(HOME + '/') else 'Lixeira do disco «%s»' % (os.path.basename(ponto) or ponto)
            itens.append(dict(nome=nome, caminho=t, bytes=b, marcado=True, emUso=False, nota='%d %s' % (n, 'item' if n == 1 else 'itens')))
    return itens


def flatpak_instalados():
    rc, out, _ = correr(['flatpak', 'list', '--app', '--columns=application'], timeout=30)
    return set(out.split()) if rc == 0 else None


def flatpak_orfaos():
    inst = flatpak_instalados()
    base = os.path.join(HOME, '.var/app')
    if inst is None or not os.path.isdir(base):
        return []
    return [dict(nome=e.name, caminho=e.path, bytes=tamanho(e.path), marcado=True, emUso=False,
                 nota='o app já foi desinstalado')
            for e in os.scandir(base) if e.is_dir() and e.name not in inst]


def flatpak_tem(onde):
    """Há alguma coisa instalada no Flatpak deste lado ('user' ou 'system')?"""
    if not shutil.which('flatpak'):
        return False
    rc, out, _ = correr(['flatpak', 'list', '--' + onde, '--columns=application'], timeout=30)
    return rc == 0 and bool(out.strip())


def _bytes_de(txt):
    m = re.match(r'([\d.,]+)\s*([kKMGT]?)B', txt.replace('\xa0', ' ').replace('?', ' ').strip())
    if not m:
        return 0
    n = float(m.group(1).replace(',', '.'))
    return int(n * {'': 1, 'k': 1e3, 'K': 1e3, 'M': 1e6, 'G': 1e9, 'T': 1e12}[m.group(2)])


# ---- do sistema (o cálculo; quem limpa é a ajuda de administrador) ----
ANTES_PASTAS = ['/usr/local/bin', '/usr/local/sbin', '/usr/local/libexec', '/usr/local/lib', '/usr/local/share/carinaeos',
                '/usr/local/share/carinaeos-wl', '/usr/local/share/applications', '/usr/local/share/icons',
                '/usr/lib/carinaeos', '/usr/share/carinaeos', '/usr/bin', '/usr/share/applications',
                '/usr/share/polkit-1', '/etc']
ANTES_RE = re.compile(r'^(.*)\.(antes|bak)([-.][^/]*)?$')


def antes_velhos(pastas=None):
    """As cópias .antes/.bak antigas: de cada ficheiro fica sempre a mais recente (o último --voltar)."""
    grupos = {}
    for raiz in pastas or ANTES_PASTAS:
        for d, sub, fich in os.walk(raiz):
            sub[:] = [s for s in sub if not s.startswith('.') and 'dossi' not in s.lower()]
            for f in fich:
                if '.antes' not in f and '.bak' not in f:
                    continue
                p = os.path.join(d, f)
                if re.search(r'dossi|virtualbox', p, re.I):
                    continue
                m = ANTES_RE.match(p)
                if not m:
                    continue
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                if not os.path.isfile(p) or os.path.islink(p):
                    continue
                grupos.setdefault(m.group(1), []).append((st.st_mtime, p, st.st_blocks * 512))
    velhos = []
    for base, l in grupos.items():
        l.sort(reverse=True)
        velhos.extend((p, b) for _t, p, b in l[1:])
    return velhos


def nucleos_velhos():
    """Núcleos (linux-image) a mais: fica o que está a correr e o mais novo dos outros (a reserva)."""
    atual = os.uname().release
    rc, out, _ = correr(['dpkg-query', '-W', '--showformat=${Package}\t${Status}\t${Installed-Size}\n', 'linux-image-[0-9]*'])
    inst = []
    for ln in (out or '').splitlines():
        p = ln.split('\t')
        if len(p) >= 3 and p[1] == 'install ok installed':
            inst.append((p[0], int(p[2] or 0) * 1024))
    def ver(nome):
        return [int(x) if x.isdigit() else 0 for x in re.split(r'[.+-]', nome.replace('linux-image-', ''))]
    outros = sorted([x for x in inst if x[0] != 'linux-image-' + atual], key=lambda x: ver(x[0]), reverse=True)
    return outros[1:]


def apt_orfaos():
    rc, out, _ = correr(['apt-get', '-s', 'autoremove'], timeout=60)
    return re.findall(r'^Remv (\S+)', out or '', re.M)


PROTEGIDOS_APT = re.compile(r'carinae|dossie|planilha|nvidia|wine|kdeconnect|^linux-image-%s' % re.escape(os.uname().release))


def apt_rc():
    rc, out, _ = correr(['dpkg-query', '-W', '--showformat=${db:Status-Abbrev}\t${Package}\n'])
    return [ln.split('\t')[1] for ln in (out or '').splitlines() if ln.startswith('rc') and '\t' in ln]


def registos_antigos():
    l = []
    for d, _s, fich in os.walk('/var/log'):
        for f in fich:
            if re.search(r'\.(gz|xz|old|[0-9]+)$', f):
                p = os.path.join(d, f)
                try:
                    l.append((p, os.lstat(p).st_blocks * 512))
                except OSError:
                    pass
    return l


def diario_bytes():
    """O tamanho do diário pela pasta dele (o journalctl, sem administrador, só mostra o do utilizador)."""
    return sum(tamanho(p) for p in ('/var/log/journal', '/run/log/journal') if os.path.isdir(p))


def arquivo_limpeza():
    p = '/var/lib/carinaeos/limpeza-arquivo'
    return tamanho(p) if os.path.isdir(p) else 0


def restos_partidos():
    """Ligações partidas nos serviços e atalhos de programas que já não existem."""
    l = []
    for raiz in ('/etc/systemd/system', '/etc/systemd/user', os.path.join(HOME, '.config/systemd/user')):
        for d, _s, fich in os.walk(raiz):
            for f in fich + _s:
                p = os.path.join(d, f)
                if os.path.islink(p) and not os.path.exists(p) and os.readlink(p) != '/dev/null':
                    l.append(p)
    for pasta in (os.path.join(HOME, '.local/share/applications'), os.path.join(HOME, '.config/autostart')):
        if not os.path.isdir(pasta):
            continue
        for f in os.listdir(pasta):
            if f.endswith('.desktop') and _atalho_morto(os.path.join(pasta, f)):
                l.append(os.path.join(pasta, f))
    return l


def _atalho_morto(desk):
    try:
        txt = open(desk, encoding='utf-8', errors='replace').read()
    except OSError:
        return False
    if re.search(r'^Hidden=true', txt, re.M):
        return False
    m = re.search(r'^TryExec=(.+)$', txt, re.M) or re.search(r'^Exec=(.+)$', txt, re.M)
    if not m:
        return False
    ex = re.sub(r'^env\s+(\S+=\S*\s+)*', '', m.group(1).strip())
    prog = ex[1:].split('"', 1)[0] if ex.startswith('"') else ex.split()[0] if ex.split() else ''
    if not prog:
        return False
    if prog.startswith('/'):
        return not os.path.exists(prog)
    return shutil.which(prog) is None


def ferramentas(rapido=False):
    """Tudo o que se pode limpar e otimizar, com o tamanho. rapido=True salta as medições lentas."""
    f = []

    def junta(**k):
        k.setdefault('itens', [])
        k.setdefault('aviso', '')
        k.setdefault('feito', '')
        f.append(k)

    c = cache_itens()
    junta(id='cache', grupo='limpar', root=False, titulo='Cache das apps', icone='cache',
          desc='Ficheiros temporários que as apps voltam a criar quando precisam. As das apps abertas ficam.',
          bytes=sum(i['bytes'] for i in c if i['marcado']), itens=c, escolher=True)
    d = dev_itens()
    if d:
        junta(id='dev', grupo='limpar', root=False, titulo='Cache de programação', icone='codigo',
              desc='Pacotes descarregados pelo npm, Cargo e outros; voltam a descarregar-se quando forem precisos.',
              bytes=sum(i['bytes'] for i in d), itens=d, escolher=True)
    lx = lixeira_itens()
    junta(id='lixeira', grupo='limpar', root=False, titulo='Lixeiras', icone='lixeira',
          desc='O que está nas lixeiras deste PC e dos discos ligados. Depois de esvaziar não volta.',
          bytes=sum(i['bytes'] for i in lx), itens=lx, escolher=True, confirmar=True)
    fo = flatpak_orfaos()
    if fo:
        junta(id='orfaos', grupo='limpar', root=False, titulo='Dados de apps já desinstalados', icone='apps',
              desc='Pastas que apps Flatpak deixaram para trás ao sair.', bytes=sum(i['bytes'] for i in fo),
              itens=fo, escolher=True)
    if not rapido and (flatpak_tem('user') or flatpak_tem('system')):
        junta(id='flatpak', grupo='limpar', root=flatpak_tem('system'), titulo='Componentes do Flatpak sem uso', icone='apps',
              desc='Procura e tira as bases (runtimes) que já nenhum app usa. O espaço só se sabe depois.',
              bytes=0, verificar=True)
    av = antes_velhos()
    if av:
        junta(id='antes', grupo='limpar', root=True, titulo='Cópias antigas das atualizações do CarinaeOS', icone='copias',
              desc='%s de ficheiros que já foram atualizados várias vezes. Fica sempre a mais recente de cada um.' % pl(len(av), 'cópia .antes', 'cópias .antes'),
              bytes=sum(b for _p, b in av))
    if not rapido:
        apt_b = sum(os.lstat(os.path.join('/var/cache/apt/archives', x)).st_blocks * 512
                    for x in os.listdir('/var/cache/apt/archives') if x.endswith('.deb')) if os.path.isdir('/var/cache/apt/archives') else 0
        orf = apt_orfaos()
        rcs = apt_rc()
        nv = nucleos_velhos()
        partes = []
        if apt_b:
            partes.append('%s de instaladores já usados' % legivel(apt_b))
        if orf:
            partes.append(pl(len(orf), 'pacote que já ninguém usa', 'pacotes que já ninguém usa'))
        if rcs:
            partes.append('configurações de ' + pl(len(rcs), 'pacote desinstalado', 'pacotes desinstalados'))
        if nv:
            partes.append(pl(len(nv), 'núcleo antigo', 'núcleos antigos') + ' (fica o atual e um de reserva)')
        if partes:
            prot = [p for p in orf if PROTEGIDOS_APT.search(p)]
            junta(id='pacotes', grupo='limpar', root=True, titulo='Pacotes do sistema', icone='pacotes',
                  desc='; '.join(partes).capitalize() + '.', bytes=apt_b + sum(b for _n, b in nv),
                  aviso=('O apt quer tirar %s: esses ficam (só sai o resto).' % ', '.join(prot)) if prot else '')
        db = diario_bytes()
        if db > 220 * 1024 ** 2:
            junta(id='diario', grupo='limpar', root=True, titulo='Diário do sistema', icone='registos',
                  desc='O registo do que o sistema faz. Fica com os últimos 200 MB.', bytes=db - 200 * 1024 ** 2)
        rg = registos_antigos()
        if rg:
            junta(id='registos', grupo='limpar', root=True, titulo='Registos antigos do sistema', icone='registos',
                  desc='%s em /var/log (os atuais ficam).' % pl(len(rg), 'registo já arquivado', 'registos já arquivados'), bytes=sum(b for _p, b in rg))
    al = arquivo_limpeza()
    if al:
        junta(id='arquivo', grupo='limpar', root=True, titulo='Arquivo da última limpeza', icone='copias', confirmar=True,
              desc='O que a limpeza de 13/12 guardou para poder voltar atrás. Apaga só quando estiver tudo a funcionar bem.',
              bytes=al)
    rp = restos_partidos()
    if rp:
        junta(id='restos', grupo='limpar', root=any(p.startswith('/etc/') for p in rp), titulo='Restos de programas desinstalados',
              icone='restos', desc='%s para programas que já não existem.' % pl(len(rp), 'atalho ou ligação que aponta', 'atalhos e ligações que apontam'), bytes=0)
    # para rever (escolhe o Leo, vão para a lixeira)
    junta(id='grandes', grupo='rever', root=False, titulo='Ficheiros grandes', icone='grande',
          desc='Os maiores ficheiros da pasta pessoal.', bytes=0)
    junta(id='instaladores', grupo='rever', root=False, titulo='Instaladores esquecidos', icone='arquivos',
          desc='.deb, AppImage, .exe e imagens .iso que ficaram nas Transferências e na pasta pessoal.', bytes=0)
    junta(id='duplicados', grupo='rever', root=False, titulo='Ficheiros repetidos', icone='duplicados',
          desc='Cópias iguais (o mesmo conteúdo) nas tuas pastas.', bytes=0)
    return f


# ───────────────────────────────────────────────────────── otimizar
def otimizar_info(disco):
    """Estado do TRIM, do espaço reservado e da saúde de um disco (dicionário de discos())."""
    o = dict(trim=None, reservado=None, saude=None)
    if disco.get('rede'):
        return o
    if disco.get('trim') and not disco.get('rotacional'):
        rc, out, _ = correr(['systemctl', 'is-enabled', 'fstrim.timer'], timeout=5)
        o['trim'] = dict(semanal=out.strip() == 'enabled')
    if disco.get('fs', '').startswith('ext') and disco.get('total'):
        pct = round(100 * disco['reservado'] / disco['total'], 1)
        o['reservado'] = dict(bytes=disco['reservado'], pct=pct)
    if disco.get('disco'):
        o['saude'] = saude(disco['disco'])
    return o


# ───────────────────────────────────────────────────────── para rever
def _pastas_pessoais():
    """As pastas do Leo (sem as escondidas), onde fazem sentido grandes/repetidos."""
    l = []
    for e in os.scandir(HOME):
        if e.is_dir(follow_symlinks=False) and not e.name.startswith('.') and e.name not in ('snap',):
            l.append(e.path)
    return l


def grandes(minimo=50 * 1024 ** 2, n=120):
    h = []
    raizes = _pastas_pessoais() + [os.path.join(HOME, x) for x in os.listdir(HOME)
                                   if os.path.isfile(os.path.join(HOME, x)) and not x.startswith('.')]
    dev = os.stat(HOME).st_dev
    for raiz in raizes:
        if os.path.isfile(raiz):
            andar = [(os.path.dirname(raiz), [], [os.path.basename(raiz)])]
        else:
            andar = os.walk(raiz)
        for d, sub, fich in andar:
            sub[:] = [s for s in sub if not s.startswith('.') and s != 'node_modules']
            for f in fich:
                p = os.path.join(d, f)
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                if st.st_dev != dev or not os.path.isfile(p) or os.path.islink(p):
                    continue
                b = st.st_blocks * 512
                if b < minimo:
                    continue
                if len(h) < n:
                    heapq.heappush(h, (b, p, st.st_mtime))
                elif b > h[0][0]:
                    heapq.heapreplace(h, (b, p, st.st_mtime))
    return [dict(caminho=p, nome=os.path.basename(p), pasta=os.path.dirname(p), bytes=b, data=t, marcado=False)
            for b, p, t in sorted(h, reverse=True)]


def instaladores(dias=3):
    l = []
    pastas = [HOME] + [os.path.join(HOME, x) for x in ('Downloads', 'Transferências', 'Área de trabalho', 'Desktop', 'Documentos')]
    vistos = set()
    agora = time.time()
    for raiz in pastas:
        if not os.path.isdir(raiz):
            continue
        prof = 0 if raiz == HOME else 2
        base_n = raiz.count('/')
        for d, sub, fich in os.walk(raiz):
            if d.count('/') - base_n >= prof:
                sub[:] = []
            sub[:] = [s for s in sub if not s.startswith('.')]
            for f in fich:
                if not f.lower().endswith(INSTALADOR_EXT):
                    continue
                p = os.path.join(d, f)
                if p in vistos:
                    continue
                vistos.add(p)
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                if agora - st.st_mtime < dias * 86400:
                    continue
                nota = ''
                if f.lower().endswith('.deb'):
                    rc, out, _ = correr(['dpkg-deb', '-f', p, 'Package'], timeout=10)
                    pkg = out.strip()
                    if pkg:
                        rc2, st2, _ = correr(['dpkg-query', '-W', '--showformat=${Status}', pkg], timeout=10)
                        if 'install ok installed' in st2:
                            nota = 'já está instalado'
                l.append(dict(caminho=p, nome=f, pasta=d, bytes=st.st_blocks * 512, data=st.st_mtime,
                              marcado=bool(nota), nota=nota))
    l.sort(key=lambda x: -x['bytes'])
    return l


def duplicados(minimo=1024 * 1024, progresso=None, parar=None):
    """Grupos de ficheiros com o mesmo conteúdo nas pastas pessoais (tamanho → início → conteúdo inteiro)."""
    por_tam = {}
    dev = os.stat(HOME).st_dev
    for raiz in _pastas_pessoais():
        for d, sub, fich in os.walk(raiz):
            sub[:] = [s for s in sub if not s.startswith('.') and s not in ('node_modules', 'target', '.git')]
            for f in fich:
                p = os.path.join(d, f)
                try:
                    st = os.lstat(p)
                except OSError:
                    continue
                if st.st_dev != dev or not os.path.isfile(p) or os.path.islink(p) or st.st_size < minimo:
                    continue
                por_tam.setdefault(st.st_size, []).append((p, st.st_ino, st.st_mtime))
    cand = [l for l in por_tam.values() if len({i for _p, i, _t in l}) > 1]

    def resumo(p, inteiro):
        h = hashlib.blake2b(digest_size=20)
        try:
            with open(p, 'rb') as fh:
                if not inteiro:
                    h.update(fh.read(65536))
                else:
                    for bloco in iter(lambda: fh.read(1 << 20), b''):
                        h.update(bloco)
        except OSError:
            return None
        return h.hexdigest()
    grupos = []
    feito = 0
    for l in cand:
        if parar and parar():
            break
        unicos = {}
        for p, ino, t in l:
            unicos.setdefault(ino, (p, t))
        l = list(unicos.values())
        for inteiro in (False, True):
            g = {}
            for p, t in l:
                k = resumo(p, inteiro)
                if k:
                    g.setdefault(k, []).append((p, t))
            l = [x for v in g.values() if len(v) > 1 for x in v]
            if not inteiro:
                continue
            for v in g.values():
                if len(v) > 1:
                    v.sort(key=lambda x: (x[1], len(x[0])))       # o original: o mais antigo
                    tam = os.lstat(v[0][0]).st_blocks * 512
                    grupos.append(dict(bytes=tam, sobra=tam * (len(v) - 1),
                                       ficheiros=[dict(caminho=p, nome=os.path.basename(p), pasta=os.path.dirname(p),
                                                       data=t, original=(j == 0), marcado=False, bytes=tam)
                                                  for j, (p, t) in enumerate(v)]))
        feito += 1
        if progresso:
            progresso(feito, len(cand))
    grupos.sort(key=lambda g: -g['sobra'])
    return grupos


# ───────────────────────────────────────────────────────── limpar (sem senha)
def _apagar(p):
    if os.path.islink(p) or os.path.isfile(p):
        os.unlink(p)
    elif os.path.isdir(p):
        shutil.rmtree(p, ignore_errors=True)


def _dentro(p, raiz):
    rp, rr = os.path.realpath(p), os.path.realpath(raiz)
    return rp == rr or rp.startswith(rr + '/')


def limpar_cache(nomes):
    """Apaga as pastas escolhidas de ~/.cache (volta a verificar que não estão em uso e não são protegidas)."""
    livre = 0
    abertos = abertos_em(CACHE)
    saltadas = []
    for n in nomes:
        p = os.path.join(CACHE, n)
        if '/' in n or n in ('', '.', '..') or CACHE_PROTEGIDA.search(n) or not os.path.lexists(p) or not _dentro(p, CACHE):
            continue
        if any(a == p or a.startswith(p + '/') for a in abertos):
            saltadas.append(n)
            continue
        b = tamanho(p)
        _apagar(p)
        livre += b
    return livre, saltadas


def limpar_dev(ids):
    livre = 0
    for i, _nome, rel, cmd in DEV_CACHES:
        if i not in ids:
            continue
        p = os.path.join(HOME, rel)
        if not os.path.isdir(p):
            continue
        b = tamanho(p)
        if cmd and shutil.which(cmd[0]):
            correr(cmd, timeout=300)
        if os.path.isdir(p):
            _apagar(p)
        livre += b - (tamanho(p) if os.path.exists(p) else 0)
    return livre


def esvaziar_lixeiras(caminhos):
    livre = 0
    validas = set(_lixeiras())
    for t in caminhos:
        if t not in validas:
            continue
        for x in ('files', 'info', 'expunged'):
            p = os.path.join(t, x)
            if os.path.isdir(p):
                livre += tamanho(p)
                shutil.rmtree(p, ignore_errors=True)
        os.makedirs(os.path.join(t, 'files'), exist_ok=True)
        os.makedirs(os.path.join(t, 'info'), exist_ok=True)
    return livre


def limpar_orfaos(nomes):
    inst = flatpak_instalados()
    if inst is None:
        return 0
    livre = 0
    base = os.path.join(HOME, '.var/app')
    for n in nomes:
        p = os.path.join(base, n)
        if '/' in n or n in inst or not os.path.isdir(p) or not _dentro(p, base):
            continue
        livre += tamanho(p)
        _apagar(p)
    return livre


def limpar_restos_meus():
    """A parte dos restos que é da pasta pessoal (a do /etc vai pela ajuda de administrador)."""
    n = 0
    for p in restos_partidos():
        if p.startswith(HOME + '/'):
            try:
                os.unlink(p)
                n += 1
            except OSError:
                pass
    correr(['update-desktop-database', '-q', os.path.join(HOME, '.local/share/applications')])
    correr(['systemctl', '--user', 'daemon-reload'])
    return n


def para_lixeira(caminho):
    """Move para a lixeira (a norma freedesktop: a da pasta pessoal, ou a .Trash-UID do próprio disco)."""
    caminho = os.path.abspath(caminho)
    if not os.path.lexists(caminho):
        return False
    try:
        dev = os.lstat(caminho).st_dev
        if dev == os.stat(HOME).st_dev:
            t = os.path.join(HOME, '.local/share/Trash')
        else:
            ponto = caminho
            while os.path.dirname(ponto) != ponto and os.stat(os.path.dirname(ponto)).st_dev == dev:
                ponto = os.path.dirname(ponto)
            t = os.path.join(ponto, '.Trash-%d' % UID)
        os.makedirs(os.path.join(t, 'files'), exist_ok=True)
        os.makedirs(os.path.join(t, 'info'), exist_ok=True)
        base = os.path.basename(caminho)
        nome, i = base, 1
        while os.path.lexists(os.path.join(t, 'files', nome)) or os.path.lexists(os.path.join(t, 'info', nome + '.trashinfo')):
            i += 1
            r, e = os.path.splitext(base)
            nome = '%s.%d%s' % (r, i, e)
        with open(os.path.join(t, 'info', nome + '.trashinfo'), 'w', encoding='utf-8') as fh:
            fh.write('[Trash Info]\nPath=%s\nDeletionDate=%s\n' % (urllib.parse.quote(caminho), time.strftime('%Y-%m-%dT%H:%M:%S')))
        os.rename(caminho, os.path.join(t, 'files', nome))
        return True
    except OSError:
        return False


def limpeza_automatica():
    """Uma vez por semana (se o Leo ligar): o que está na lixeira há mais de 30 dias e miniaturas com mais de 90."""
    livre = 0
    agora = time.time()
    for t in _lixeiras():
        info = os.path.join(t, 'info')
        if not os.path.isdir(info):
            continue
        for f in os.listdir(info):
            if not f.endswith('.trashinfo'):
                continue
            try:
                txt = open(os.path.join(info, f), encoding='utf-8', errors='replace').read()
                m = re.search(r'^DeletionDate=(\S+)', txt, re.M)
                quando = time.mktime(time.strptime(m.group(1)[:19], '%Y-%m-%dT%H:%M:%S')) if m else agora
            except (OSError, ValueError):
                continue
            if agora - quando > 30 * 86400:
                p = os.path.join(t, 'files', f[:-len('.trashinfo')])
                livre += tamanho(p)
                _apagar(p)
                try:
                    os.unlink(os.path.join(info, f))
                except OSError:
                    pass
    mini = os.path.join(CACHE, 'thumbnails')
    if os.path.isdir(mini):
        for d, _s, fich in os.walk(mini):
            for f in fich:
                p = os.path.join(d, f)
                try:
                    st = os.lstat(p)
                    if agora - st.st_atime > 90 * 86400 and agora - st.st_mtime > 90 * 86400:
                        livre += st.st_blocks * 512
                        os.unlink(p)
                except OSError:
                    pass
    return livre


# ───────────────────────────────────────────────────────── linha de comandos (testes e o temporizador semanal)
if __name__ == '__main__':
    a = sys.argv[1:] or ['discos']
    if a[0] == '--limpeza-automatica':
        b = limpeza_automatica()
        print('limpeza automática: %s' % legivel(b))
        sys.exit(0)
    r = {'discos': lambda: discos(), 'analisar': lambda: analisar(a[1] if len(a) > 1 else '/'),
         'ferramentas': lambda: ferramentas(), 'grandes': lambda: grandes(), 'instaladores': lambda: instaladores(),
         'duplicados': lambda: duplicados(), 'antes': lambda: antes_velhos(), 'saude': lambda: saude(a[1]),
         'restos': lambda: restos_partidos()}[a[0]]()
    json.dump(r, sys.stdout, ensure_ascii=False, indent=1, default=str)
    print()
