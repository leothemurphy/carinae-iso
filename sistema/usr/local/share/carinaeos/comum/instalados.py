# CarinaeOS - os aplicativos instalados, de todas as origens, num só lugar (como o "Aplicativos
# instalados" do Windows): Flathub, Debian, AppImage, apps Electron, programas do Windows (Bottles),
# o que a Órbita/o instalador põem (AppImages, programas, sites), apps Pake, apps do Chrome e
# atalhos que ficaram sem programa (fantasmas).
# Usado pelas Configurações (página Aplicativos) e pelo comando carinaeos-desinstalar.
# Desde 13/12/2026: também os programas sem janela (serviços, ferramentas de .deb de fora) e desinstalar SEM
# RASTROS: o programa, as configurações e dados dele na pasta pessoal, as peças que vieram só por ele, o ícone
# na Dock e o recibo da instalação (recibos.py). Antes de confirmar, a prévia diz exatamente o que vai sair.
import configparser
import glob
import json
import os
import re
import shutil
import subprocess

try:
    import recibos
except ImportError:
    recibos = None

HOME = os.path.expanduser('~')
REMOVER = '/usr/lib/carinaeos/remover-pacote'       # pkexec: tira um .deb sem rastros (ou só peças: --pecas)
CACHE_FORA = os.path.join(HOME, '.cache/carinaeos/pacotes-de-fora.json')
APPS_USUARIO = os.path.join(HOME, '.local/share/applications')
PASTA_APPS = os.path.join(HOME, 'Aplicativos')
PASTA_CARINAE = os.path.join(HOME, '.local/share/carinaeos/aplicativos')   # o carinae-instalar põe aqui
PASTA_SITES = os.path.join(HOME, '.local/share/carinaeos/sites')
PASTA_PAKE = os.path.join(HOME, '.local/share/Pake/apps')
PASTA_WINDOWS = os.path.join(HOME, '.local/share/carinaeos/windows')   # as «caixas» do Wine (carinae-instalar)
ICONES_CHROME = os.path.join(HOME, '.var/app/com.google.Chrome/data/icons')
BOTTLES = 'com.usebottles.bottles'
# o que é o próprio sistema: nunca se oferece para remover
PROTEGIDOS = re.compile(r'^(carinaeos.*|plasma.*|kwin.*|sddm.*|systemsettings|dolphin|konsole|kio.*|kde.*|libkf.*|'
                        r'xdg-desktop-portal.*|flatpak|apt|dpkg|calamares.*|plymouth.*|network-manager.*|pipewire.*|'
                        r'wireplumber|polkit.*|systemd.*|udisks2|kscreen|powerdevil|bluedevil|breeze.*|'
                        r'khelpcenter|kinfocenter|kmenuedit|discover|plasma-discover.*|picom)$')


def _cmd(args, timeout=20):
    # o apt em português escreve «Instalado:/Candidato:»: lê-se sempre a versão inglesa (a que o código entende)
    env = dict(os.environ, LC_ALL='C') if args and args[0].startswith('apt') else None
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout, env=env).stdout
    except Exception:
        return ''


def _desktop(caminho):
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    try:
        cp.read(caminho, encoding='utf-8')
        return dict(cp['Desktop Entry'])
    except Exception:
        return {}


def _tam_pasta(p):
    total = 0
    for raiz, _, arqs in os.walk(p):
        for a in arqs:
            try:
                total += os.lstat(os.path.join(raiz, a)).st_size
            except OSError:
                pass
    return total


def _bytes(txt):
    """'1,2 GB' / '512.0 MB' (flatpak) -> bytes."""
    m = re.match(r'([\d.,]+)\s*([kKMGT]?)i?B', (txt or '').strip())
    if not m:
        return 0
    n = float(m.group(1).replace(',', '.'))
    return int(n * {'': 1, 'k': 1e3, 'K': 1e3, 'M': 1e6, 'G': 1e9, 'T': 1e12}[m.group(2)])


def _mtime(p):
    try:
        return int(os.stat(p).st_mtime)
    except OSError:
        return 0


def _programa(d):
    """O executável do Exec (sem "env VAR=…" nem aspas); '' se não der para saber."""
    import shlex
    try:
        partes = shlex.split(d.get('TryExec') or d.get('Exec', ''))
    except ValueError:
        return ''
    while partes and (partes[0] == 'env' or ('=' in partes[0] and not partes[0].startswith('/'))):
        partes.pop(0)
    return partes[0] if partes else ''


def _existe(prog):
    if not prog:
        return True          # sem Exec claro: não se trata como fantasma
    if prog.startswith('/'):
        return os.path.exists(prog)
    return shutil.which(prog) is not None


def _dentro(p, pasta):
    p, pasta = os.path.realpath(p or ''), os.path.realpath(pasta)
    return p.startswith(pasta + os.sep)


def _visivel(d):
    return (d.get('Type', 'Application') == 'Application' and d.get('NoDisplay', 'false').lower() != 'true'
            and d.get('Hidden', 'false').lower() != 'true' and d.get('Name'))


def flatpak():
    res = []
    for linha in _cmd(['flatpak', 'list', '--app', '--columns=application,name,version,size,installation']).splitlines():
        p = linha.split('\t')
        if len(p) < 5:
            continue
        ident, nome, versao, tam, onde = p[:5]
        base = '/var/lib/flatpak' if onde == 'system' else os.path.join(HOME, '.local/share/flatpak')
        res.append(dict(id='flatpak:%s:%s' % (onde, ident), nome=nome or ident, icone=ident, origem='Flathub',
                        versao=versao, tamanho=_bytes(tam), data=_mtime(os.path.join(base, 'app', ident, 'current')),
                        removivel=True, detalhe=ident))
        nomes = {nome or ident}
        for f in sorted((glob.glob(os.path.join(base, 'exports/share/applications', ident + '.desktop'))
                        + glob.glob(os.path.join(base, 'exports/share/applications', ident + '.*.desktop')))):
            d = _desktop(f)
            if _visivel(d) and d['Name'] not in nomes:
                nomes.add(d['Name'])
                res.append(dict(id='flatpak:%s:%s@%s' % (onde, ident, os.path.basename(f)), nome=d['Name'],
                                icone=d.get('Icon', ident), origem='Flathub', versao=versao, tamanho=0,
                                data=_mtime(os.path.join(base, 'app', ident, 'current')), removivel=True, detalhe=ident))
    return res


def _sobrepostos():
    """Os .desktop que o CarinaeOS reescreve (nomes em português, escondidos) em /usr/local."""
    d = {}
    for f in glob.glob('/usr/local/share/applications/*.desktop'):
        d[os.path.basename(f)] = _desktop(f)
    return d


def debian():
    sob = _sobrepostos()
    arquivos = {}
    soltos = [f for f in glob.glob('/usr/local/share/applications/*.desktop')
              if not os.path.basename(f).startswith('carinae') and not os.path.exists('/usr/share/applications/' + os.path.basename(f))]
    for f in glob.glob('/usr/share/applications/*.desktop') + soltos:
        b = os.path.basename(f)
        meu = os.path.join(APPS_USUARIO, b)
        d = _desktop(meu) if os.path.isfile(meu) else (sob.get(b) or _desktop(f))
        if f.startswith('/usr/local/'):
            d = _desktop(meu) if os.path.isfile(meu) else _desktop(f)
        if _visivel(d):
            arquivos[f] = d
    if not arquivos:
        return []
    pacote = {}
    for linha in _cmd(['dpkg-query', '-S'] + list(arquivos), 30).splitlines():
        if ': ' in linha:
            pk, cam = linha.split(': ', 1)
            pacote[cam.strip()] = pk.split(':')[0].split(',')[0].strip()
    info = {}
    nomes = sorted(set(pacote.values()))
    for linha in _cmd(['dpkg-query', '-W', '-f=${Package}\t${Installed-Size}\t${Version}\n'] + nomes, 30).splitlines():
        p = linha.split('\t')
        if len(p) == 3:
            info[p[0]] = (int(p[1] or 0) * 1024, p[2])
    res, vistos = [], set()
    for f, d in sorted(arquivos.items()):
        pk = pacote.get(f)
        if not pk:
            # posto à mão (sem pacote): sai do lançador escondendo o atalho só para esta pessoa
            # (os do próprio CarinaeOS — carinae*, ou que abrem um programa carinae* — não saem)
            nosso = os.path.basename(f).startswith('carinae') or os.path.basename(_programa(d)).startswith('carinae')
            res.append(dict(id='sistema:' + os.path.basename(f), nome=d.get('Name'), icone=d.get('Icon', ''),
                            origem='CarinaeOS' if nosso else 'Atalho do sistema', versao='', tamanho=0, data=_mtime(f),
                            removivel=not nosso, detalhe=f))
            continue
        # um pacote com vários atalhos aparece com cada um dos nomes (todos desinstalam o mesmo pacote)
        ident = 'deb:%s' % pk if pk not in vistos else 'deb:%s@%s' % (pk, os.path.basename(f))
        vistos.add(pk)
        tam, ver = info.get(pk, (0, ''))
        res.append(dict(id=ident, nome=d.get('Name'), icone=d.get('Icon', ''), origem='Debian', versao=ver,
                        tamanho=tam, data=_mtime('/var/lib/dpkg/info/%s.list' % pk) or _mtime('/var/lib/dpkg/info/%s:amd64.list' % pk),
                        removivel=not PROTEGIDOS.match(pk), detalhe=pk))
    return res


def locais():
    """Tudo o que está em ~/.local/share/applications: AppImages, apps Electron, programas do Windows,
    o que a Órbita instalou, apps Pake e do Chrome, e atalhos cujo programa já não existe (fantasmas)."""
    res = []
    if os.path.isdir(os.path.join(APPS_USUARIO, 'wine')) and shutil.which('carinae-instalar'):
        # atalhos crus do Wine para programas das caixas do CarinaeOS: passam a ser do CarinaeOS (e aparecem aqui)
        _cmd(['carinae-instalar', '--arrumar-windows'], 120)
    outros = ['/usr/share/applications', '/usr/local/share/applications', '/var/lib/flatpak/exports/share/applications',
              os.path.join(HOME, '.local/share/flatpak/exports/share/applications')]
    for f in glob.glob(os.path.join(APPS_USUARIO, '*.desktop')):
        b = os.path.basename(f)
        d = _desktop(f)
        if not d.get('Name'):
            continue
        if any(os.path.exists(os.path.join(o, b)) for o in outros):
            continue          # só muda um app do sistema ou do Flathub: esse já aparece pela origem dele
        if b.startswith(('carinae-appimage-', 'carinae-programa-', 'carinae-site-')):
            # o que a Órbita e o carinae-instalar instalaram
            alvo = d.get('X-CarinaeOS-AppImage') or d.get('X-CarinaeOS-Programa') or ''
            if b.startswith('carinae-site-'):
                origem, tam = 'Site', 0
            elif b.startswith('carinae-programa-'):
                pasta = os.path.dirname(alvo)
                origem, tam = 'Programa', _tam_pasta(pasta) if _dentro(pasta, PASTA_CARINAE) else 0
            else:
                origem, tam = 'AppImage', os.path.getsize(alvo) if os.path.isfile(alvo) else 0
            res.append(dict(id='carinae:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem=origem, versao='',
                            tamanho=tam, data=_mtime(alvo or f), removivel=True, detalhe=alvo or d.get('X-CarinaeOS-Site', '')))
        elif b.startswith('appimage-') or d.get('X-CarinaeOS-AppImage'):
            m = re.match(r'"([^"]+)"|(\S+)', d.get('Exec', ''))
            arq = (m.group(1) or m.group(2)) if m else ''
            res.append(dict(id='appimage:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem='AppImage', versao='',
                            tamanho=os.path.getsize(arq) if os.path.isfile(arq) else 0, data=_mtime(arq or f),
                            removivel=True, detalhe=arq))
        elif b.startswith('carinaeos-electron-') or d.get('X-CarinaeOS-Electron'):
            pasta = d.get('X-CarinaeOS-Electron') or ''
            if not os.path.isdir(pasta):
                m = re.match(r'"([^"]+)"', d.get('Exec', ''))
                pasta = os.path.dirname(m.group(1)) if m else ''
            res.append(dict(id='electron:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem='Aplicativo', versao='',
                            tamanho=_tam_pasta(pasta) if pasta.startswith(PASTA_APPS) else 0, data=_mtime(pasta or f),
                            removivel=True, detalhe=pasta))
        elif b.startswith('com.pake.'):
            m = re.match(r'"([^"]+)"|(\S+)', d.get('Exec', ''))
            exe = (m.group(1) or m.group(2)) if m else ''
            pasta = os.path.join(PASTA_PAKE, b[:-len('.desktop')])
            res.append(dict(id='pake:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem='Aplicativo (site)', versao='',
                            tamanho=_tam_pasta(pasta) if os.path.isdir(pasta) else 0, data=_mtime(exe or f),
                            removivel=True, detalhe=pasta))
        elif b.startswith('com.google.Chrome.flextop.'):
            chrome = any(os.path.isdir(os.path.join(r, 'com.google.Chrome')) for r in
                         ('/var/lib/flatpak/app', os.path.join(HOME, '.local/share/flatpak/app'))) or bool(shutil.which('google-chrome'))
            res.append(dict(id='chromeapp:' + b, nome=d['Name'], icone=d.get('Icon', ''), versao='',
                            origem='App do Chrome' if chrome else 'Atalho sem programa',
                            tamanho=0, data=_mtime(f), removivel=True, detalhe=''))
        elif b.startswith('carinae-windows-'):
            # um programa do Windows instalado pelo carinae-instalar: a caixa dele tem tudo
            pfx = d.get('X-CarinaeOS-Windows', '')
            res.append(dict(id='carinaewin:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem='Windows', versao='',
                            tamanho=_tam_pasta(pfx) if _dentro(pfx, PASTA_WINDOWS) else 0, data=_mtime(pfx or f),
                            removivel=True, detalhe=pfx))
        elif b.startswith('carinaeos-windows-'):
            m = re.search(r'-b "([^"]+)"', d.get('Exec', ''))
            res.append(dict(id='windows:' + b, nome=d['Name'], icone=d.get('Icon', ''), origem='Windows', versao='',
                            tamanho=0, data=_mtime(f), removivel=True, detalhe=m.group(1) if m else ''))
        elif _visivel(d):
            # qualquer outro atalho que está no lançador (feito à mão, ou cujo programa já não existe)
            res.append(dict(id='atalho:' + b, nome=d['Name'], icone=d.get('Icon', ''),
                            origem='Atalho' if _existe(_programa(d)) else 'Atalho sem programa',
                            versao='', tamanho=0, data=_mtime(f), removivel=True, detalhe=_programa(d)))
    return res


# nunca aparecem como "programa sem janela", venham de onde vierem: são o arranque, o núcleo e os controladores
SISTEMA_SEMPRE = re.compile(r'^(linux-(image|headers|modules|kbuild|compiler).*|firmware-.*|.*-firmware|nvidia.*|libnvidia.*|'
                            r'grub.*|shim.*|.*-dkms|dkms|intel-microcode|amd64-microcode|evdi.*|displaylink.*|'
                            r'xserver-xorg.*|mesa.*|libgl.*|libegl.*|libvulkan.*|wayland.*|wlroots.*|libwlroots.*)$')


def _origens_fora(pacotes):
    """Dos pacotes dados, os que NÃO vêm do Debian (de um site, de outro repositório ou de um .deb solto)."""
    out = _cmd(['apt-cache', 'policy'] + pacotes, 120)
    fora, nome, ver, atual, debian_ = [], None, None, False, False

    def fecha():
        if nome and ver and ver != '(none)' and not debian_:
            fora.append(nome)
    for l in out.splitlines():
        if l and not l.startswith(' ') and l.endswith(':'):
            fecha()
            nome, ver, atual, debian_ = l[:-1], None, False, False
            continue
        m = re.match(r'^  Installed: (\S+)', l)
        if m:
            ver = m.group(1); continue
        m = re.match(r'^ (\*\*\*| {3}) (\S+) \d+$', l)
        if m:
            atual = m.group(2) == ver; continue
        m = re.match(r'^ {8}\d+ (.+)$', l)
        if m and atual and ('debian.org' in m.group(1) or 'debian-security' in m.group(1)):
            debian_ = True
    fecha()
    return fora


def sem_janela():
    """Programas sem janela própria (serviços, ferramentas) que se instalaram de FORA do Debian, mais os que o
    carinae-instalar registou: sem isto ficavam invisíveis e não havia como os desinstalar (ex.: um .deb que só
    traz um serviço). Guardado em cache até o sistema de pacotes mudar."""
    try:
        chave = os.stat('/var/lib/dpkg/status').st_mtime
    except OSError:
        return []
    try:
        with open(CACHE_FORA, encoding='utf-8') as f:
            c = json.load(f)
        if c.get('chave') == chave:
            return c['apps']
    except (OSError, ValueError, KeyError):
        pass
    manuais = [p.split(':')[0] for p in _cmd(['apt-mark', 'showmanual'], 60).split()]
    candidatos = set(_origens_fora(manuais)) if manuais else set()
    if recibos:
        candidatos |= {r['pacote'] for r in recibos.todos() if r.get('tipo') == 'deb' and r.get('pacote')}
    apps = []
    for pk in sorted(candidatos):
        if PROTEGIDOS.match(pk) or pk.startswith('carinae') or SISTEMA_SEMPRE.match(pk):
            continue
        info = _cmd(['dpkg-query', '-W', '-f=${Installed-Size}\t${Version}\t${binary:Summary}\t${Maintainer}', pk]).split('\t')
        if len(info) > 3 and re.search(r'debian\.org|@debian', info[3], re.I):
            continue          # é do Debian (uma versão antiga que já saiu dos repositórios, p. ex. um núcleo)
        lista = _cmd(['dpkg', '-L', pk], 30).splitlines()
        if not lista:
            continue                                       # já não está instalado
        if any(f.startswith('/usr/share/applications/') and f.endswith('.desktop') and _visivel(_desktop(f)) for f in lista):
            continue                                       # tem janela: já aparece pela origem Debian
        servicos = sorted({os.path.basename(f) for f in lista
                           if re.match(r'^/(usr/)?lib/systemd/(system|user)/[^/]+\.(service|timer|socket)$', f)})
        apps.append(dict(id='deb:' + pk, nome=pk, icone='application-x-executable', origem='Debian',
                         versao=info[1] if len(info) > 1 else '', tamanho=int(info[0] or 0) * 1024 if info[0].isdigit() else 0,
                         data=_mtime('/var/lib/dpkg/info/%s.list' % pk) or _mtime('/var/lib/dpkg/info/%s:amd64.list' % pk),
                         removivel=True, detalhe=pk, semJanela=True,
                         resumo=(info[2] if len(info) > 2 else '') + (' · serviços: ' + ', '.join(servicos) if servicos else '')))
    try:
        os.makedirs(os.path.dirname(CACHE_FORA), exist_ok=True)
        with open(CACHE_FORA + '.tmp', 'w', encoding='utf-8') as f:
            json.dump(dict(chave=chave, apps=apps), f, ensure_ascii=False)
        os.replace(CACHE_FORA + '.tmp', CACHE_FORA)
    except OSError:
        pass
    return apps


def scripts():
    """Programas instalados por um instalador de fabricante (.sh/.run), pelo recibo que o carinae-instalar fez."""
    res = []
    for r in (recibos.todos() if recibos else []):
        if r.get('tipo') != 'script':
            continue
        desks = [d for d in r.get('desktops', []) if os.path.isfile(d)]
        e = _desktop(desks[0]) if desks else {}
        meus = [p for p in r.get('ficheiros', []) if p.startswith(HOME + os.sep) and os.path.lexists(p)]
        res.append(dict(id='script:' + r['id'].split(':', 1)[-1], nome=r.get('nome') or e.get('Name', '?'),
                        icone=e.get('Icon', 'application-x-executable'), origem='Apps', versao='',
                        tamanho=sum(_tam(p) for p in meus), data=r.get('data', 0), removivel=True,
                        detalhe=r.get('origem', ''), semJanela=not desks, resumo=r.get('resumo', ''),
                        _recibo=r['id'], _desktops=[os.path.basename(d) for d in desks],
                        _pacotes=r.get('pacotes_script', [])))
    return res


def listar():
    sc = scripts()
    deles = {d for a in sc for d in a['_desktops']}
    pk_deles = {p for a in sc for p in a['_pacotes']}
    def desk_seguro(a):
        try:
            return os.path.basename(_desktop_do(a) or '')
        except Exception:
            return ''
    todos = flatpak() + debian() + locais()
    res = [a for a in todos if a['detalhe'] not in pk_deles and (not deles or desk_seguro(a) not in deles)]
    ja = {a['detalhe'] for a in res if a['id'].startswith('deb:')}
    res += [a for a in sem_janela() if a['detalhe'] not in ja and a['detalhe'] not in pk_deles]
    res += sc
    for a in res:
        for k in [k for k in a if k.startswith('_')]:
            del a[k]
    res.sort(key=lambda a: a['nome'].lower())
    return res


# ---- as configurações e dados de um app na pasta pessoal ------------------------------------------------
# nomes que nunca são "os dados de um app" (são de todos, ou do próprio sistema)
NAO_DADOS = {'config', 'local', 'cache', 'share', 'state', 'applications', 'autostart', 'icons', 'fonts', 'themes',
             'mime', 'menus', 'systemd', 'flatpak', 'pki', 'ssh', 'gnupg', 'kde', 'kde4', 'plasma', 'gtk-2.0',
             'gtk-3.0', 'gtk-4.0', 'pulse', 'pipewire', 'wireplumber', 'dconf', 'dbus', 'nvidia', 'nv', 'trash',
             'keyrings', 'recently-used', 'electron', 'java', 'python', 'node', 'npm', 'nvm', 'cargo', 'rustup',
             'android', 'wine', 'var', 'bin', 'lib', 'app', 'apps', 'data', 'desktop', 'documents', 'downloads',
             'carinaeos', 'aurora', 'gravidade', 'xdg-desktop-portal', 'fontconfig', 'qt6ct', 'kvantum',
             'user-dirs.dirs', 'mozilla', 'google-chrome', 'chromium', 'code', 'vlc', 'ibus', 'fcitx',
             'evolution', 'gvfs-metadata', 'tracker', 'baloo', 'kwalletd', 'kwallet', 'akonadi', 'thumbnails',
             # programas que só lançam outros (o Exec de muitos atalhos começa por eles)
             'python3', 'sh', 'bash', 'env', 'sudo', 'pkexec', 'xdg-open', 'gio', 'java', 'mono', 'wine64', 'flatpak',
             'snap', 'appimage', 'aplicativos', 'applications', 'programas'}
RAIZES_DADOS = ('.config', '.local/share', '.cache', '.local/state')


def _norm(x):
    return re.sub(r'[\s_]+', '-', (x or '').strip().lower())


def dados_de(nomes, exatos=()):
    """As pastas de configurações/dados deste app: ~/.config/NOME, ~/.local/share/NOME, ~/.cache/NOME,
    ~/.local/state/NOME e ~/.NOME — só com o nome EXATO do app (sem diferença de maiúsculas). 'exatos' são
    nomes que podem ser genéricos mas que se sabe serem deste app (ex.: o id de um app Pake)."""
    alvo = {_norm(n) for n in nomes if n and len(n.strip()) >= 3} - NAO_DADOS
    alvo |= {a.replace('-', '') for a in alvo if '-' in a} - NAO_DADOS
    alvo |= {_norm(n) for n in exatos if n}
    res = []
    for raiz in RAIZES_DADOS + ('',):
        pasta = os.path.join(HOME, raiz)
        try:
            entradas = os.listdir(pasta)
        except OSError:
            continue
        for n in entradas:
            if raiz == '':
                if not n.startswith('.') or n[1:] in ('config', 'local', 'cache', 'var'):
                    continue
                base = n[1:]
            else:
                base = n
            if _norm(base) in alvo:
                p = os.path.join(pasta, n)
                if os.path.isdir(p) and not os.path.islink(p):
                    res.append(p)
    return sorted(set(res))


def _nomes_do_app(app, d=None):
    """Os nomes por que as pastas deste app se podem chamar."""
    nomes = [app['nome']]
    if d:
        nomes += [d.get('StartupWMClass', ''), d.get('Name', ''), os.path.basename(_programa(d))]
    if app['id'].startswith('deb:'):
        nomes.append(app['detalhe'])
    return [n for n in nomes if n and not n.lower().startswith('carinae')]


def _desktop_do(app):
    """O .desktop de um app da lista (para tirar da Dock e saber os nomes)."""
    ident = app['id']
    t, resto = ident.split(':', 1)
    if t in ('carinae', 'appimage', 'electron', 'pake', 'chromeapp', 'atalho', 'windows', 'carinaewin'):
        return os.path.join(APPS_USUARIO, resto)
    if t == 'sistema':
        return app['detalhe']
    if t == 'script':
        r = _recibo_script(app)
        ds = [d for d in (r.get('desktops', []) if r else []) if os.path.isfile(d)]
        return ds[0] if ds else ''
    if t == 'flatpak':
        _, onde, fid = ident.split('@')[0].split(':', 2)
        base = '/var/lib/flatpak' if onde == 'system' else os.path.join(HOME, '.local/share/flatpak')
        b = ident.split('@')[1] if '@' in ident else fid + '.desktop'
        return os.path.join(base, 'exports/share/applications', b)
    if t == 'deb':
        b = resto.split('@')[1] if '@' in resto else ''
        if b:
            return os.path.join('/usr/share/applications', b)
        for f in _cmd(['dpkg', '-L', resto.split('@')[0]], 30).splitlines():
            if f.startswith('/usr/share/applications/') and f.endswith('.desktop'):
                return f
    return ''


def _recibo_script(app):
    if not recibos:
        return None
    return next((r for r in recibos.todos() if r.get('tipo') == 'script' and r['id'].split(':', 1)[-1] == app['id'].split(':', 1)[1]), None)


def _tam(p):
    return _tam_pasta(p) if os.path.isdir(p) else (os.path.getsize(p) if os.path.isfile(p) else 0)


def _legivel(n):
    for u in ('B', 'KB', 'MB', 'GB'):
        if n < 1024 or u == 'GB':
            return ('%d %s' % (n, u)) if u in ('B', 'KB') else ('%.1f %s' % (n, u)).replace('.', ',')
        n /= 1024.0


def _curto(p):
    return '~' + p[len(HOME):] if p.startswith(HOME + os.sep) else p


def o_que_sai(app):
    """Para a prévia e para desinstalar: (pastas de dados, recibo, .desktop)."""
    desk = _desktop_do(app)
    d = _desktop(desk) if desk and os.path.isfile(desk) else {}
    r = None
    if recibos and app['id'].startswith('script:'):
        r = _recibo_script(app)
    elif recibos:
        r = recibos.de(desktop=desk, pacote=app['detalhe'] if app['id'].startswith('deb:') else '',
                       flatpak=app['detalhe'] if app['id'].startswith('flatpak:') else '')
    tipo = app['id'].split(':', 1)[0]
    if tipo in ('flatpak', 'sistema', 'atalho', 'chromeapp', 'windows', 'carinaewin', 'script'):
        dados = []                    # Flatpak: --delete-data; atalhos: o programa fica, os dados dele também
    else:
        exatos = [os.path.basename(desk)[:-8]] if tipo == 'pake' and desk.endswith('.desktop') else []
        dados = dados_de(_nomes_do_app(app, d) + ([r.get('nome', '')] if r else []), exatos)
    return dados, r, desk



# ---- desinstalar ---------------------------------------------------------------------------------------
def simular_debian(pacote):
    """O que o apt removeria junto: (peças do próprio app, outros pacotes que bloqueiam)."""
    if not re.fullmatch(r'[a-z0-9][a-z0-9+.-]*', pacote or ''):
        return None
    saida = _cmd(['apt-get', '-s', 'remove', pacote], 60)
    junto = [l.split()[1] for l in saida.splitlines() if l.startswith('Remv ') and l.split()[1] != pacote]
    proprios = [p for p in junto if p.startswith(pacote + '-')]       # traduções e complementos do app
    return proprios, [p for p in junto if p not in proprios]


def _pecas_que_saem(pacote):
    """Simulação (sem senha): as peças que ficam órfãs por causa deste pacote (as já órfãs antes não contam)."""
    antes = {l.split()[1] for l in _cmd(['apt-get', '-s', '-q', 'autoremove'], 120).splitlines() if l.startswith('Remv ')}
    com = {l.split()[1] for l in _cmd(['apt-get', '-s', '-q', 'purge', '--autoremove', pacote], 120).splitlines()
           if l.startswith(('Purg ', 'Remv '))}
    return sorted(com - antes - {pacote})


def previa(ident):
    """Antes de confirmar: se dá para desinstalar e, numa lista, exatamente o que vai sair."""
    p = _previa(ident)
    if p.get('pode'):
        app = next((a for a in listar() if a['id'] == ident), None)
        dados, r, desk = o_que_sai(app)
        itens = list(p.pop('itens', []))
        for x in dados:
            itens.append('Configurações e dados: %s (%s)' % (_curto(x), _legivel(_tam(x))))
        if r and r.get('pecas') and r.get('tipo') in ('appimage', 'programa'):
            em_uso = recibos.pecas_em_uso(r['id'])
            livres = [x for x in r['pecas'] if x not in em_uso]
            if livres:
                itens.append('Peças do sistema que vieram para ele abrir (se já ninguém as usar): %s' % ', '.join(livres))
        if desk and not ident.startswith('sistema:'):
            itens.append('O ícone na Dock e no lançador')
        p['itens'] = itens
        p['dados'] = bool(dados) or ident.startswith('flatpak:')
    return p


def _previa(ident):
    app = next((a for a in listar() if a['id'] == ident), None)
    if not app:
        return dict(pode=False, mensagem='Este aplicativo já não está instalado.')
    if not app['removivel']:
        return dict(pode=False, mensagem='%s faz parte do CarinaeOS e não pode ser desinstalado.' % app['nome'])
    if ident.startswith('deb:'):
        r = simular_debian(app['detalhe'])
        if r is None:
            return dict(pode=False, mensagem='Nome de pacote inválido.')
        proprios, outros = r
        if outros:
            return dict(pode=False, mensagem='Não dá para desinstalar %s sozinho: outras partes do sistema dependem dele (%s).'
                        % (app['nome'], ', '.join(outros[:5]) + ('…' if len(outros) > 5 else '')))
        itens = ['O programa (pacote %s%s) e as configurações dele no sistema'
                 % (app['detalhe'], (', ' + _legivel(app['tamanho'])) if app['tamanho'] else '')]
        pecas = _pecas_que_saem(app['detalhe'])
        if pecas:
            itens.append('Peças que vieram só por causa dele: %s' % ', '.join(pecas[:12]) + ('…' if len(pecas) > 12 else ''))
        if app.get('semJanela') and app.get('resumo'):
            itens.insert(0, 'O que é: %s' % app['resumo'])
        return dict(pode=True, mensagem='', itens=itens)
    if ident.startswith('windows:'):
        return dict(pode=True, mensagem='O atalho sai do Launchpad e abre-se o desinstalador do Wine para apagar os arquivos do programa.')
    if ident.startswith('flatpak:'):
        return dict(pode=True, mensagem='', itens=['O programa (%s%s)' % (app['detalhe'], (', ' + _legivel(app['tamanho'])) if app['tamanho'] else ''),
                                                  'Componentes do Flatpak que deixarem de ser usados'])
    if ident.startswith('sistema:'):
        return dict(pode=True, mensagem='Este atalho não veio de um pacote: sai do lançador (o arquivo %s fica).' % app['detalhe'])
    if ident.startswith('atalho:') and app['origem'] == 'Atalho':
        return dict(pode=True, mensagem='Sai do lançador o atalho de %s (o programa %s não é apagado).' % (app['nome'], app['detalhe']))
    if ident.startswith('script:'):
        r = _recibo_script(app)
        if not r:
            return dict(pode=False, mensagem='Não encontrei o registo desta instalação.')
        fs = r.get('ficheiros', [])
        meus = [p for p in fs if p.startswith(HOME + os.sep)]
        sistema = [p for p in fs if not p.startswith(HOME + os.sep)]
        itens = ['O que o instalador pôs na sua pasta: ' + ', '.join('%s (%s)' % (_curto(p), _legivel(_tam(p))) for p in meus[:8])
                 + ('…' if len(meus) > 8 else '')] if meus else []
        if sistema:
            itens.append('O que pôs no sistema (pede a senha): ' + ', '.join(sistema[:8]) + ('…' if len(sistema) > 8 else ''))
        if r.get('unidades'):
            itens.append('Serviços que ele ligou (param e saem): ' + ', '.join(r['unidades']))
        if r.get('pacotes_script'):
            itens.append('Pacotes que ele instalou: ' + ', '.join(r['pacotes_script']))
        return dict(pode=True, mensagem='Instalado pelo instalador do fabricante; o registo diz tudo o que ele pôs.',
                    itens=itens)
    if ident.startswith('carinaewin:'):
        outros = [a['nome'] for a in listar() if a['id'].startswith('carinaewin:') and a['detalhe'] == app['detalhe']
                  and a['id'] != ident]
        return dict(pode=True, mensagem='', itens=[
            'A caixa do Windows com o programa e tudo o que ele lá guardou: %s (%s)' % (_curto(app['detalhe']), _legivel(app['tamanho']))]
            + (['Os outros atalhos da mesma caixa: %s' % ', '.join(outros)] if outros else []))
    if app['detalhe'] and os.path.exists(app['detalhe']) and ident.startswith(('carinae:', 'appimage:', 'electron:', 'pake:')):
        return dict(pode=True, mensagem='', itens=['O programa: %s (%s)' % (_curto(app['detalhe']), _legivel(_tam(app['detalhe'])))])
    return dict(pode=True, mensagem='')


def _limpar_atalho(desktop, *extras):
    for p in (desktop,) + extras:
        try:
            if p and os.path.isfile(p):
                os.remove(p)
        except OSError:
            pass
    _cmd(['update-desktop-database', APPS_USUARIO])
    _cmd(['kbuildsycoca6'], 60)


def desinstalar(ident, apagar_dados=True):
    """Devolve (ok, mensagem). Tira o app e, depois, o que ficava para trás: as configurações e dados dele (se
    apagar_dados), as peças do sistema que só ele usava, o ícone na Dock e o recibo."""
    app = next((a for a in listar() if a['id'] == ident), None)
    if not app or not app['removivel']:
        return False, 'Este aplicativo não pode ser desinstalado.'
    dados, r, desk = o_que_sai(app)                # ANTES: depois de desinstalar já não se sabe o .desktop
    ok, msg = _desinstalar(app, ident, apagar_dados)
    if not ok:
        return ok, msg
    restos = []
    if apagar_dados:
        for p in dados:
            real = os.path.realpath(p)
            if real.startswith(HOME + os.sep) and any(real.startswith(os.path.join(HOME, x) + os.sep) or
                                                     os.path.dirname(real) == HOME for x in RAIZES_DADOS):
                shutil.rmtree(real, ignore_errors=True)
                if os.path.exists(real):
                    restos.append(_curto(real))
    if desk and not ident.startswith('sistema:'):
        _cmd(['carinaeos-dock-adicionar', '--tirar', desk])
    if r and os.path.exists(r.get('_ficheiro', '')):     # (a Órbita/o instalador podem já o ter tratado)
        pecas = [x for x in r.get('pecas', []) if x not in recibos.pecas_em_uso(r['id'])]
        if pecas and r.get('tipo') in ('appimage', 'programa'):
            _cmd(['pkexec', REMOVER, '--pecas'] + pecas, 1800)
        recibos.apagar(r)
    try:
        os.remove(CACHE_FORA)                       # a lista dos sem janela muda
    except OSError:
        pass
    if restos:
        msg += ' (não consegui apagar: %s)' % ', '.join(restos)
    return ok, msg


def _desinstalar(app, ident, apagar_dados):
    tipo = ident.split(':', 1)[0]
    if tipo == 'sistema':
        # não é de nenhum pacote: o atalho fica escondido para esta pessoa (sem mexer no sistema)
        b = ident.split(':', 1)[1]
        os.makedirs(APPS_USUARIO, exist_ok=True)
        meu = os.path.join(APPS_USUARIO, b)
        if os.path.isfile(meu):
            os.replace(meu, meu + '.antes-escondido')
        with open(meu, 'w', encoding='utf-8') as h:
            h.write('[Desktop Entry]\nType=Application\nName=%s\nNoDisplay=true\nHidden=true\n'
                    '# CarinaeOS: escondido em Configurações › Aplicativos (apague este arquivo para o voltar a ver)\n' % app['nome'])
        _limpar_atalho('')
        return True, '%s saiu do lançador.' % app['nome']
    if tipo == 'flatpak':
        _, onde, fid = ident.split('@')[0].split(':', 2)
        args = ['flatpak', 'uninstall', '--' + onde, '-y', '--noninteractive'] + (['--delete-data'] if apagar_dados else []) + [fid]
        r = subprocess.run(args, capture_output=True, text=True, timeout=600)
        if r.returncode != 0:
            return False, ((r.stderr or r.stdout).strip().splitlines() or ['erro'])[-1]
        # os componentes (runtimes) que só ele usava
        subprocess.run(['flatpak', 'uninstall', '--' + onde, '--unused', '-y', '--noninteractive'],
                       capture_output=True, text=True, timeout=600)
        return True, '%s foi desinstalado.' % app['nome']
    if tipo == 'deb':
        pk = app['detalhe']
        p = _previa(ident)
        if not p['pode']:
            return False, p['mensagem']
        r = subprocess.run(['pkexec', REMOVER, pk], capture_output=True, text=True, timeout=1900)
        res = {}
        for linha in (r.stdout or '').splitlines():
            if linha.startswith('RESULTADO '):
                try:
                    res = json.loads(linha[10:])
                except ValueError:
                    pass
        if not res.get('ok'):
            if r.returncode in (126, 127) and not res:
                return False, 'Cancelado (a senha não foi confirmada).'
            return False, res.get('erro') or ((r.stderr or r.stdout).strip().splitlines() or ['não foi possível'])[-1]
        junto = [x for x in res.get('removidos', []) if x != pk]
        return True, '%s foi desinstalado%s.' % (app['nome'], (' (e %d peças que eram só dele)' % len(junto)) if junto else '')
    desktop = os.path.join(APPS_USUARIO, ident.split(':', 1)[1])
    d = _desktop(desktop)
    icone = d.get('Icon', '')
    icone = icone if icone.startswith(os.path.join(HOME, '.local/share/icons')) else ''
    if tipo == 'appimage':
        arq = app['detalhe']
        if arq.startswith(PASTA_APPS + os.sep) and os.path.isfile(arq):
            os.remove(arq)
        _limpar_atalho(desktop, icone)
        return True, '%s foi desinstalado.' % app['nome']
    if tipo == 'electron':
        pasta = app['detalhe']
        if pasta.startswith(PASTA_APPS + os.sep) and os.path.isdir(pasta):
            shutil.rmtree(pasta, ignore_errors=True)
        _limpar_atalho(desktop, icone)
        return True, '%s foi desinstalado.' % app['nome']
    if tipo == 'carinae':
        # o próprio instalador sabe o que pôs (AppImage, pasta do programa, ícone do site)
        r = subprocess.run(['carinae-instalar', '--loja', '--remover-appimage', desktop], capture_output=True, text=True, timeout=120)
        if os.path.exists(desktop):
            return False, ((r.stderr or r.stdout).strip().splitlines() or ['não foi possível remover'])[-1]
        _limpar_atalho(desktop)
        return True, '%s foi desinstalado.' % app['nome']
    if tipo == 'pake':
        pasta = app['detalhe']
        if _dentro(pasta, PASTA_PAKE) and os.path.isdir(pasta):
            shutil.rmtree(pasta, ignore_errors=True)
        _limpar_atalho(desktop)
        return True, '%s foi desinstalado.' % app['nome']
    if tipo == 'chromeapp':
        ic = d.get('Icon', '')
        _limpar_atalho(desktop, ic if _dentro(ic, ICONES_CHROME) else '')
        return True, '%s foi removido (para o apagar também do Chrome: chrome://apps).' % app['nome']
    if tipo == 'atalho':
        ic = d.get('Icon', '')
        _limpar_atalho(desktop, ic if _dentro(ic, os.path.join(HOME, '.local/share')) else '')
        return True, 'O atalho de %s foi apagado.' % app['nome']
    if tipo == 'script':
        r = _recibo_script(app)
        if not r:
            return False, 'Não encontrei o registo desta instalação.'
        fs = r.get('ficheiros', [])
        meus = [p for p in fs if p.startswith(HOME + os.sep)]
        unid_user = [u for u in r.get('unidades', []) if any(p.startswith(os.path.join(HOME, '.config/systemd/user'))
                                                              and (p.endswith(u) or os.path.isdir(p)) for p in meus)]
        for u in unid_user:
            subprocess.run(['systemctl', '--user', 'disable', '--now', u], capture_output=True, timeout=60)
        if unid_user:
            subprocess.run(['systemctl', '--user', 'daemon-reload'], capture_output=True, timeout=60)
        falhou = []
        for p in meus:
            real = os.path.realpath(p) if not os.path.islink(p) else p
            if not real.startswith(HOME + os.sep) or real.count(os.sep) <= HOME.count(os.sep):
                continue
            if os.path.isdir(real) and not os.path.islink(real):
                shutil.rmtree(real, ignore_errors=True)
            else:
                try:
                    os.remove(real)
                except OSError:
                    pass
            if os.path.lexists(real):
                falhou.append(_curto(real))
        args = (['unidade:' + u for u in r.get('unidades', []) if u not in unid_user]
                + ['caminho:' + p for p in fs if not p.startswith(HOME + os.sep)]
                + ['pacote:' + p for p in r.get('pacotes_script', [])])
        if args:
            rr = subprocess.run(['pkexec', REMOVER, '--desfazer'] + args, capture_output=True, text=True, timeout=3600)
            res = {}
            for linha in (rr.stdout or '').splitlines():
                if linha.startswith('RESULTADO '):
                    try:
                        res = json.loads(linha[10:])
                    except ValueError:
                        pass
            if not res.get('ok'):
                return False, 'A parte do sistema não foi desfeita (%s).' % (res.get('erro') or 'senha não confirmada')
            falhou += res.get('recusado', [])
        for d in r.get('desktops', []):
            _cmd(['carinaeos-dock-adicionar', '--tirar', d])
        recibos.apagar(dict(r, _ficheiro=r.get('_ficheiro')))
        if falhou:
            return True, '%s foi desinstalado, mas ficou: %s' % (app['nome'], ', '.join(falhou[:6]))
        return True, '%s foi desinstalado (tudo o que o instalador tinha posto).' % app['nome']
    if tipo == 'carinaewin':
        pfx = app['detalhe']
        if pfx and _dentro(pfx, PASTA_WINDOWS):
            subprocess.run(['wineserver', '-k'], env=dict(os.environ, WINEPREFIX=pfx), capture_output=True, timeout=60) \
                if shutil.which('wineserver') else None
            shutil.rmtree(pfx, ignore_errors=True)            # (ligações para fora, como os Documentos, não são seguidas)
            try:
                os.remove(os.path.join(PASTA_WINDOWS, '.%s.a-instalar' % os.path.basename(pfx)))
            except OSError:
                pass
        # todos os atalhos que abriam esta caixa (e os ícones que o Wine tirou do programa)
        outros = [os.path.join(APPS_USUARIO, x) for x in os.listdir(APPS_USUARIO)
                  if x.startswith('carinae-windows-') and _desktop(os.path.join(APPS_USUARIO, x)).get('X-CarinaeOS-Windows') == pfx]
        r = recibos.de(desktop=desktop) if recibos else None
        icones = [x for x in (r.get('ficheiros', []) if r else []) if _dentro(x, os.path.join(HOME, '.local/share/icons'))]
        for x in outros:
            _cmd(['carinaeos-dock-adicionar', '--tirar', x])
        _limpar_atalho(desktop, *(outros + icones))
        if os.path.exists(pfx):
            return False, 'Não consegui apagar tudo de %s (%s).' % (app['nome'], _curto(pfx))
        return True, '%s foi desinstalado (com tudo o que guardava).' % app['nome']
    if tipo == 'windows':
        # o desinstalador do próprio programa, dentro da garrafa (a janela "Adicionar/remover" do Wine)
        garrafa = app['detalhe']
        if garrafa:
            subprocess.Popen(['flatpak', 'run', '--command=bottles-cli', BOTTLES, 'run', '-b', garrafa, '-e',
                              'C:\\windows\\system32\\uninstaller.exe'], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        _limpar_atalho(desktop, icone)
        return True, 'Atalho removido; escolha %s na janela do Wine para apagar os arquivos.' % app['nome']
    return False, 'Origem desconhecida.'


if __name__ == '__main__':
    print(json.dumps(listar(), ensure_ascii=False, indent=1))
