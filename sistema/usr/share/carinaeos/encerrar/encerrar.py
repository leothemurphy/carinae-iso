#!/usr/bin/python3
# CarinaeOS - Forçar o encerramento: a lista dos aplicativos abertos, para fechar à força o que
# travou (Ctrl+Shift+Esc, como no Windows; "Forçar encerramento" do macOS).
#   carinaeos-encerrar                      abre a janela
#   carinaeos-encerrar --pid N [--app ID]   encerra já esse aplicativo (usado pela Dock)
#
# Encerrar = pedir com SIGTERM ao processo e aos filhos; quem não sair em 3 s leva SIGKILL.
# Apps Flatpak anunciam o número de processo de dentro da caixa de areia: fecham-se com "flatpak kill".
# Se nada disso servir, corta-se a ligação da janela ao servidor gráfico (xkill).
# 23/12: na sessão Wayland a lista vem da Gravidade-wl ("janelas" no socket dela), porque lá não há xprop.
# 24/12: também os que correm EM SEGUNDO PLANO (sem janela: na bandeja, serviços como o KDE Connect, o Chrome com
#        «continuar em segundo plano»…), como no Gestor de Tarefas do Windows. Um processo conta se for de um
#        aplicativo instalado (o programa de um .desktop, também os do arranque automático) ou de um Flatpak.
import configparser
import glob
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time

# as peças comuns: as do ambiente CarinaeOS (/usr/local) primeiro, as antigas só se não houver
for _c in ('/usr/share/carinaeos/comum', '/usr/local/share/carinaeos/comum'):
    if os.path.isdir(_c):
        sys.path.insert(0, _c)
CARINAE = os.environ.get('XDG_CURRENT_DESKTOP', '').startswith('CarinaeOS')

AQUI = os.path.dirname(os.path.abspath(__file__))
EU = os.getuid()
# o próprio ambiente nunca aparece na lista: encerrar a Aurora tirava a Dock e a barra do ecrã
# (/proc/N/comm só tem 15 caracteres: 'carinae-vigia-bandeja' aparece como 'carinae-vigia-b')
IGNORAR = {'plasmashell', 'kwin_x11', 'kwin_wayland', 'xembedsniproxy', 'krunner', 'carinaeos-encerrar',
           'aurora', 'carinae-shell', 'gravidade', 'carinae-wm', 'picom', 'carinae-senha', 'carinae-bloquei',
           'carinae-energia', 'carinae-vigia-b', 'startcarinae', 'aurora-wl', 'gravidade-wl', 'carinae-energia',
           'carinae-bloquei', 'carinaeos-wl-se'}


def _cmd(args, timeout=5):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout).stdout
    except Exception:
        return ''


def _proc_uid(pid):
    try:
        return os.stat('/proc/%d' % pid).st_uid
    except OSError:
        return -1


def _comm(pid):
    try:
        with open('/proc/%d/comm' % pid) as f:
            return f.read().strip()
    except OSError:
        return ''


# ---- os aplicativos que estão abertos (janelas do X11) ---------------------------------------------
def _desktops():
    """{classe da janela (minúsculas): (nome, ícone, id do .desktop)} a partir dos atalhos instalados."""
    pastas = [os.path.expanduser('~/.local/share/applications'), '/usr/local/share/applications', '/usr/share/applications',
              os.path.expanduser('~/.local/share/flatpak/exports/share/applications'), '/var/lib/flatpak/exports/share/applications']
    m = {}
    for p in reversed(pastas):
        for f in glob.glob(os.path.join(p, '*.desktop')):
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.optionxform = str
            try:
                cp.read(f, encoding='utf-8')
                d = cp['Desktop Entry']
            except Exception:
                continue
            ident = os.path.basename(f)[:-8]
            v = (d.get('Name', ident), d.get('Icon', ident), ident)
            m[ident.lower()] = v
            m.setdefault(ident.lower().rsplit('.', 1)[-1], v)      # org.kde.kcalc -> kcalc
            if d.get('StartupWMClass'):
                m[d['StartupWMClass'].lower()] = v
    return m


# processos do utilizador que nunca aparecem como «em segundo plano» (peças da sessão, não aplicativos)
SESSAO = {'dbus-daemon', 'dbus-broker', 'dbus-broker-lau', 'pipewire', 'pipewire-pulse', 'wireplumber', 'systemd',
          '(sd-pam)', 'at-spi-bus-laun', 'at-spi2-registr', 'xdg-desktop-por', 'xdg-document-po', 'xdg-permission-',
          'gvfsd', 'gvfsd-fuse', 'gvfs-udisks2-vo', 'gvfsd-metadata', 'gnome-keyring-d', 'polkit-kde-auth',
          'polkit-gnome-au', 'lxpolkit', 'xdg-user-dirs-u', 'kded6', 'kded5', 'kglobalaccel', 'ksmserver', 'Xwayland',
          'Xorg', 'xembedsniproxy', 'gmenudbusmenupr', 'ibus-daemon', 'fcitx5', 'dconf-service', 'agent', 'ssh-agent',
          'gpg-agent', 'geoclue', 'obexd', 'evolution-sourc', 'tracker-miner-f', 'baloo_file', 'xsettingsd',
          'sddm-helper', 'login', 'bash', 'sh', 'zsh', 'sudo', 'sleep'}
# os intérpretes (o «Python 3.13» do Debian e afins) não são aplicativos: os nossos apps em Python têm sempre janela
INTERPRETE = re.compile(r'^(python[0-9.]*|perl[0-9.]*|ruby[0-9.]*|node|nodejs|java|lua[0-9.]*|wish[0-9.]*|tclsh[0-9.]*)$')
PASTAS_COMUNS = ('/usr/bin', '/bin', '/usr/local/bin', '/usr/sbin', '/sbin', '/usr/games', '/usr/lib', '/usr/libexec',
                 '/usr/lib/x86_64-linux-gnu', '/usr/share')


def _programa_do_exec(linha):
    """o programa de uma linha Exec= (sem env, variáveis e argumentos)"""
    try:
        partes = shlex.split(linha)
    except ValueError:
        partes = linha.split()
    while partes and (partes[0] == 'env' or ('=' in partes[0] and not partes[0].startswith('/'))):
        partes.pop(0)
    return partes[0] if partes else ''


def _programas():
    """(por nome do programa, por pasta própria) -> (nome, ícone, id do .desktop): os aplicativos instalados e os do
    arranque automático. A «pasta própria» serve aos que se instalam em /opt/X (ex.: o Chrome, que corre como
    /opt/google/chrome/chrome mas se lança por /usr/bin/google-chrome-stable)."""
    pastas = ['/etc/xdg/autostart', os.path.expanduser('~/.config/autostart'),
              os.path.expanduser('~/.local/share/applications'), '/usr/local/share/applications', '/usr/share/applications']
    por_nome, por_pasta = {}, {}
    for p in reversed(pastas):
        for f in glob.glob(os.path.join(p, '*.desktop')):
            cp = configparser.RawConfigParser(strict=False, interpolation=None)
            cp.optionxform = str
            try:
                cp.read(f, encoding='utf-8')
                d = cp['Desktop Entry']
            except Exception:
                continue
            prog = _programa_do_exec(d.get('Exec', ''))
            if not prog or os.path.basename(prog) in ('flatpak', 'sh', 'bash', 'env', 'xdg-open') or INTERPRETE.match(os.path.basename(prog)):
                continue
            ident = os.path.basename(f)[:-8]
            if 'autostart' in p and os.path.basename(prog).startswith(('carinae', 'aurora', 'gravidade')):
                continue                                # peças da própria sessão (arranque automático do CarinaeOS)
            v = (d.get('Name', ident), d.get('Icon', ident), ident)
            caminho = prog if prog.startswith('/') else (shutil.which(prog) or '')
            for n in {os.path.basename(prog), os.path.basename(os.path.realpath(caminho)) if caminho else ''} - {''}:
                por_nome.setdefault(n[:15], v)          # /proc/N/comm só tem 15 caracteres
            if caminho:
                pasta = os.path.dirname(os.path.realpath(caminho))
                if pasta not in PASTAS_COMUNS and not pasta.startswith(('/usr/lib/', '/usr/share/')):
                    por_pasta.setdefault(pasta, v)
    return por_nome, por_pasta


def _pais():
    r = {}
    for p in glob.glob('/proc/[0-9]*/stat'):
        try:
            with open(p) as f:
                s = f.read()
            r[int(p.split('/')[2])] = int(s.rsplit(')', 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            pass
    return r


def segundo_plano(abertos):
    """Os aplicativos que correm sem janela (abertos = o que janelas() devolveu: esses não se repetem)."""
    por_nome, por_pasta = _programas()
    fps = _flatpaks()
    ja_apps = {a.get('app', '').lower() for a in abertos if a.get('app')}
    ja_fp = {a.get('flatpak') for a in abertos if a.get('flatpak')}
    pais = _pais()
    com_janela = {a['pid'] for a in abertos if a.get('pid')}

    def tem_janela_acima(pid):
        visto = 0
        while pid > 1 and visto < 64:
            if pid in com_janela:
                return True
            pid = pais.get(pid, 0)
            visto += 1
        return False

    res = {}
    for fp, pid in fps.items():
        if fp in ja_fp:
            continue
        des = _desktops()
        d = des.get(fp.lower())
        if d and d[2].lower() in ja_apps:
            continue
        res['flatpak:' + fp] = dict(chave='flatpak:' + fp, nome=d[0] if d else fp, icone=d[1] if d else fp, app=d[2] if d else fp,
                                    pid=pid, flatpak=fp, janelas=[], titulo='', segundo=True)
    fp_pids = set()
    for pid in fps.values():
        fp_pids.update(_filhos(pid))
    for pid in sorted(pais):
        if pid == os.getpid() or _proc_uid(pid) != EU or pid in fp_pids:
            continue
        comm = _comm(pid)
        if comm in IGNORAR or comm in SESSAO or INTERPRETE.match(comm):
            continue
        try:
            exe = os.readlink('/proc/%d/exe' % pid)
        except OSError:
            continue
        exe = exe.replace(' (deleted)', '')
        if exe.startswith(('/usr/local/share/carinaeos', '/usr/lib/carinaeos', '/usr/local/lib/carinaeos')):
            continue                                    # peças do próprio ambiente
        d = por_nome.get(comm) or por_nome.get(os.path.basename(exe)[:15]) or por_pasta.get(os.path.dirname(exe))
        if not d or d[2].lower() in ja_apps or tem_janela_acima(pid):
            continue
        # um só por aplicativo: o processo de cima (o pai dos outros do mesmo aplicativo)
        if pais.get(pid, 0) in res.get('app:' + d[2], {}).get('pids', set()):
            res['app:' + d[2]]['pids'].add(pid)
            continue
        a = res.setdefault('app:' + d[2], dict(chave='app:' + d[2], nome=d[0], icone=d[1], app=d[2], pid=pid, flatpak='',
                                                janelas=[], titulo='', segundo=True, pids=set()))
        a['pids'].add(pid)
    for a in res.values():
        a['pids'] = sorted(a.get('pids', ()))     # todos os processos do aplicativo (ex.: um que se separou)
    return sorted(res.values(), key=lambda a: a['nome'].lower())


def tudo():
    """os aplicativos com janela e, a seguir, os que estão em segundo plano"""
    abertos = janelas()
    fundo = segundo_plano(abertos)
    if fundo:
        fundo[0]['cabecalho'] = 'Em segundo plano'
    return abertos + fundo


def _flatpaks():
    """{app id: pid real} das instâncias Flatpak que estão a correr."""
    r = {}
    for l in _cmd(['flatpak', 'ps', '--columns=application,pid']).splitlines():
        p = l.split()
        if len(p) >= 2 and p[1].isdigit():
            r.setdefault(p[0], int(p[1]))
    return r


def _socket_gravidade():
    """o socket dos comandos da Gravidade-wl desta sessão ('' fora da sessão Wayland)."""
    run, wd = os.environ.get('XDG_RUNTIME_DIR', ''), os.environ.get('WAYLAND_DISPLAY', '')
    p = os.path.join(run, 'gravidade-wl-%s.sock' % wd) if run and wd else ''
    return p if p and os.path.exists(p) else ''


def _janelas_wayland(sock):
    """[(id, pid, app_id, título)] pela Gravidade-wl; None se ela não souber responder (versão antiga)."""
    import socket
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(3)
        s.connect(sock)
        s.sendall(b'janelas\n')
        dados = b''
        while True:
            b = s.recv(65536)
            if not b:
                break
            dados += b
        s.close()
    except OSError:
        return None
    linhas = dados.decode('utf-8', 'replace').split('\n')
    if not linhas or linhas[0].strip() != 'ok':
        return None
    r = []
    for l in linhas[1:]:
        p = l.split('\t')
        if len(p) >= 4 and p[1].isdigit():
            r.append((p[0], int(p[1]), p[2], '\t'.join(p[3:])))
    return r


def janelas():
    sock = _socket_gravidade()
    if sock:
        lista = _janelas_wayland(sock)
        if lista is not None:
            return _apps_wayland(lista)
    saida = _cmd(['xprop', '-root', '_NET_CLIENT_LIST'])
    ids = re.findall(r'0x[0-9a-f]+', saida)
    des = _desktops()
    fps = _flatpaks()
    apps = {}
    for w in ids:
        info = _cmd(['xprop', '-id', w, '_NET_WM_PID', 'WM_CLASS', '_NET_WM_NAME', '_NET_WM_WINDOW_TYPE', '_NET_WM_STATE'])
        if '_NET_WM_STATE_SKIP_TASKBAR' in info:
            continue
        tipo = re.search(r'_NET_WM_WINDOW_TYPE\(ATOM\) = (\S+)', info)
        if tipo and tipo.group(1).rstrip(',') not in ('_NET_WM_WINDOW_TYPE_NORMAL', '_NET_WM_WINDOW_TYPE_DIALOG'):
            continue
        pid = re.search(r'_NET_WM_PID\(CARDINAL\) = (\d+)', info)
        cls = re.search(r'WM_CLASS\(STRING\) = "([^"]*)", "([^"]*)"', info)
        tit = re.search(r'_NET_WM_NAME\(UTF8_STRING\) = "(.*)"', info)
        classe = (cls.group(2) if cls else '') or (cls.group(1) if cls else '')
        inst = cls.group(1) if cls else ''
        d = des.get(classe.lower()) or des.get(inst.lower())
        fp = next((a for a in fps if a.lower() in (classe.lower(), inst.lower(), (d[2] if d else '').lower())), '')
        pid = int(pid.group(1)) if pid else 0
        if fp:
            chave = 'flatpak:' + fp
        elif pid and _proc_uid(pid) == EU:
            chave = 'pid:%d' % pid
            if _comm(pid) in IGNORAR:
                continue
        else:
            chave = 'janela:' + classe
        a = apps.setdefault(chave, dict(chave=chave, nome=d[0] if d else (classe or (tit.group(1) if tit else '?')),
                                        icone=d[1] if d else (classe.lower() or 'application-x-executable'),
                                        app=d[2] if d else '', pid=pid, flatpak=fp, janelas=[], titulo=''))
        a['janelas'].append(w)
        if tit and not a['titulo']:
            a['titulo'] = tit.group(1)
    return sorted(apps.values(), key=lambda a: a['nome'].lower())


def _apps_wayland(lista):
    des = _desktops()
    fps = _flatpaks()
    apps = {}
    for ident, pid, app_id, titulo in lista:
        d = des.get(app_id.lower()) or des.get(app_id.lower().rsplit('.', 1)[-1])
        fp = next((a for a in fps if a.lower() in (app_id.lower(), (d[2] if d else '').lower())), '')
        if fp:
            chave = 'flatpak:' + fp
        elif pid and _proc_uid(pid) == EU:
            if _comm(pid) in IGNORAR or pid == os.getpid():
                continue
            chave = 'pid:%d' % pid
        else:
            continue        # de outro utilizador (ou sem processo): não se mexe
        a = apps.setdefault(chave, dict(chave=chave, nome=d[0] if d else (app_id or titulo or '?'),
                                        icone=d[1] if d else (app_id.lower() or 'application-x-executable'),
                                        app=d[2] if d else app_id, pid=pid, flatpak=fp, janelas=[], titulo=''))
        a['janelas'].append('wl:' + ident)
        if titulo and not a['titulo']:
            a['titulo'] = titulo
    return sorted(apps.values(), key=lambda a: a['nome'].lower())


# ---- encerrar ----------------------------------------------------------------------------------------
def _filhos(pid):
    pais = {}
    for p in glob.glob('/proc/[0-9]*/stat'):
        try:
            with open(p) as f:
                s = f.read()
            q = int(p.split('/')[2])
            pais.setdefault(int(s.rsplit(')', 1)[1].split()[1]), []).append(q)
        except (OSError, ValueError, IndexError):
            pass
    todos, fila = [], [pid]
    while fila:
        x = fila.pop()
        todos.append(x)
        fila += pais.get(x, [])
    return todos


def _matar_arvore(pid):
    alvo = [p for p in _filhos(pid) if p > 1 and p != os.getpid() and _proc_uid(p) == EU and _comm(p) not in IGNORAR]
    if not alvo:
        return False
    for p in alvo:
        try:
            os.kill(p, signal.SIGTERM)
        except OSError:
            pass
    for _ in range(30):
        if not any(os.path.exists('/proc/%d' % p) for p in alvo):
            return True
        time.sleep(0.1)
    for p in alvo:
        try:
            os.kill(p, signal.SIGKILL)
        except OSError:
            pass
    return True


def encerrar(a):
    """a: um item de janelas() (ou o mínimo: pid / flatpak / janelas)."""
    if a.get('flatpak'):
        subprocess.run(['flatpak', 'kill', a['flatpak']], capture_output=True, timeout=20)
        return True
    if a.get('pids'):        # em segundo plano: todos os processos de cima do aplicativo
        r = [_matar_arvore(p) for p in a['pids'] if _proc_uid(p) == EU and _comm(p) not in IGNORAR]
        return any(r)
    if a.get('pid') and _proc_uid(a['pid']) == EU and _comm(a['pid']) not in IGNORAR:
        return _matar_arvore(a['pid'])
    x11 = [w for w in a.get('janelas', []) if not str(w).startswith('wl:')]
    for w in x11:
        subprocess.run(['xkill', '-id', w], capture_output=True, timeout=5)
    return bool(x11)


def da_dock(pid, app):
    """A Dock passa o pid e o id do .desktop: procura o aplicativo certo na lista das janelas."""
    lista = janelas()
    app = (app or '').lower().replace('.desktop', '')
    a = next((x for x in lista if app and x['app'].lower() == app), None) or \
        next((x for x in lista if pid and x['pid'] == pid), None)
    if not a and pid and _proc_uid(pid) == EU:
        a = dict(nome=_comm(pid), pid=pid, janelas=[])
    if not a:
        return 1
    ok = encerrar(a)
    subprocess.run(['notify-send', '-a', 'CarinaeOS', '-i', 'process-stop',
                    ('%s foi encerrado' if ok else 'Não consegui encerrar %s') % a['nome']], capture_output=True)
    return 0 if ok else 1


if __name__ == '__main__':
    if '--pid' in sys.argv or '--app' in sys.argv:
        def arg(n):
            i = sys.argv.index(n) + 1 if n in sys.argv else 0
            return sys.argv[i] if 0 < i < len(sys.argv) and not sys.argv[i].startswith('--') else ''
        p = arg('--pid')
        sys.exit(da_dock(int(p) if p.isdigit() else 0, arg('--app')))
    if '--listar' in sys.argv:
        print(json.dumps(tudo(), ensure_ascii=False, indent=1))
        sys.exit(0)

    from base import iniciar
    from PySide6.QtCore import Property, QObject, QTimer, Signal, Slot
    import threading

    class Encerrar(QObject):
        mudou = Signal()
        _chegou = Signal(object)

        def __init__(self):
            super().__init__()
            self._apps = []
            self._msg = ''
            self._chegou.connect(self._lista)
            self._t = QTimer(self)
            self._t.setInterval(3000)
            self._t.timeout.connect(self.atualizar)
            self._t.start()
            self.atualizar()

        apps = Property('QVariantList', lambda s: s._apps, notify=mudou)
        mensagem = Property(str, lambda s: s._msg, notify=mudou)

        def _lista(self, l):
            self._apps = l
            self.mudou.emit()

        @Slot()
        def atualizar(self):
            threading.Thread(target=lambda: self._chegou.emit(tudo()), daemon=True).start()

        @Slot(str)
        def acao(self, qual):
            if CARINAE and _socket_gravidade():
                # a sessão Wayland (Gravidade-wl): o par Wayland do carinae-sessao
                cmd = {'bloquear': ['carinaeos-wl-sessao', 'bloquear'],
                       'sair': ['carinaeos-wl-sessao', 'sair'],
                       'desligar': ['carinaeos-wl-sessao', 'desligar'],
                       'monitor': ['carinaeos-monitor']}.get(qual)
            elif CARINAE:
                # sem o Plasma: o diálogo de sair/desligar é o da Aurora (carinae-sessao), o monitor é o nosso
                cmd = {'bloquear': ['carinae-sessao', 'bloquear'],
                       'sair': ['carinae-sessao', 'sair'],
                       'desligar': ['carinae-sessao', 'desligar'],
                       'monitor': ['carinaeos-monitor'] if shutil.which('carinaeos-monitor') else ['plasma-systemmonitor']}.get(qual)
            else:
                cmd = {'bloquear': ['loginctl', 'lock-session'],
                       'sair': ['qdbus6', 'org.kde.LogoutPrompt', '/LogoutPrompt', 'org.kde.LogoutPrompt.promptLogout'],
                       'desligar': ['qdbus6', 'org.kde.LogoutPrompt', '/LogoutPrompt', 'org.kde.LogoutPrompt.promptShutDown'],
                       'monitor': ['plasma-systemmonitor']}.get(qual)
            if cmd:
                subprocess.Popen(cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        @Slot(str)
        def encerrar(self, chave):
            a = next((x for x in self._apps if x['chave'] == chave), None)
            if not a:
                return
            self._msg = 'Encerrando %s…' % a['nome']
            self.mudou.emit()

            def t():
                ok = encerrar(a)
                self._msg = ('✓ %s foi encerrado.' if ok else 'Não consegui encerrar %s.') % a['nome']
                self._chegou.emit(tudo())
            threading.Thread(target=t, daemon=True).start()

    sys.exit(iniciar('carinaeos-encerrar', 'Forçar o encerramento', 'process-stop', os.path.join(AQUI, 'Main.qml'),
                     {'encerrar': Encerrar}))
