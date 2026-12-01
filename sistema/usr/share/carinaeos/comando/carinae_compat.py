# CarinaeOS — o Comando na sessão CarinaeOS (Gravidade + Aurora): o que era do KDE vai para as peças nossas.
# (escrito pelo ferramentas/ajustar-comando.py do carinaeos-ambiente)
import os
import subprocess

CASA = os.path.expanduser('~')
CFG = os.path.join(CASA, '.config', 'carinaeos')


def carinae():
    return os.environ.get('XDG_CURRENT_DESKTOP', '').startswith('CarinaeOS')


_KG = 'qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut '
TABELA = {
    'qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptReboot': 'carinae-sessao reiniciar',
    'qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptShutDown': 'carinae-sessao desligar',
    'qdbus6 org.kde.LogoutPrompt /LogoutPrompt promptLogout': 'carinae-sessao sair',
    'loginctl lock-session': 'carinae-sessao bloquear',
    _KG + 'Overview': 'aurora --enviar lancador',
    _KG + "'Show Desktop'": 'aurora --enviar mesa',
    _KG + 'Show Desktop': 'aurora --enviar mesa',
    'kcmshell6 kcm_networkmanagement': 'carinaeos-configuracoes wifi',
    'kcmshell6 kcm_bluetooth': 'carinaeos-configuracoes bluetooth',
    'kcmshell6 kcm_pulseaudio': 'carinaeos-configuracoes som',
    'kcmshell6 kcm_kscreen': 'carinae-telas',
    'carinaeos-fundo --proximo': 'aurora --enviar papel-seguinte',
    'dolphin trash:/': 'carinaeos-arquivos "$HOME/.local/share/Trash/files"',
    # captura de tela: a nossa (carinae-captura), não o Spectacle
    'spectacle': 'carinae-captura',
    'spectacle -r': 'carinae-captura regiao',
}
# os atalhos do KWin que o Comando usava -> o mesmo na Gravidade
KWIN = {
    'Window Quick Tile Left': 'xdotool key --clearmodifiers super+Left',
    'Window Quick Tile Right': 'xdotool key --clearmodifiers super+Right',
    'Window Maximize': 'xdotool key --clearmodifiers super+Up',
    'Show Desktop': 'aurora --enviar mesa',
    'Overview': 'aurora --enviar lancador',
}


def traduzir(cmd):
    if not carinae():
        return cmd
    if isinstance(cmd, (list, tuple)):
        s = cmd[2] if len(cmd) == 3 and list(cmd[:2]) == ['sh', '-c'] else ' '.join(cmd)
        novo = TABELA.get(s)
        return ['sh', '-c', novo] if novo else cmd
    return TABELA.get(cmd, cmd)


# brilho por software em todos os monitores (o mesmo da central de ajustes da Aurora)
def brilho():
    try:
        return max(0.3, min(1.0, float(open(os.path.join(CFG, 'brilho')).read().strip())))
    except (OSError, ValueError):
        return 1.0


def definir_brilho(v):
    v = max(0.3, min(1.0, v))
    try:
        luz = open(os.path.join(CFG, 'luz-noturna')).read().strip() == '1'
    except OSError:
        luz = False
    gama = '1.0:0.84:0.66' if luz else '1:1:1'
    os.makedirs(CFG, exist_ok=True)
    with open(os.path.join(CFG, 'brilho'), 'w') as f:
        f.write('%.2f\n' % v)
    subprocess.Popen(['sh', '-c', "for o in $(xrandr --query | awk '/ connected/{print $1}'); do "
                      "xrandr --output \"$o\" --gamma %s --brightness %.2f; done" % (gama, v)],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def nao_incomodar(ligar):
    os.makedirs(CFG, exist_ok=True)
    f = os.path.join(CFG, 'nao-incomodar')
    if ligar:
        open(f, 'w').close()
    elif os.path.exists(f):
        os.remove(f)
