# CarinaeOS - Pesquisa: "acoes" que se fazem direto dos resultados (como a nova pesquisa do Windows):
# "diminuir volume" mostra o volume com um controlo deslizante e o botao Diminuir;
# "ativar modo claro" muda o tema com o botao Aplicar; "desligar o wi-fi", "brilho", "lado a lado"…
# Cada acao: id, titulo, frases (para reconhecer o pedido, com tolerancia a erros), icone,
# botao, controlo ('deslizante' | 'interruptor' | None) e as funcoes ler/fazer/definir.
import difflib
import json
import os
import re
import shlex
import shutil
import subprocess
import threading
import time
import unicodedata


def norm(t):
    t = ''.join(c for c in unicodedata.normalize('NFD', (t or '').lower()) if unicodedata.category(c) != 'Mn')
    return re.sub(r'[^a-z0-9%\s-]', ' ', t).strip()


def _cmd(args, timeout=5):
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
        return r.stdout.strip()
    except Exception:
        return ''


def _bg(args, atraso=0.0):
    def t():
        if atraso:
            time.sleep(atraso)
        try:
            subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        except Exception:
            pass
    threading.Thread(target=t, daemon=True).start()


_GRAVIDADE = {
    'Window Quick Tile Left': 'xdotool key --clearmodifiers super+Left',
    'Window Quick Tile Right': 'xdotool key --clearmodifiers super+Right',
    'Window Maximize': 'xdotool key --clearmodifiers super+Up',
    'Show Desktop': 'aurora --enviar mesa',
    'Overview': 'aurora --enviar lancador',
}
# sessão Wayland (Gravidade-wl): sem xdotool; os comandos vão direitos à Gravidade-wl e à Aurora-wl
if bool(os.environ.get('WAYLAND_DISPLAY')) and not os.environ.get('DISPLAY'):
    _GRAVIDADE = {
        'Window Quick Tile Left': 'gravidade-wl --enviar encaixar-esq',
        'Window Quick Tile Right': 'gravidade-wl --enviar encaixar-dir',
        'Window Maximize': 'gravidade-wl --enviar maximizar',
        'Show Desktop': 'aurora-wl --enviar mesa',
        'Overview': 'aurora-wl --enviar lancador',
    }


def _kwin(atalho, atraso=0.35):
    # atalhos da Gravidade aplicam-se à janela ativa: espera que o Comando feche primeiro
    c = _GRAVIDADE.get(atalho)
    if c:
        _bg(['sh', '-c', c], atraso)


# ---- volume (PipeWire) ------------------------------------------------------------------
SINK = '@DEFAULT_AUDIO_SINK@'


def volume():
    m = re.search(r'([\d.]+)', _cmd(['wpctl', 'get-volume', SINK]))
    return min(1.0, float(m.group(1))) if m else 0.5


def definir_volume(v):
    _bg(['wpctl', 'set-volume', '-l', '1.0', SINK, '%.2f' % max(0.0, min(1.0, v))])


def mudo():
    return 'MUTED' in _cmd(['wpctl', 'get-volume', SINK])


# ---- brilho ---------------------------------------------------------------------------------
def brilho():
    if shutil.which('brightnessctl'):
        a, m = _cmd(['brightnessctl', 'g']), _cmd(['brightnessctl', 'm'])
        if a.isdigit() and m.isdigit() and int(m):
            return int(a) / int(m)
    return 0.8


def definir_brilho(v):
    if shutil.which('brightnessctl'):
        _bg(['brightnessctl', '-q', 's', '%d%%' % max(1, round(v * 100))])


# ---- rede, bluetooth, tema --------------------------------------------------------------------
def wifi():
    return _cmd(['nmcli', 'radio', 'wifi']) == 'enabled'


def bluetooth():
    return 'Powered: yes' in _cmd(['bluetoothctl', 'show'])


_APARENCIA = os.path.expanduser('~/.config/carinaeos/aparencia.json')


def tema_claro():
    try:
        return json.load(open(_APARENCIA)).get('tema') == 'claro'
    except (OSError, ValueError):
        return False


def aplicar_tema(claro):
    try:
        a = json.load(open(_APARENCIA))
    except (OSError, ValueError):
        a = {}
    a['tema'] = 'claro' if claro else 'escuro'
    os.makedirs(os.path.dirname(_APARENCIA), exist_ok=True)
    json.dump(a, open(_APARENCIA, 'w'))
    # o mesmo que as Configurações e os Primeiros passos: o carinae-tema muda tudo (apps, barra, papel)
    if shutil.which('carinae-tema'):
        _bg(['carinae-tema', 'claro' if claro else 'escuro'])
    else:
        _bg(['sh', '-c', 'carinae-aparencia-gtk --forcar; carinae-aparencia-qt --forcar'])


def nao_incomodar(ligar):
    # a Aurora vigia este ficheiro (o mesmo interruptor da Central)
    f = os.path.expanduser('~/.config/carinaeos/nao-incomodar')
    os.makedirs(os.path.dirname(f), exist_ok=True)
    if ligar:
        open(f, 'w').close()
    elif os.path.exists(f):
        os.remove(f)


# brilho por software (xrandr) quando não há luz de fundo controlável — o mesmo da Central da Aurora
def _tem_luz_de_fundo():
    try:
        return bool(shutil.which('brightnessctl')) and bool(os.listdir('/sys/class/backlight'))
    except OSError:
        return False


if not _tem_luz_de_fundo():
    try:
        import carinae_compat as _CC
        brilho = _CC.brilho
        definir_brilho = _CC.definir_brilho
    except ImportError:
        pass


A = []


def acao(**k):
    k.setdefault('desc', None)          # função que diz o estado agora (Nebulosa)
    k.setdefault('controlo', None)
    k.setdefault('botao', 'Aplicar')
    k.setdefault('descricao', '')
    A.append(k)


# volume
acao(id='vol-menos', titulo='Reduzir volume', icone='audio-volume-low', botao='Diminuir',
     frases=['diminuir volume', 'baixar volume', 'reduzir volume', 'menos volume', 'baixar o som', 'diminuir som', 'volume mais baixo'],
     controlo='deslizante', rotulo='Volume de saída',
     descricao='Ajustar o volume dos alto-falantes, fones de ouvido e outros dispositivos de saída',
     ler=volume, definir=definir_volume, fazer=lambda: definir_volume(volume() - 0.10))
acao(id='vol-mais', titulo='Aumentar volume', icone='audio-volume-high', botao='Aumentar',
     frases=['aumentar volume', 'subir volume', 'mais volume', 'aumentar som', 'subir o som', 'volume mais alto'],
     controlo='deslizante', rotulo='Volume de saída',
     descricao='Ajustar o volume dos alto-falantes, fones de ouvido e outros dispositivos de saída',
     ler=volume, definir=definir_volume, fazer=lambda: definir_volume(volume() + 0.10))
acao(id='vol-mudo', titulo='Silenciar o som', icone='audio-volume-muted', botao='Silenciar',
     frases=['silenciar', 'mudo', 'tirar o som', 'sem som', 'mute', 'silenciar som'],
     controlo='interruptor', rotulo='Som silenciado', ler=mudo,
     definir=lambda v: _bg(['wpctl', 'set-mute', SINK, '1' if v else '0']),
     fazer=lambda: _bg(['wpctl', 'set-mute', SINK, '1']))
# brilho
acao(id='brilho-menos', titulo='Reduzir o brilho', icone='brightness-low', botao='Diminuir',
     frases=['diminuir brilho', 'baixar brilho', 'menos brilho', 'reduzir brilho', 'escurecer ecra', 'escurecer tela'],
     controlo='deslizante', rotulo='Brilho da tela', descricao='Ajustar o brilho da tela integrada',
     ler=brilho, definir=definir_brilho, fazer=lambda: definir_brilho(brilho() - 0.15))
acao(id='brilho-mais', titulo='Aumentar o brilho', icone='brightness-high', botao='Aumentar',
     frases=['aumentar brilho', 'subir brilho', 'mais brilho', 'clarear ecra', 'clarear tela'],
     controlo='deslizante', rotulo='Brilho da tela', descricao='Ajustar o brilho da tela integrada',
     ler=brilho, definir=definir_brilho, fazer=lambda: definir_brilho(brilho() + 0.15))
# tema
acao(id='tema-claro', titulo='Alterar o tema atual para Claro', icone='color-management', botao='Aplicar',
     frases=['ativar modo claro', 'modo claro', 'tema claro', 'mudar para claro', 'light mode', 'desativar modo escuro'],
     fazer=lambda: aplicar_tema(True))
acao(id='tema-escuro', titulo='Alterar o tema atual para Escuro', icone='color-management', botao='Aplicar',
     frases=['ativar modo escuro', 'modo escuro', 'tema escuro', 'mudar para escuro', 'dark mode', 'desativar modo claro'],
     fazer=lambda: aplicar_tema(False))
# rede e bluetooth
acao(id='wifi-ligar', titulo='Ligar o Wi-Fi', icone='network-wireless', botao='Ligar',
     frases=['ligar wifi', 'ativar wifi', 'ligar wi-fi', 'ativar wi-fi', 'ligar a internet sem fios'],
     controlo='interruptor', rotulo='Wi-Fi', ler=wifi,
     definir=lambda v: _bg(['nmcli', 'radio', 'wifi', 'on' if v else 'off']),
     fazer=lambda: _bg(['nmcli', 'radio', 'wifi', 'on']))
acao(id='wifi-desligar', titulo='Desligar o Wi-Fi', icone='network-wireless-disconnected', botao='Desligar',
     frases=['desligar wifi', 'desativar wifi', 'desligar wi-fi', 'modo aviao', 'desativar wi-fi'],
     controlo='interruptor', rotulo='Wi-Fi', ler=wifi,
     definir=lambda v: _bg(['nmcli', 'radio', 'wifi', 'on' if v else 'off']),
     fazer=lambda: _bg(['nmcli', 'radio', 'wifi', 'off']))
acao(id='bt-ligar', titulo='Ligar o Bluetooth', icone='preferences-system-bluetooth', botao='Ligar',
     frases=['ligar bluetooth', 'ativar bluetooth'], controlo='interruptor', rotulo='Bluetooth', ler=bluetooth,
     definir=lambda v: _bg(['bluetoothctl', 'power', 'on' if v else 'off']),
     fazer=lambda: _bg(['bluetoothctl', 'power', 'on']))
acao(id='bt-desligar', titulo='Desligar o Bluetooth', icone='preferences-system-bluetooth', botao='Desligar',
     frases=['desligar bluetooth', 'desativar bluetooth'], controlo='interruptor', rotulo='Bluetooth', ler=bluetooth,
     definir=lambda v: _bg(['bluetoothctl', 'power', 'on' if v else 'off']),
     fazer=lambda: _bg(['bluetoothctl', 'power', 'off']))
acao(id='nao-incomodar', titulo='Ativar o modo Não incomodar', icone='notifications-disabled', botao='Ativar',
     frases=['nao incomodar', 'silenciar notificacoes', 'modo foco', 'sem notificacoes'],
     fazer=lambda: nao_incomodar(True))
# janelas
acao(id='janela-esq', titulo='Encostar a janela à esquerda', icone='view-split-left-right', botao='Encostar',
     frases=['janela a esquerda', 'encostar a esquerda', 'lado a lado', 'dividir ecra', 'metade esquerda', 'snap esquerda'],
     fazer=lambda: _kwin('Window Quick Tile Left'))
acao(id='janela-dir', titulo='Encostar a janela à direita', icone='view-split-left-right', botao='Encostar',
     frases=['janela a direita', 'encostar a direita', 'metade direita', 'snap direita'],
     fazer=lambda: _kwin('Window Quick Tile Right'))
acao(id='janela-max', titulo='Maximizar a janela', icone='window-maximize', botao='Maximizar',
     frases=['maximizar janela', 'tela cheia', 'janela grande', 'maximizar'],
     fazer=lambda: _kwin('Window Maximize'))
acao(id='janela-min', titulo='Minimizar todas as janelas', icone='user-desktop', botao='Minimizar',
     frases=['minimizar tudo', 'minimizar janelas', 'mostrar a área de trabalho', 'mostrar area de trabalho', 'ver o ambiente de trabalho'],
     fazer=lambda: _kwin('Show Desktop'))
acao(id='janelas-todas', titulo='Ver todas as janelas', icone='view-grid', botao='Ver',
     frases=['todas as janelas', 'ver janelas', 'visao geral', 'alternar janelas'],
     fazer=lambda: _kwin('Overview'))
# sistema
acao(id='bloquear', titulo='Bloquear a tela', icone='system-lock-screen', botao='Bloquear',
     frases=['bloquear', 'bloquear ecra', 'bloquear tela', 'trancar computador'],
     fazer=lambda: _bg(['carinae-sessao', 'bloquear'], 0.3))
acao(id='suspender', titulo='Suspender o computador', icone='system-suspend', botao='Suspender',
     frases=['suspender', 'dormir', 'hibernar', 'pausar computador'],
     fazer=lambda: _bg(['carinae-sessao', 'suspender'], 0.3))
acao(id='reiniciar', titulo='Reiniciar o computador', icone='system-reboot', botao='Reiniciar',
     frases=['reiniciar', 'reiniciar computador', 'reboot'],
     fazer=lambda: _bg(['carinae-sessao', 'reiniciar']))
acao(id='desligar', titulo='Desligar o computador', icone='system-shutdown', botao='Desligar',
     frases=['desligar', 'desligar computador', 'encerrar', 'shutdown'],
     fazer=lambda: _bg(['carinae-sessao', 'desligar']))
acao(id='captura', titulo='Fazer uma captura de tela', icone='applets-screenshooter', botao='Capturar',
     frases=['captura de ecra', 'print', 'screenshot', 'tirar foto da tela', 'capturar tela', 'print screen'],
     fazer=lambda: _bg(['carinae-captura'], 0.4))
acao(id='captura-regiao', titulo='Capturar uma região da tela', icone='applets-screenshooter', botao='Capturar',
     frases=['recortar ecra', 'captura de regiao', 'recorte', 'capturar parte da tela'],
     fazer=lambda: _bg(['carinae-captura', 'regiao'], 0.4))
acao(id='lixo', titulo='Abrir a lixeira', icone='user-trash', botao='Abrir',
     frases=['lixeira', 'lixo', 'reciclagem'], fazer=lambda: _bg(['carinaeos-arquivos', os.path.expanduser('~/.local/share/Trash/files')]))

# ---- Nebulosa: pedidos ditos como uma pessoa diria ("limpar espaço", "o pc está lento", "sem internet")
# Cada um responde com o estado (a descrição muda: "desc" é uma função) e um botão que resolve.
def _tam(n):
    for u in ('B', 'KB', 'MB', 'GB', 'TB'):
        if n < 1024 or u == 'TB':
            return ('%.0f %s' if u in ('B', 'KB') else '%.1f %s') % (n, u)
        n /= 1024.0


def _tamanho_pasta(p, limite=20000):
    t, n = 0, 0
    for raiz, _, fs in os.walk(p):
        for f in fs:
            try:
                t += os.lstat(os.path.join(raiz, f)).st_size
            except OSError:
                pass
            n += 1
            if n > limite:
                return t
    return t


LIXEIRA = os.path.expanduser('~/.local/share/Trash')
MINIATURAS = os.path.expanduser('~/.cache/thumbnails')


def espaco_desc():
    try:
        st = os.statvfs(os.path.expanduser('~'))
        livre, total = st.f_bavail * st.f_frsize, st.f_blocks * st.f_frsize
        disco = '%s livres de %s (%d%% ocupado)' % (_tam(livre), _tam(total), round(100 * (1 - livre / total)))
    except OSError:
        disco = ''
    return '%s · Na lixeira: %s · Miniaturas guardadas: %s' % (
        disco, _tam(_tamanho_pasta(LIXEIRA)), _tam(_tamanho_pasta(MINIATURAS)))


def libertar_espaco():
    """Esvazia a lixeira e apaga as miniaturas guardadas (voltam a fazer-se sozinhas). Mais nada."""
    def t():
        for p in (os.path.join(LIXEIRA, 'files'), os.path.join(LIXEIRA, 'info'), MINIATURAS):
            if os.path.isdir(p):
                shutil.rmtree(p, ignore_errors=True)
                os.makedirs(p, exist_ok=True)
        _bg(['notify-send', '-a', 'Nebulosa', '-i', 'user-trash', 'Espaço libertado', 'A lixeira e as miniaturas foram limpas.'])
    threading.Thread(target=t, daemon=True).start()


def lento_desc():
    try:
        import psutil
        ps = []
        for p in psutil.process_iter(['name', 'memory_info']):
            try:
                ps.append((p.info['memory_info'].rss if p.info['memory_info'] else 0, p.info['name'] or '?'))
            except Exception:
                pass
        ps.sort(reverse=True)
        m = psutil.virtual_memory()
        topo = ', '.join('%s (%s)' % (n, _tam(r)) for r, n in ps[:3])
        return 'Memória: %d%% usada · O que mais gasta: %s' % (m.percent, topo)
    except Exception:
        return 'Ver no Monitor o que está a gastar mais'


def rede_desc():
    c = _cmd(['nmcli', '-t', '-f', 'CONNECTIVITY', 'general'])
    w = 'Wi-Fi ligado' if wifi() else 'Wi-Fi desligado'
    return {'full': 'Com internet', 'limited': 'Ligado, mas sem internet', 'portal': 'É preciso entrar na página da rede',
            'none': 'Sem ligação'}.get(c, 'Estado: %s' % (c or 'desconhecido')) + ' · ' + w


def reiniciar_rede():
    _bg(['sh', '-c', 'nmcli networking off; sleep 2; nmcli networking on; nmcli radio wifi on'])


def _abrir(cmd, atraso=0.2):
    return lambda: _bg(['sh', '-c', cmd], atraso)


acao(id='neb-espaco', titulo='Libertar espaço no disco', icone='drive-harddisk', botao='Esvaziar lixeira e miniaturas',
     frases=['limpar espaco', 'liberar espaco', 'libertar espaco', 'pouco espaco', 'sem espaco', 'disco cheio',
             'espaco livre', 'espaco no disco', 'ganhar espaco', 'arrumar o disco'],
     desc=espaco_desc, fazer=libertar_espaco)
acao(id='neb-lento', titulo='O computador está lento?', icone='utilities-system-monitor', botao='Abrir o Monitor',
     frases=['pc lento', 'computador lento', 'esta lento', 'esta travando', 'esta a encravar', 'o que esta a gastar',
             'o que gasta memoria', 'consumo de memoria', 'muito lento'],
     desc=lento_desc, fazer=_abrir('carinaeos-monitor'))
acao(id='neb-rede', titulo='Problemas com a internet', icone='network-wireless', botao='Reiniciar a rede',
     frases=['sem internet', 'internet nao funciona', 'wifi nao liga', 'wifi nao funciona', 'rede nao funciona',
             'nao tenho internet', 'internet caiu', 'internet lenta'],
     desc=rede_desc, fazer=reiniciar_rede)
acao(id='neb-juntar', titulo='Juntar discos num só', icone='carinaeos-juntar', botao='Abrir',
     frases=['juntar discos', 'juntar hd', 'juntar particoes', 'unir discos', 'um so disco', 'mergerfs'],
     descricao='Várias partições aparecem como um só disco no Documentos', fazer=_abrir('carinaeos-juntar'))
acao(id='neb-restaurar', titulo='Voltar o sistema a um ponto anterior', icone='timeshift', botao='Abrir',
     frases=['voltar ao sistema de ontem', 'ponto de restauracao', 'restaurar o sistema', 'restaurar sistema',
             'desfazer alteracoes do sistema', 'voltar atras no sistema', 'copia do sistema'],
     descricao='Os pontos de restauro do sistema (Timeshift)',
     fazer=_abrir('command -v timeshift-launcher >/dev/null && exec timeshift-launcher || exec carinaeos-restaurar'))
acao(id='neb-atualizar', titulo='Atualizar o sistema', icone='carinaeos-atualizacoes', botao='Abrir',
     frases=['atualizar sistema', 'atualizar o sistema', 'atualizacoes', 'atualizar o pc', 'ha atualizacoes'],
     descricao='Ver e instalar as atualizações', fazer=_abrir('carinaeos-atualizacoes'))
# as páginas das Configurações, ditas por palavras de todos os dias
for _pag, _tit, _ico, _fr in (
        ('dock', 'Cor e vidro da Dock', 'preferences-desktop-color', ['cor da dock', 'vidro', 'dock transparente', 'mudar a dock', 'dock escura']),
        ('aparencia', 'Papel de parede e tema', 'preferences-desktop-wallpaper', ['papel de parede', 'mudar o fundo', 'fundo do ecra', 'wallpaper', 'mudar as pastas']),
        ('ecras', 'Ecrãs e resolução', 'video-display', ['resolucao', 'monitores', 'segundo monitor', 'ecra pequeno', 'tamanho do ecra']),
        ('som', 'Som e altifalantes', 'audio-speakers', ['nao tenho som', 'sem som no pc', 'saida de som', 'microfone']),
        ('impressoras', 'Impressoras', 'printer', ['impressora', 'imprimir', 'adicionar impressora']),
        ('bluetooth', 'Bluetooth', 'preferences-system-bluetooth', ['emparelhar', 'auscultadores bluetooth', 'fones bluetooth']),
        ('energia', 'Energia e bateria', 'battery', ['bateria', 'poupar energia', 'suspender sozinho']),
        ('teclado', 'Teclado e atalhos', 'input-keyboard', ['atalhos de teclado', 'mudar atalho', 'teclado errado'])):
    acao(id='neb-conf-' + _pag, titulo=_tit, icone=_ico, botao='Abrir nas Configurações', frases=_fr,
         descricao='Configurações › ' + _tit, fazer=_abrir('carinaeos-configuracoes ' + _pag))

# ---- Nebulosa, parte 2: "verificar o pc" — o que está mal, cada coisa com um botão para corrigir ----------
# As verificações correm em fundo (a de atualizações demora um pouco) e ficam guardadas 60 s.
DIN = {}                      # ações criadas na hora (os problemas encontrados), por id
_VER = {'t': 0.0, 'lista': None, 'a_correr': False}


def _ver_erro(unidade, utilizador=False):
    u = '--user ' if utilizador else ''
    j = '--user-unit' if utilizador else '-u'
    cmd = ('systemctl %sstatus --no-pager %s; echo; journalctl %s %s -n 30 --no-pager; echo; '
           'printf "Enter fecha "; read _') % (u, unidade, j, unidade)
    return lambda: _bg(['x-terminal-emulator', '-e', 'sh', '-c', cmd])


def _abrir_pasta(p):
    return lambda: _bg(['sh', '-c', 'carinaeos-arquivos "$1" || xdg-open "$1"', '-', p])


def _nome_pasta(p):
    casa = os.path.expanduser('~')
    if p.startswith(casa + '/'):
        return 'Pasta pessoal › ' + p[len(casa) + 1:].replace('/', ' › ')
    return p


def _maiores(ponto):
    """As pastas que mais ocupam (só neste disco). Na pasta pessoal desce um nível nas grandes."""
    out = _cmd(['du', '-x', '-B1', '-d', '2' if ponto != '/' else '1', ponto], timeout=60)
    r = []
    for l in out.splitlines():
        tam, _, p = l.partition('\t')
        if p and p != ponto and tam.isdigit():
            r.append((int(tam), p))
    r.sort(reverse=True)
    # tira as pastas-mãe quando uma filha já explica quase tudo (ex.: ~/Downloads e ~/Downloads/x)
    return [(tam, p) for tam, p in r if not any(q.startswith(p + '/') and t >= 0.6 * tam for t, q in r)]


def _problemas():
    p = []
    # o que demora (as atualizações e, com o disco cheio, o tamanho das pastas) corre ao mesmo tempo
    from concurrent.futures import ThreadPoolExecutor
    fila = ThreadPoolExecutor(max_workers=3)
    f_apt = fila.submit(_cmd, ['apt', 'list', '--upgradable'], 30)

    def junta(chave, titulo, descricao, icone, botao, fazer):
        p.append(dict(id='neb-v-' + chave, titulo=titulo, descricao=descricao, icone=icone, botao=botao,
                      fazer=fazer, controlo=None, frases=[], desc=None))
    # disco (a pasta pessoal e o sistema): se estiver quase cheio, mostra o que ocupa mais
    vistos = set()
    cheio = False
    for nome, ponto in (('A sua pasta pessoal', os.path.expanduser('~')), ('O sistema', '/')):
        try:
            st = os.statvfs(ponto)
        except OSError:
            continue
        if st.f_fsid in vistos:
            continue
        vistos.add(st.f_fsid)
        total, livre = st.f_blocks * st.f_frsize, st.f_bavail * st.f_frsize
        if total and livre / total < 0.10:
            cheio = True
            f_maiores = fila.submit(_maiores, ponto)
            junta('disco%d' % len(vistos), 'Disco quase cheio',
                  '%s: só %s livres (%d%% ocupado). Em baixo: o que ocupa mais' % (
                      nome, _tam(livre), round(100 * (1 - livre / total))),
                  'drive-harddisk', 'Abrir no Documentos', _abrir_pasta(ponto))
            try:
                maiores = f_maiores.result(timeout=90)
            except Exception:
                maiores = []
            for tam, pasta in maiores[:6]:
                junta('pasta-' + pasta, _nome_pasta(pasta), '%s — abra e escolha o que apagar' % _tam(tam),
                      'folder', 'Abrir no Documentos', _abrir_pasta(pasta))
    lix = _tamanho_pasta(LIXEIRA) + _tamanho_pasta(MINIATURAS)
    if lix > (10 * 1024 ** 2 if cheio else 1024 ** 3):
        junta('lixeira', 'Lixeira e miniaturas: %s' % _tam(lix), 'Pode esvaziar sem perigo',
              'user-trash-full', 'Esvaziar', libertar_espaco)
    if cheio:
        cache = _tamanho_pasta('/var/cache/apt/archives')
        if cache > 100 * 1024 ** 2:
            junta('apt', 'Cópias das atualizações já instaladas: %s' % _tam(cache),
                  'Já não fazem falta; limpar não estraga nada (pede a senha)', 'edit-clear',
                  'Limpar', lambda: _bg(['pkexec', 'apt-get', 'clean']))
    # memória e temperatura
    try:
        import psutil
        m = psutil.virtual_memory()
        if m.percent >= 85:
            junta('memoria', 'Memória quase toda usada', lento_desc(), 'utilities-system-monitor',
                  'Abrir o Monitor', lambda: _bg(['carinaeos-monitor']))
        quente = 0
        for lista in (psutil.sensors_temperatures() or {}).values():
            for t in lista:
                if t.current and t.current < 130:
                    quente = max(quente, t.current)
        if quente >= 85:
            junta('temperatura', 'O computador está quente', 'A peça mais quente está a %d °C' % quente,
                  'temperature-high', 'Abrir o Monitor', lambda: _bg(['carinaeos-monitor']))
    except Exception:
        pass
    # atualizações por instalar
    try:
        out = f_apt.result(timeout=40)
    except Exception:
        out = ''
    fila.shutdown(wait=False)
    n = sum(1 for l in out.splitlines() if '/' in l and '[' in l)
    if n:
        junta('atualizar', '%d atualizações por instalar' % n, 'Manter o sistema atualizado também o deixa mais seguro',
              'carinaeos-atualizacoes', 'Ver e instalar', lambda: _bg(['carinaeos-atualizacoes']))
    # serviços que pararam com erro (só se mostra o erro; não se reinicia nada sem a pessoa ver)
    for utilizador in (False, True):
        args = ['systemctl'] + (['--user'] if utilizador else []) + ['--failed', '--no-legend', '--plain']
        for linha in _cmd(args).splitlines()[:3]:
            u = linha.split()[0] if linha.split() else ''
            if u:
                junta(('userv-' if utilizador else 'serv-') + u, 'Um serviço parou com erro: %s' % u.rsplit('.', 1)[0],
                      'Do utilizador' if utilizador else 'Do sistema', 'dialog-warning', 'Ver o erro',
                      _ver_erro(u, utilizador))
    # internet
    c = _cmd(['nmcli', '-t', '-f', 'CONNECTIVITY', 'general'])
    if c in ('none', 'limited', 'portal'):
        junta('rede', 'Problemas com a internet', rede_desc(), 'network-wireless', 'Reiniciar a rede', reiniciar_rede)
    if not p:
        junta('ok', 'Está tudo bem', 'Disco, memória, temperatura, atualizações, serviços e internet sem problemas',
              'emblem-ok-symbolic', 'Abrir o Monitor', lambda: _bg(['carinaeos-monitor']))
    return p


def verificar(pronto=None):
    """Os problemas encontrados (guardados 60 s). Se ainda não há, começa em fundo, devolve None e chama
    pronto() quando acabar."""
    if _VER['lista'] is not None and time.time() - _VER['t'] < 60:
        return _VER['lista']
    _VER['pronto'] = pronto           # avisa quem pediu por último (a pessoa continua a escrever)
    if not _VER['a_correr']:
        _VER['a_correr'] = True

        def t():
            try:
                lista = _problemas()
            except Exception:
                lista = []
            for k in [k for k in DIN if k.startswith('neb-v-')]:
                del DIN[k]
            for x in lista:
                f = x['fazer']

                def depois(f=f):
                    f()
                    _VER['t'] = 0.0          # depois de corrigir, a próxima verificação é nova
                x['fazer'] = depois
                DIN[x['id']] = x
            _VER.update(lista=lista, t=time.time(), a_correr=False)
            if _VER.get('pronto'):
                _VER['pronto']()
        threading.Thread(target=t, daemon=True).start()
    return None


acao(id='neb-verificar', titulo='Verificar o computador', icone='security-high', botao='Verificar de novo',
     frases=['verificar o pc', 'verificar o computador', 'esta tudo bem', 'saude do pc', 'saude do computador',
             'problemas do pc', 'diagnostico', 'o que esta mal', 'verificar o sistema', 'check'],
     descricao='Disco, memória, temperatura, atualizações, serviços e internet',
     fazer=lambda: _VER.update(t=0.0))

# ---- Nebulosa, parte 3: o meu trabalho — notas rápidas, lembretes e o que estava a fazer -----------------
NOTAS = os.path.expanduser('~/Documentos/Notas rápidas.md')
AGENDA = os.path.expanduser('~/.config/carinaeos/agenda.json')
_DIAS = ['segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado', 'domingo']


def guardar_nota(texto):
    os.makedirs(os.path.dirname(NOTAS), exist_ok=True)
    novo = not os.path.exists(NOTAS)
    with open(NOTAS, 'a', encoding='utf-8') as f:
        if novo:
            f.write('# Notas rápidas\n\nEscritas na Nebulosa (Ctrl+Espaço → "nota: …").\n\n')
        f.write('- %s — %s\n' % (time.strftime('%d/%m/%Y %H:%M'), texto))
    _bg(['notify-send', '-a', 'Nebulosa', '-i', 'carinaeos-notas', 'Nota guardada', texto])


def abrir_notas():
    if not os.path.exists(NOTAS):
        os.makedirs(os.path.dirname(NOTAS), exist_ok=True)
        open(NOTAS, 'a', encoding='utf-8').write('# Notas rápidas\n\nEscritas na Nebulosa (Ctrl+Espaço → "nota: …").\n\n')
    _bg(['carinaeos-notas', NOTAS])


def _ler_quando(q):
    """De um pedido já normalizado tira o dia e a hora. Devolve (data, 'HH:MM' ou '', resto do texto)."""
    import datetime as dt
    agora = dt.datetime.now()
    dia, hora, resto = None, '', ' %s ' % q
    m = re.search(r' daqui a (\d+|uma|um|meia) ?(minutos?|min|horas?|h)\b', resto)
    if m:
        n = {'uma': 1, 'um': 1, 'meia': 0.5}.get(m.group(1)) or int(m.group(1))
        quando = agora + (dt.timedelta(minutes=n) if m.group(2).startswith('m') else dt.timedelta(hours=n))
        return quando.date(), quando.strftime('%H:%M'), (resto[:m.start()] + ' ' + resto[m.end():]).strip()
    m = re.search(r' (?:as|a|pelas|para as) (\d{1,2})(?:[:h](\d{2}))? ?(?:h|horas)?(?: da (manha|tarde|noite))?(?= )', resto) \
        or re.search(r' (\d{1,2})(?:[:h](\d{2})| ?h(?:oras)?)(?: da (manha|tarde|noite))?(?= )', resto)
    if m:
        h, mi = int(m.group(1)), int(m.group(2) or 0)
        if m.group(3) in ('tarde', 'noite') and h < 12:
            h += 12
        if h < 24 and mi < 60:
            hora = '%02d:%02d' % (h, mi)
            resto = resto[:m.start()] + ' ' + resto[m.end():]
    m = re.search(r' (depois de amanha|amanha|hoje)\b', resto)
    if m:
        dia = agora.date() + dt.timedelta(days={'hoje': 0, 'amanha': 1}.get(m.group(1), 2))
        resto = resto[:m.start()] + ' ' + resto[m.end():]
    m = re.search(r' (?:na |no |esta |este |proxima |proximo )?(segunda|terca|quarta|quinta|sexta|sabado|domingo)(?:-feira| feira)?\b', resto)
    if m and dia is None:
        alvo = _DIAS.index(m.group(1))
        dif = (alvo - agora.weekday()) % 7 or 7
        dia = agora.date() + dt.timedelta(days=dif)
        resto = resto[:m.start()] + ' ' + resto[m.end():]
    m = re.search(r' (?:dia )?(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b', resto)
    if m and dia is None:
        try:
            a = int(m.group(3) or agora.year)
            a = a + 2000 if a < 100 else a
            dia = dt.date(a, int(m.group(2)), int(m.group(1)))
            if not m.group(3) and dia < agora.date():
                dia = dia.replace(year=dia.year + 1)
            resto = resto[:m.start()] + ' ' + resto[m.end():]
        except ValueError:
            pass
    if dia is None:
        dia = agora.date()
        if hora and hora <= agora.strftime('%H:%M'):
            dia += dt.timedelta(days=1)           # "às 9h" quando já passou das 9 → amanhã
    return dia, hora, ' '.join(resto.split())


def guardar_lembrete(titulo, dia, hora):
    import random
    import string
    try:
        ag = json.load(open(AGENDA, encoding='utf-8'))
    except (OSError, ValueError):
        ag = {}
    ev = dict(id=''.join(random.choice(string.ascii_lowercase + string.digits) for _ in range(12)),
              titulo=titulo, data=dia.isoformat(), hora=hora, aviso=0, repetir='', nota='Criado na Nebulosa')
    ag['eventos'] = ag.get('eventos', []) + [ev]
    ag.setdefault('lidos', {})
    ag.setdefault('adiados', {})
    os.makedirs(os.path.dirname(AGENDA), exist_ok=True)
    tmp = AGENDA + '.tmp'
    json.dump(ag, open(tmp, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    os.replace(tmp, AGENDA)
    # a barra (X11 e Wayland) relê a agenda na hora, como quando se grava no Calendário
    for nome in ('carinaeos-shell.json', 'carinaeos-shell-wl.json'):
        f = os.path.expanduser('~/.config/' + nome)
        try:
            d = json.load(open(f, encoding='utf-8'))
            d['agendaMudou'] = int(time.time() * 1000)
            json.dump(d, open(f + '.tmp', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
            os.replace(f + '.tmp', f)
        except (OSError, ValueError):
            pass
    _bg(['notify-send', '-a', 'Nebulosa', '-i', 'carinaeos-calendario', 'Lembrete guardado',
         '%s — %s %s' % (titulo, dia.strftime('%d/%m'), hora)])


def _limpo(texto):
    return ' '.join(str(texto).split())


def _norm2(t):
    """Como norm(), mas guarda os ':' e '/' das horas e datas (9:30, 24/12)."""
    t = ''.join(c for c in unicodedata.normalize('NFD', (t or '').lower()) if unicodedata.category(c) != 'Mn')
    return ' '.join(re.sub(r'[^a-z0-9%:/\s-]', ' ', t).split())


def pedido_trabalho(texto):
    """'nota: …' e 'lembrar …' — devolve as ações para estes pedidos (registadas em DIN)."""
    t = _limpo(texto)
    q = _norm2(t)
    r = []
    m = re.match(r'^(?:nota|anotar|anota|apontar|aponta)\s*:?\s+(.+)$', t, re.I)
    if m and len(m.group(1)) >= 2:
        txt = m.group(1).strip()
        r.append(dict(id='neb-nota', titulo='Guardar a nota: %s' % txt, icone='carinaeos-notas', botao='Guardar',
                      descricao='Fica em Documentos › Notas rápidas.md', fazer=lambda: guardar_nota(txt)))
    m = re.match(r'^(?:lembrar|lembra|lembre|lembra-me|lembre-me|lembrete|avisar|avisa-me|avise-me)'
                 r'(?:-me)?\s*(?:de |que |para |:)?\s*(.+)$', q)
    if m:
        dia, hora, resto = _ler_quando(m.group(1))
        # o título vem do texto original (com acentos), sem as palavras da data e da hora
        palavras = set(resto.split())
        orig = [w for w in t.split()[1:] if _norm2(w).strip(':') in palavras]
        while orig and orig[-1].lower() in ('de', 'da', 'do', 'dia', 'na', 'no', 'para'):
            orig.pop()
        while orig and _norm2(orig[0]).strip(':') in ('de', 'da', 'do', 'que', 'para', 'me', '-me', ''):
            orig.pop(0)
        titulo = ' '.join(orig).strip(' :') or resto
        if titulo and hora:
            r.append(dict(id='neb-lembrete', titulo='Lembrar: %s' % titulo, icone='carinaeos-calendario',
                          botao='Guardar', descricao='%s às %s — aparece no relógio e no Calendário' % (
                              dia.strftime('%d/%m/%Y'), hora),
                          fazer=lambda: guardar_lembrete(titulo, dia, hora)))
        elif titulo:
            r.append(dict(id='neb-lembrete', titulo='Lembrar: %s' % titulo, icone='carinaeos-calendario',
                          botao='Abrir o Calendário', descricao='Diga também a hora, por ex.: "às 18h" ou "amanhã às 9:30"',
                          fazer=lambda: _bg(['carinaeos-calendario', dia.isoformat()])))
    for x in r:
        x.update(controlo=None, frases=[], desc=None)
        DIN[x['id']] = x
    return r


def sugerir_nota(texto):
    """Quando o que se escreveu não é nada conhecido: guardar como nota ou criar um lembrete."""
    t = _limpo(texto)
    if len(t) < 3 or t.startswith(('>', '/', '~', '=')) or re.match(r'^[\d\s.,+*/()%^-]+$', t):
        return []
    r = [dict(id='neb-nota-s', titulo='Guardar como nota: %s' % t, icone='carinaeos-notas', botao='Guardar',
              descricao='Fica em Documentos › Notas rápidas.md', fazer=lambda: guardar_nota(t))]
    dia, hora, resto = _ler_quando(_norm2(t))
    palavras = set(resto.split())
    titulo = ' '.join(w for w in t.split() if _norm2(w).strip(':') in palavras) or t
    if hora:
        r.append(dict(id='neb-lembrete-s', titulo='Criar lembrete: %s' % titulo, icone='carinaeos-calendario',
                      botao='Guardar', descricao='%s às %s — aparece no relógio e no Calendário' % (
                          dia.strftime('%d/%m/%Y'), hora), fazer=lambda: guardar_lembrete(titulo, dia, hora)))
    for x in r:
        x.update(controlo=None, frases=[], desc=None)
        DIN[x['id']] = x
    return r


def recentes(n=8):
    """Os últimos ficheiros abertos (o registo partilhado das aplicações: recently-used.xbel)."""
    import urllib.parse
    import xml.etree.ElementTree as ET
    f = os.path.expanduser('~/.local/share/recently-used.xbel')
    try:
        raiz = ET.parse(f).getroot()
    except Exception:
        return []
    vistos = []
    for b in raiz.iter('bookmark'):
        href = b.get('href') or ''
        if not href.startswith('file://'):
            continue
        p = urllib.parse.unquote(href[7:])
        if os.path.exists(p):
            vistos.append((b.get('visited') or b.get('modified') or '', p))
    vistos.sort(reverse=True)
    r, chaves = [], {}
    for _, p in vistos:
        try:
            chave = (os.path.basename(p), os.path.getsize(p) if os.path.isfile(p) else -1)
        except OSError:
            continue
        if chave in chaves:                       # o mesmo ficheiro por outro caminho (HD e rede)
            i = chaves[chave]
            if '/gvfs/' in r[i] and '/gvfs/' not in p:
                r[i] = p                          # fica o caminho do próprio PC
            continue
        chaves[chave] = len(r)
        r.append(p)
        if len(r) >= n:
            break
    return r


def onde(p):
    """A pasta de um ficheiro dita de forma legível (~/Imagens, Rede › 192.168.1.14 › hd › MODELOS 3D)."""
    d = os.path.dirname(p)
    m = re.match(r'^/run/user/\d+/gvfs/([a-z]+)-share:server=([^,/]+)(?:,share=([^,/]+))?[^/]*(.*)$', d) \
        or re.match(r'^/run/user/\d+/gvfs/([a-z]+):host=([^,/]+)()[^/]*(.*)$', d)
    if m:
        partes = ['Rede', m.group(2)] + ([m.group(3)] if m.group(3) else []) + [x for x in m.group(4).split('/') if x]
        return ' › '.join(partes)
    casa = os.path.expanduser('~')
    return '~' + d[len(casa):] if d == casa or d.startswith(casa + '/') else d


acao(id='neb-recentes', titulo='O que estava a fazer', icone='document-open-recent', botao='Abrir',
     frases=['recentes', 'documentos recentes', 'ficheiros recentes', 'arquivos recentes', 'o que estava a fazer',
             'ultimos ficheiros', 'ultimos arquivos', 'continuar o trabalho'],
     descricao='Os últimos ficheiros abertos', fazer=lambda: None)
acao(id='neb-notas', titulo='As minhas notas rápidas', icone='carinaeos-notas', botao='Abrir',
     frases=['notas', 'notas rapidas', 'as minhas notas', 'ver notas', 'minhas notas'],
     descricao='Para escrever uma: "nota: comprar pão"', fazer=abrir_notas)

# ---- Nebulosa, parte 4: ligações — o telemóvel (KDE Connect), o Bluetooth e o que copiou ----------------
_LIG = {'t': 0.0, 'lista': None, 'a_correr': False}


def _area_transferencia():
    if os.environ.get('WAYLAND_DISPLAY') and shutil.which('wl-paste'):
        return _cmd(['wl-paste', '-n'])
    if shutil.which('xclip'):
        return _cmd(['xclip', '-o', '-selection', 'clipboard'])
    return ''


def _enviar_copiado(dev):
    def f():
        t = _area_transferencia()
        if t:
            _bg(['kdeconnect-cli', '-d', dev, '--share-text', t])
            _bg(['notify-send', '-a', 'Nebulosa', '-i', 'smartphone', 'Enviado para o telemóvel', t[:120]])
    return f


def _ligacoes():
    p = []

    def junta(chave, titulo, descricao, icone, botao, fazer):
        p.append(dict(id='neb-l-' + chave, titulo=titulo, descricao=descricao, icone=icone, botao=botao,
                      fazer=fazer, controlo=None, frases=[], desc=None))
    if shutil.which('kdeconnect-cli'):
        ids = _cmd(['kdeconnect-cli', '-a', '--id-name-only'], timeout=6).splitlines()
        for linha in ids[:3]:
            dev, _, nome = linha.partition(' ')
            if not dev:
                continue
            nome = nome or 'telemóvel'
            junta('tocar-' + dev, 'Fazer tocar: %s' % nome, 'Para o encontrar pela casa (toca mesmo em silêncio)',
                  'smartphone', 'Tocar', lambda d=dev: _bg(['kdeconnect-cli', '-d', d, '--ring']))
            junta('texto-' + dev, 'Enviar o que copiou para: %s' % nome,
                  'O texto ou a ligação que está na área de transferência', 'edit-paste', 'Enviar',
                  _enviar_copiado(dev))
            junta('ficheiros-' + dev, 'Ver os ficheiros de: %s' % nome, 'Abre o telemóvel no Documentos',
                  'folder-remote', 'Abrir', lambda d=dev: _bg(['sh', '-c',
                  'kdeconnect-cli -d %s --mount >/dev/null 2>&1; sleep 1; '
                  'p=$(ls -d /run/user/$(id -u)/%s 2>/dev/null); xdg-open "${p:-$HOME}"' % (d, d)]))
        if not ids:
            junta('sem-tel', 'O telemóvel não está ligado',
                  'Abra o KDE Connect no telemóvel, na mesma rede Wi-Fi', 'smartphone', 'Abrir nas Configurações',
                  lambda: _bg(['carinaeos-configuracoes', 'celular']))
    else:
        junta('sem-tel', 'Ligar o telemóvel', 'Configurações › Celular', 'smartphone', 'Abrir nas Configurações',
              lambda: _bg(['carinaeos-configuracoes', 'celular']))
    # Bluetooth: os aparelhos emparelhados, com ligar/desligar
    if shutil.which('bluetoothctl') and bluetooth():
        for linha in _cmd(['bluetoothctl', 'devices', 'Paired']).splitlines()[:5]:
            partes = linha.split(' ', 2)
            if len(partes) < 3 or partes[0] != 'Device':
                continue
            mac, nome = partes[1], partes[2]
            ligado = 'Connected: yes' in _cmd(['bluetoothctl', 'info', mac])
            if ligado:
                junta('bt-' + mac, '%s (ligado)' % nome, 'Bluetooth', 'preferences-system-bluetooth', 'Desligar',
                      lambda m=mac: _bg(['bluetoothctl', 'disconnect', m]))
            else:
                junta('bt-' + mac, nome, 'Bluetooth — emparelhado, não ligado', 'preferences-system-bluetooth',
                      'Ligar', lambda m=mac: _bg(['bluetoothctl', 'connect', m]))
    return p


def ligacoes(pronto=None):
    """Telemóvel e Bluetooth (guardado 20 s; calcula em fundo e chama pronto() quando acabar)."""
    if _LIG['lista'] is not None and time.time() - _LIG['t'] < 20:
        return _LIG['lista']
    _LIG['pronto'] = pronto           # avisa quem pediu por último (a pessoa continua a escrever)
    if not _LIG['a_correr']:
        _LIG['a_correr'] = True

        def t():
            try:
                lista = _ligacoes()
            except Exception:
                lista = []
            for x in lista:
                f = x['fazer']

                def depois(f=f):
                    f()
                    _LIG['t'] = 0.0
                x['fazer'] = depois
                DIN[x['id']] = x
            _LIG.update(lista=lista, t=time.time(), a_correr=False)
            if _LIG.get('pronto'):
                _LIG['pronto']()
        threading.Thread(target=t, daemon=True).start()
    return None


acao(id='neb-ligacoes', titulo='Telemóvel e aparelhos', icone='smartphone', botao='Abrir',
     frases=['telemovel', 'celular', 'telefone', 'onde esta o meu telemovel', 'encontrar o telemovel',
             'tocar o telemovel', 'enviar para o telemovel', 'auscultadores', 'fones', 'colunas bluetooth',
             'ligar os auscultadores', 'ligar os fones', 'aparelhos', 'dispositivos', 'kde connect'],
     descricao='O telemóvel (KDE Connect) e os aparelhos Bluetooth', fazer=lambda: None)
acao(id='neb-clip', titulo='O que copiei', icone='edit-paste', botao='Ver',
     frases=['o que copiei', 'area de transferencia', 'historico de copiar', 'copiar e colar', 'ctrl c'],
     descricao='Tudo o que copiou com Ctrl+C', fazer=lambda: None)

# ---- Nebulosa: "baixar chrome", "instalar gimp", "quero o vlc" → o cartão da Órbita para instalar ---------
CATALOGO = os.path.expanduser('~/.cache/carinaeos/orbita/catalogo.json')
FLATHUB_REPO = 'https://dl.flathub.org/repo/flathub.flatpakrepo'
_CAT = {'mtime': 0, 'apps': []}
_PEDIR_APP = re.compile(r'^(?:baixar|transferir|descarregar|instalar|download|quero|preciso de|preciso do|preciso da|'
                        r'arranjar|onde baixo|como instalo|como instalar|instala|baixa)\s+(?:o |a |os |as |um |uma )?(.+)$')
_ORIGEM = {'flathub': 'Flathub', 'deb': 'Debian', 'site': 'Site, numa janela própria', 'appimage': 'AppImage'}


def _catalogo():
    try:
        m = os.path.getmtime(CATALOGO)
    except OSError:
        return None
    if m != _CAT['mtime']:
        try:
            apps = json.load(open(CATALOGO, encoding='utf-8')).get('apps', [])
        except Exception:
            return None
        for a in apps:
            a['_nome'] = norm(a.get('nome', ''))
            a['_busca'] = norm(' '.join([a.get('nome', ''), a.get('resumo', ''), a.get('id', ''), a.get('dev', ''),
                                         a.get('apelidos', '')] + [str(o.get('ref', '')) for o in a.get('origens', [])]))
        _CAT.update(mtime=m, apps=apps)
    return _CAT['apps']


_NOMES = {'t': 0.0, 'nomes': {}}


def _nomes_no_lancador():
    """Os nomes das aplicações que já estão no lançador (instaladas por qualquer via: .deb do site, etc.)."""
    if time.time() - _NOMES['t'] > 60:
        import glob
        nomes = {}
        for d in ('/usr/share/applications', '/usr/local/share/applications', '~/.local/share/applications',
                  '/var/lib/flatpak/exports/share/applications', '~/.local/share/flatpak/exports/share/applications'):
            for f in glob.glob(os.path.join(os.path.expanduser(d), '*.desktop')):
                try:
                    for l in open(f, encoding='utf-8', errors='ignore'):
                        if l.startswith('Name='):
                            nomes.setdefault(norm(l[5:]), f)
                            break
                except OSError:
                    pass
        _NOMES.update(t=time.time(), nomes=nomes)
    return _NOMES['nomes']


def _instalado(a):
    if a.get('_nome') and a['_nome'] in _nomes_no_lancador():
        return True
    for o in a.get('origens', []):
        if o['tipo'] == 'flathub' and o.get('ref') and \
                (os.path.isdir(os.path.expanduser('~/.local/share/flatpak/app/' + o['ref']))
                 or os.path.isdir('/var/lib/flatpak/app/' + o['ref'])):
            return True
        if o['tipo'] == 'deb' and o.get('ref') and \
                'install ok installed' in _cmd(['dpkg-query', '-W', '-f=${Status}', o['ref']]):
            return True
    return False


def _instalar(a, o):
    nome = a.get('nome', '')
    if o['tipo'] == 'flathub':
        cmd = ('notify-send -a Nebulosa -i system-software-install "A instalar %(n)s" "Do Flathub. Avisa quando acabar."; '
               'flatpak remote-add --user --if-not-exists flathub %(repo)s && '
               'flatpak install --user -y --noninteractive flathub %(ref)s '
               '&& notify-send -a Nebulosa -i emblem-ok-symbolic "Pronto: %(n)s" "Já está no lançador." '
               '|| notify-send -a Nebulosa -i dialog-warning "Não foi possível instalar %(n)s" "Experimente na Órbita."'
               ) % dict(n=nome.replace('"', ''), repo=FLATHUB_REPO, ref=shlex.quote(o['ref']))
        return lambda: _bg(['sh', '-c', cmd])
    if o['tipo'] == 'deb':          # pede a senha (o carinae-instalar avisa no início e no fim)
        return lambda: _bg(['carinae-instalar', '--apt', o['ref']])
    if o['tipo'] == 'site':
        ic = a.get('icone', '') if str(a.get('icone', '')).startswith('https://') else ''
        return lambda: _bg(['carinae-instalar', '--site', o['ref'], nome, ic, a['id']])
    # AppImage: ninguém o verifica — a Órbita mostra o aviso e pede confirmação
    return lambda: _bg(['carinaeos-orbita', '--procurar', nome])


def pedido_loja(texto):
    """'baixar chrome' → até 3 cartões da Órbita, com o botão para instalar (ou abrir, se já estiver)."""
    m = _PEDIR_APP.match(norm(texto))
    if not m or len(m.group(1).strip()) < 2:
        return []
    q = m.group(1).strip()
    apps = _catalogo()
    r = []
    if apps is None:
        r.append(dict(id='neb-loja-abrir', titulo='Procurar "%s" na Órbita' % q, icone='carinaeos-orbita',
                      botao='Abrir a Órbita', descricao='A loja prepara o catálogo da primeira vez',
                      fazer=lambda: _bg(['carinaeos-orbita', '--procurar', q])))
    else:
        palavras = q.split()
        achados = [a for a in apps if all(p in a['_busca'] for p in palavras)]
        # os AppImage ninguém os verifica: só aparecem se não houver mais nada
        seguros = [a for a in achados if a['origens'][0]['tipo'] != 'appimage']
        achados = seguros or achados

        def ordem(a):
            n = a['_nome']
            nivel = 0 if n == q else 1 if re.search(r'(^| )%s( |$)' % re.escape(q), n) else \
                2 if n.startswith(q) else 3 if q in n else 4
            o = a['origens'][0]
            seg = {'flathub': 0 if o.get('verificado') else 1, 'site': 1, 'deb': 2}.get(o['tipo'], 3)
            return (nivel, seg, len(n), n)
        achados.sort(key=ordem)
        for a in achados[:3]:
            o = a['origens'][0]
            onde_ = _ORIGEM.get(o['tipo'], o['tipo']) + (' verificado' if o.get('verificado') else '')
            ic = a.get('icone') or ''
            ic = ic if ic.startswith('/') and os.path.exists(ic) else 'carinaeos-orbita'
            resumo = ' '.join(re.sub(r'<[^>]+>', ' ', a.get('resumo') or '').split())
            if _instalado(a):
                desk = _nomes_no_lancador().get(a['_nome'])
                abrir = (lambda f=desk: _bg(['gio', 'launch', f])) if desk else \
                    (lambda n=a['nome']: _bg(['carinaeos-orbita', '--procurar', n]))
                r.append(dict(id='neb-loja-' + a['id'], titulo='%s (já instalado)' % a['nome'], icone=ic,
                              botao='Abrir', descricao=resumo or onde_, fazer=abrir))
            else:
                r.append(dict(id='neb-loja-' + a['id'], titulo='Instalar %s' % a['nome'], icone=ic,
                              botao='Ver na Órbita' if o['tipo'] == 'appimage' else 'Instalar',
                              descricao='%s · %s' % (resumo, onde_) if resumo else onde_, fazer=_instalar(a, o)))
        r.append(dict(id='neb-loja-mais', titulo='Ver "%s" na Órbita' % q, icone='carinaeos-orbita', botao='Abrir',
                      descricao='Todas as versões e mais detalhes' if achados else 'Não encontrei aqui; procurar na loja',
                      fazer=lambda: _bg(['carinaeos-orbita', '--procurar', q])))
    for x in r:
        x.update(controlo=None, frases=[], desc=None)
        DIN[x['id']] = x
    return r

VOCABULARIO = sorted({p for a in A for f in a['frases'] for p in norm(f).split() if len(p) > 2})


def _parecido(a, b):
    return difflib.SequenceMatcher(None, a, b).ratio()


def reconhecer(texto, n=2):
    """As acoes que correspondem ao pedido, com pontuacao (tolera erros de escrita)."""
    q = norm(texto)
    if len(q) < 3:
        return []
    qp = q.split()
    res = []
    for a in A:
        melhor = 0.0
        for f in a['frases'] + [norm(a['titulo'])]:
            f = norm(f)
            if q == f:
                s = 1.0
            elif f.startswith(q) or q.startswith(f):
                s = 0.9 * min(len(q), len(f)) / max(len(q), len(f)) + 0.1
            else:
                fp = f.split()
                # cada palavra pedida tem de existir (ou quase) na frase
                acertos = sum(max((_parecido(w, x) for x in fp), default=0) for w in qp) / len(qp)
                s = 0.6 * acertos + 0.4 * _parecido(q, f)
            melhor = max(melhor, s)
        if melhor >= 0.72:
            res.append((melhor, a))
    res.sort(key=lambda x: -x[0])
    if not res:
        return []
    topo = res[0][0]
    return [a for p, a in res[:n] if p >= topo - 0.03]


def correcoes(texto, extra=()):
    """Palavras parecidas com a ultima escrita (os botoezinhos por cima da caixa de pesquisa)."""
    q = norm(texto).split()
    if not q or len(q[-1]) < 3:
        return []
    ultima = q[-1]
    vocab = list(VOCABULARIO) + [norm(x) for x in extra]
    c = [w for w in difflib.get_close_matches(ultima, vocab, n=4, cutoff=0.72) if w != ultima]
    vistos = []
    for w in c:
        if w not in vistos:
            vistos.append(w)
    return vistos[:3]
