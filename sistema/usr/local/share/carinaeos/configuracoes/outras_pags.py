# CarinaeOS — Configurações: Aparência, Notificações, Pesquisa, Região e idioma e Acessibilidade,
# sem o KDE (kcm_colors, kcm_notifications, Baloo, kcm_regionandlang, kcm_access).
import glob
import json
import os
import re
import subprocess
import time

HOME = os.path.expanduser('~')
CFG = os.path.join(HOME, '.config', 'carinaeos')
C = dict(os.environ, LC_ALL='C', LANG='C', LANGUAGE='C')


def _cmd(args, timeout=10, amb=None):
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=timeout, env=amb)
        return r.returncode, r.stdout.strip(), r.stderr.strip()
    except Exception as e:
        return 1, '', str(e)


def _ler(nome, padrao):
    try:
        return dict(padrao, **json.load(open(os.path.join(CFG, nome), encoding='utf-8')))
    except (OSError, ValueError):
        return dict(padrao)


def _gravar(nome, d):
    os.makedirs(CFG, exist_ok=True)
    f = os.path.join(CFG, nome)
    with open(f + '.tmp', 'w', encoding='utf-8') as o:
        json.dump(d, o, ensure_ascii=False, indent=1)
    os.replace(f + '.tmp', f)


def _texto(f, padrao=''):
    try:
        return open(f, encoding='utf-8').read().strip()
    except OSError:
        return padrao


# =========================================================================================================
# Aparência
# =========================================================================================================
def papeis_do_sistema():
    """(lista de imagens, pasta) — a lista única do carinae-papeis (que também atualiza a da barra)."""
    import subprocess
    try:
        subprocess.run(['carinae-papeis'], capture_output=True, timeout=20)      # a barra vê as novas também
        lista = json.loads(subprocess.run(['carinae-papeis', '--json'], capture_output=True, text=True, timeout=20).stdout or '[]')
        pasta = subprocess.run(['carinae-papeis', '--pasta'], capture_output=True, text=True, timeout=5).stdout.strip()
        return lista, pasta
    except (OSError, ValueError, subprocess.SubprocessError):
        return [], os.path.join(HOME, 'Downloads', 'wallpapper')


def aparencia_estado():
    a = _ler('aparencia.json', dict(tema='escuro'))
    shell = {}
    try:
        shell = json.load(open(os.path.join(HOME, '.config', 'carinaeos-shell.json'), encoding='utf-8'))
    except (OSError, ValueError):
        pass
    papeis, vistos = [], set()
    # os papéis de parede do sistema são os da pasta escolhida (carinae-papeis: ~/Downloads/wallpapper);
    # os de /usr/share/wallpapers deixaram de aparecer aqui (continuam no disco)
    candidatos, pasta_papeis = papeis_do_sistema()
    # os papéis do visual Lótus (claros e escuros) aparecem sempre, à frente
    lotus = []
    for n in ('Lago', 'Prado', 'Amanhecer', 'Estrelas', 'AuroraBoreal', 'Cerejeira'):
        p = '/usr/share/wallpapers/CarinaeOS-%s/contents/images/2560x1440.jpg' % n
        if os.path.exists(p):
            lotus.append(p)
    candidatos = lotus + [c for c in candidatos if c not in lotus]
    for c in candidatos:
        if c not in vistos:
            vistos.add(c)
            if '/usr/share/wallpapers/' in c:       # pacote de papel: o nome é o da pasta (Fusão, Crista…), não "3840x2160"
                nome = c.split('/usr/share/wallpapers/', 1)[1].split('/', 1)[0].replace('CarinaeOS-', '').replace('Fusao', 'Fusão').replace('AuroraBoreal', 'Aurora Boreal')
            else:
                nome = os.path.splitext(os.path.basename(c))[0]
            papeis.append(dict(caminho=c, nome=nome))
    return dict(tema=a['tema'], claro=a['tema'] == 'claro', papel=shell.get('papel', ''), papeis=papeis[:40],
                pastaPapeis=pasta_papeis,
                luzNoturna=_texto(os.path.join(CFG, 'luz-noturna')) == '1')


def definir_tema(tema):
    # o sistema inteiro: apps, barra, Dock, molduras, Qt/GTK e o papel de parede do modo (carinae-tema)
    import shutil
    if shutil.which('carinae-tema'):
        _cmd(['carinae-tema', tema], 40)
        return
    a = _ler('aparencia.json', dict(tema='escuro'))
    a['tema'] = tema
    _gravar('aparencia.json', a)
    # os programas GTK/Electron e os Qt passam ao tema escolhido (os que já estão abertos: ao reabrir)
    _cmd(['carinae-aparencia-gtk', '--forcar'], 30)
    _cmd(['carinae-aparencia-qt', '--forcar'], 30)


def definir_papel(caminho):
    """O papel de parede escolhido vale nas duas sessões (X11 e Wayland) e em todas as áreas de trabalho."""
    for nome in ('carinaeos-shell.json', 'carinaeos-shell-wl.json'):
        f = os.path.join(HOME, '.config', nome)
        if nome.endswith('-wl.json') and not os.path.exists(f):
            continue
        try:
            c = json.load(open(f, encoding='utf-8'))
        except (OSError, ValueError):
            c = {}
        c['papel'] = caminho
        c['papel2'] = caminho
        for a in c.get('areas') or []:
            if isinstance(a, dict) and a.get('papel'):
                a.setdefault('papelAntesTema', a['papel'])
                del a['papel']
        tmp = f + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as x:
            json.dump(c, x, ensure_ascii=False, indent=1)
        os.replace(tmp, f)
    # um papel de fora dos nossos: a troca de modo deixa de o mudar
    a = _ler('aparencia.json', {})
    a['papelNosso'] = '/usr/share/wallpapers/CarinaeOS-' in caminho
    _gravar('aparencia.json', a)

# =========================================================================================================
# Notificações
# =========================================================================================================
NI = os.path.join(CFG, 'nao-incomodar')
HISTORICO = os.path.join(HOME, '.local/share/carinaeos/notificacoes.json')


def notificacoes_estado():
    try:
        n = len(json.load(open(HISTORICO, encoding='utf-8')))
    except (OSError, ValueError):
        n = 0
    _, dono, _ = _cmd(['gdbus', 'call', '--session', '--dest', 'org.freedesktop.DBus', '--object-path', '/org/freedesktop/DBus',
                       '--method', 'org.freedesktop.DBus.GetNameOwner', 'org.freedesktop.Notifications'], 5)
    _, info, _ = _cmd(['gdbus', 'call', '--session', '--dest', 'org.freedesktop.Notifications', '--object-path',
                       '/org/freedesktop/Notifications', '--method', 'org.freedesktop.Notifications.GetServerInformation'], 5)
    return dict(naoIncomodar=os.path.exists(NI), historico=n, servidor=info.split("'")[1] if "'" in info else '')


def nao_incomodar(ligar):
    os.makedirs(CFG, exist_ok=True)
    if ligar:
        open(NI, 'w').close()
    elif os.path.exists(NI):
        os.remove(NI)


def aviso_teste():
    _cmd(['notify-send', '-a', 'CarinaeOS', '-i', 'preferences-desktop-notification', 'Assim são os avisos',
          'Aparecem no canto de cima à direita e ficam guardados na central de ajustes.'])


# =========================================================================================================
# Pesquisa (o índice de ficheiros do sistema: plocate, no lugar do Baloo do KDE)
# =========================================================================================================
def pesquisa_estado():
    db = next((f for f in ('/var/lib/plocate/plocate.db', '/var/lib/mlocate/mlocate.db') if os.path.exists(f)), '')
    _, ativo, _ = _cmd(['systemctl', 'is-enabled', 'plocate-updatedb.timer'])
    baloo = bool(glob.glob('/usr/bin/balooctl*'))
    baloo_ligado = baloo and 'Indexing-Enabled=false' not in _texto(os.path.join(HOME, '.config/baloofilerc'))
    return dict(temPlocate=bool(_cmd(['sh', '-c', 'command -v plocate || command -v locate'])[1]),
                atualizado=time.strftime('%d/%m/%Y às %H:%M', time.localtime(os.path.getmtime(db))) if db else '',
                automatico=ativo == 'enabled', baloo=baloo, balooLigado=baloo_ligado)


def pesquisa_atualizar():
    c, _, e = _cmd(['pkexec', 'updatedb'], 900)
    return '' if c == 0 else (e or 'falhou')


def baloo(ligar):
    for b in ('balooctl6', 'balooctl'):
        if _cmd(['sh', '-c', 'command -v ' + b])[0] == 0:
            _cmd([b, 'enable' if ligar else 'disable'], 30)
            if not ligar:
                _cmd([b, 'purge'], 60)       # apaga o índice antigo (às vezes são gigabytes)
            return ''
    return 'o Baloo não está instalado'


# =========================================================================================================
# Região e idioma
# =========================================================================================================
NOMES_LINGUA = {'pt_PT': 'Português (Portugal)', 'pt_BR': 'Português (Brasil)', 'en_US': 'English (US)',
                'en_GB': 'English (UK)', 'es_ES': 'Español (España)', 'fr_FR': 'Français', 'de_DE': 'Deutsch',
                'it_IT': 'Italiano', 'C': 'Sem idioma (C)'}


def _nome_locale(l):
    base = l.split('.')[0]
    return NOMES_LINGUA.get(base, base)


def regiao_estado():
    _, s, _ = _cmd(['localectl', 'status'], amb=C)
    atual = dict(re.findall(r'(LANG|LC_\w+)=(\S+)', s))
    _, lst, _ = _cmd(['localectl', 'list-locales'])
    disponiveis = [l for l in lst.splitlines() if l.endswith(('.UTF-8', '.utf8')) or l == 'C.UTF-8']
    suportados = []
    try:
        for linha in open('/usr/share/i18n/SUPPORTED', encoding='utf-8'):
            p = linha.split()
            if len(p) == 2 and p[1] == 'UTF-8':
                suportados.append(p[0])
    except OSError:
        pass
    lang = atual.get('LANG', 'C.UTF-8')
    return dict(idioma=lang, formatos=atual.get('LC_TIME', lang),
                disponiveis=[dict(codigo=l, nome='%s  —  %s' % (_nome_locale(l), l)) for l in disponiveis],
                porInstalar=[dict(codigo=l, nome='%s  —  %s' % (_nome_locale(l), l)) for l in suportados
                             if l not in disponiveis and l.replace('.UTF-8', '.utf8') not in disponiveis
                             and re.match(r'(pt|en|es|fr|de|it)_', l)][:40])


def regiao_definir(idioma, formatos):
    args = ['localectl', 'set-locale', 'LANG=' + idioma]
    if formatos and formatos != idioma:
        args += ['LC_TIME=' + formatos, 'LC_NUMERIC=' + formatos, 'LC_MONETARY=' + formatos,
                 'LC_PAPER=' + formatos, 'LC_MEASUREMENT=' + formatos]
    c, _, e = _cmd(args, 120)
    return '' if c == 0 else (e or 'falhou')


def regiao_instalar(locale):
    if not re.fullmatch(r'[a-z]{2,3}_[A-Z]{2}\.UTF-8', locale):
        return 'nome inválido'
    script = ("sed -i 's/^# *%s UTF-8/%s UTF-8/' /etc/locale.gen && grep -q '^%s UTF-8' /etc/locale.gen "
              "|| echo '%s UTF-8' >> /etc/locale.gen; locale-gen") % ((locale.replace('.', '\\.'),) + (locale,) * 3)
    c, _, e = _cmd(['pkexec', '/bin/sh', '-c', script], 600)
    return '' if c == 0 else (e or 'falhou')


# =========================================================================================================
# Acessibilidade (vale a partir do próximo início de sessão; o cursor também logo nos programas novos)
# =========================================================================================================
def acess_estado():
    a = _ler('acessibilidade.json', dict(texto=100, cursor=24, animacoes=True))
    a['cursor'] = cursor_estado()['cursorTam']     # o tamanho do cursor mora no grupo "Cursor" (Mouse e touchpad)
    return a


def acess_mudar(chave, valor):
    if chave == 'cursor':
        cursor_aplicar(tamanho=valor)
        return
    a = acess_estado()
    a[chave] = valor
    _gravar('acessibilidade.json', a)
    # tamanho do texto e do cursor: pelos Xresources (que a sessão lê ao arrancar) e pelo GTK
    xr = os.path.join(HOME, '.Xresources')
    linhas = [l for l in _texto(xr).splitlines() if not l.startswith(('Xft.dpi:', 'Xcursor.size:'))]
    linhas += ['Xft.dpi: %d' % round(96 * int(a['texto']) / 100), 'Xcursor.size: %d' % int(a['cursor'])]
    with open(xr, 'w') as o:
        o.write('\n'.join(l for l in linhas if l.strip()) + '\n')
    _cmd(['xrdb', '-merge', xr])
    _cmd(['gsettings', 'set', 'org.gnome.desktop.interface', 'text-scaling-factor', '%.2f' % (int(a['texto']) / 100)])
    _cmd(['gsettings', 'set', 'org.gnome.desktop.interface', 'enable-animations', 'true' if a['animacoes'] else 'false'])


# =========================================================================================================
# Cursor (Mouse e touchpad → Cursor; também o tamanho da Acessibilidade). Veio da Supernova (05/12/2026).
# Escreve em TODOS os sítios de uma vez: GTK 3/4, xsettingsd, gsettings, ~/.icons/default, Xresources.
# A Gravidade-wl lê o do GTK ao arrancar: vale por completo ao entrar de novo na sessão.
# =========================================================================================================
CURSOR_TEMAS = {'escuro': 'CarinaeOS-Cursor', 'claro': 'CarinaeOS-Cursor-Claro'}
CURSOR_TAMANHOS = (24, 32, 48, 64)


def _gtk_valor(chave, padrao):
    for l in _texto(os.path.join(HOME, '.config/gtk-3.0/settings.ini')).splitlines():
        if l.startswith(chave + '='):
            return l.split('=', 1)[1].strip()
    return padrao


def _cursor_modelos():
    """todos os temas de cursor instalados (os do CarinaeOS primeiro), cada um com uma prévia desenhada dos
    ficheiros de verdade (guardada em ~/.cache/carinaeos/cursores)"""
    try:
        import previa_cursor as pc
    except ImportError:
        return []
    cache = os.path.join(HOME, '.cache/carinaeos/cursores')
    lista = []
    for tid, nome in pc.temas_instalados():
        previa = ''
        for base in pc.PASTAS_ICONES:
            d = os.path.join(base, tid, 'cursors')
            if os.path.isdir(d):
                destino = os.path.join(cache, '%s-%d.png' % (tid, int(os.path.getmtime(d))))
                try:
                    if os.path.isfile(destino) or pc.gerar_previa(tid, destino, 32):
                        previa = destino
                except Exception:
                    previa = ''
                break
        lista.append(dict(id=tid, nome=nome, previa=previa))
    return lista


def cursor_estado():
    tema = _gtk_valor('gtk-cursor-theme-name', CURSOR_TEMAS['escuro'])
    try:
        tam = int(_gtk_valor('gtk-cursor-theme-size', '24'))
    except ValueError:
        tam = 24
    instalado = os.path.isdir('/usr/share/icons/CarinaeOS-Cursor/cursors')
    return dict(cursorCor='claro' if tema == CURSOR_TEMAS['claro'] else 'escuro', cursorTam=tam,
                cursorNosso=tema in CURSOR_TEMAS.values(), cursorInstalado=instalado,
                cursorTema=tema, cursorModelos=_cursor_modelos())


def _trocar_linhas(f, chaves, novas, seccao=None):
    """tira as linhas que começam por 'chaves' e põe 'novas' (logo a seguir à [secção], se houver)"""
    linhas = [l for l in _texto(f).splitlines() if not l.startswith(chaves)]
    if seccao:
        if seccao not in linhas:
            linhas.insert(0, seccao)
        i = linhas.index(seccao) + 1
        linhas[i:i] = novas
    else:
        linhas += novas
    os.makedirs(os.path.dirname(f), exist_ok=True)
    with open(f, 'w') as o:
        o.write('\n'.join(linhas) + '\n')


def _tema_existe(t):
    return bool(t) and '/' not in t and any(os.path.isdir(os.path.join(b, t, 'cursors')) for b in
               ('/usr/share/icons', '/usr/local/share/icons', os.path.join(HOME, '.local/share/icons'),
                os.path.join(HOME, '.icons')))


def cursor_aplicar(cor=None, tamanho=None, tema=None):
    tema_atual = _gtk_valor('gtk-cursor-theme-name', CURSOR_TEMAS['escuro'])
    try:
        tam = int(tamanho) if tamanho is not None else int(_gtk_valor('gtk-cursor-theme-size', '24'))
    except (TypeError, ValueError):
        tam = 24
    if tema and _tema_existe(tema):
        pass
    elif cor in CURSOR_TEMAS:
        tema = CURSOR_TEMAS[cor]
    else:
        tema = tema_atual if _tema_existe(tema_atual) else CURSOR_TEMAS['escuro']
    for g in ('gtk-3.0', 'gtk-4.0'):
        _trocar_linhas(os.path.join(HOME, '.config', g, 'settings.ini'),
                       ('gtk-cursor-theme-name=', 'gtk-cursor-theme-size='),
                       ['gtk-cursor-theme-name=%s' % tema, 'gtk-cursor-theme-size=%d' % tam], '[Settings]')
    xs = os.path.join(HOME, '.config/xsettingsd/xsettingsd.conf')
    if os.path.isfile(xs):
        _trocar_linhas(xs, ('Gtk/CursorThemeName', 'Gtk/CursorThemeSize'),
                       ['Gtk/CursorThemeName "%s"' % tema, 'Gtk/CursorThemeSize %d' % tam])
        _cmd(['pkill', '-HUP', '-x', 'xsettingsd'])
    d = os.path.join(HOME, '.icons/default')
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, 'index.theme'), 'w') as o:
        o.write('[Icon Theme]\nName=Default\nInherits=%s\n' % tema)
    xc = os.path.join(HOME, '.Xresources.carinaeos-cursor')
    with open(xc, 'w') as o:
        o.write('Xcursor.theme: %s\nXcursor.size: %d\n' % (tema, tam))
    xr = os.path.join(HOME, '.Xresources')
    if os.path.isfile(xr):
        _trocar_linhas(xr, ('Xcursor.size:', 'Xcursor.theme:'), ['Xcursor.theme: %s' % tema, 'Xcursor.size: %d' % tam])
    if os.environ.get('DISPLAY'):
        _cmd(['xrdb', '-merge', xc])
    _cmd(['gsettings', 'set', 'org.gnome.desktop.interface', 'cursor-theme', tema])
    _cmd(['gsettings', 'set', 'org.gnome.desktop.interface', 'cursor-size', str(tam)])
    a = _ler('acessibilidade.json', dict(texto=100, cursor=24, animacoes=True))
    a['cursor'] = tam
    _gravar('acessibilidade.json', a)
    # a Gravidade-wl vigia esta pasta: troca o cursor na hora (sem sair da sessão)
    try:
        d = os.path.join(HOME, '.config/carinaeos')
        os.makedirs(d, exist_ok=True)
        tmp = os.path.join(d, '.cursor.json.tmp')
        with open(tmp, 'w') as o:
            json.dump(dict(tema=tema, tamanho=tam), o)
        os.replace(tmp, os.path.join(d, 'cursor.json'))
    except OSError:
        pass


# =========================================================================================================
# Cadeado: senha do Cofre e dos apps (mudar, código de recuperação, recuperar). Fala com o carinaeos-cadeado
# pela entrada padrão: a senha nunca vai na linha de comandos.
# =========================================================================================================
def _cadeado(acao, linhas):
    try:
        r = subprocess.run(['carinaeos-cadeado', acao], input=''.join(l + '\n' for l in linhas),
                           capture_output=True, text=True, timeout=60)
        return r.returncode, r.stdout.strip(), r.stderr.strip()
    except Exception as e:
        return 1, '', str(e)


def cadeado_estado():
    rc, out, _ = _cadeado('estado', [])
    try:
        d = json.loads(out) if rc == 0 else {}
    except ValueError:
        d = {}
    return dict(cadSenha=bool(d.get('senha')), cadRecuperacao=bool(d.get('recuperacao')),
                cadRecuperacaoQuando=d.get('recuperacaoQuando', ''), cadApps=len(d.get('apps', [])))


def cadeado_mudar(atual, nova):
    rc, _, err = _cadeado('mudar-senha', [atual, nova])
    return '' if rc == 0 else ('A senha atual não está certa.' if rc == 2 else (err or 'erro %d' % rc))


def cadeado_criar_recuperacao(atual):
    rc, out, err = _cadeado('recuperacao-criar', [atual])
    if rc == 0 and out:
        return dict(codigo=out, erro='')
    return dict(codigo='', erro='A senha não está certa.' if rc == 2 else (err or 'erro %d' % rc))


def cadeado_recuperar(codigo, nova):
    rc, _, err = _cadeado('recuperar', [codigo, nova])
    if rc == 0:
        return ''
    return {2: 'Esse código não é o certo.', 3: 'Ainda não foi criado nenhum código de recuperação.'}.get(rc, err or 'erro %d' % rc)
