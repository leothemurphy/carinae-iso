#!/usr/bin/env python3
"""CarinaeOS — passa a varredura do PC (varredura.tar.gz, feita pelo ferramentas/varrer.sh) para a pasta
sistema/ desta ISO: só o que é do CarinaeOS, sem nada pessoal, sem cópias antigas (.antes-*) e sem o que
é específico daquele PC (NVIDIA antiga, VirtualBox, partilhas de rede, monitores).

    python3 ferramentas/curar.py /caminho/varredura.tar.gz

Reescreve sistema/ por inteiro e escreve ferramentas/curar-relatorio.txt (o que entrou e o que ficou de fora).
"""
import os, re, sys, shutil, tarfile, tempfile

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
DEST = os.path.join(RAIZ, 'sistema')

ENTRA = [r'^usr/local/bin/(carinae|carinaeos|startcarinae|gravidade|aurora|eta)',
         r'^usr/local/bin/(dolphin|xdg-open)$',
         r'^usr/local/sbin/carinaeos-(?!montar-rede)',
         r'^usr/local/libexec/carinaeos',
         r'^usr/local/lib/(carinaeos|systemd)/',
         r'^usr/local/share/(carinaeos|carinaeos-wl|icons|applications)/',
         r'^usr/bin/carinaeos-',
         r'^opt/carinae-',
         r'^usr/lib/live/config/[^/]*carinaeos',
         r'^usr/lib/carinaeos/',
         r'^usr/lib/(modules-load\.d|sysctl\.d|tmpfiles\.d)/[^/]*carinaeos',
         r'^usr/lib/systemd/(system|user)/(carinae|[^/]+\.service\.d/carinaeos)',
         r'^usr/lib/udev/rules\.d/60-carinaeos',
         r'^usr/share/carinaeos/',
         r'^usr/share/applications/carinae',
         r'^usr/share/icons/(WhiteSur|WhiteSur-dark|WhiteSur-light|CarinaeOS|default|breeze|breeze-dark)/',
         r'^usr/share/icons/CarinaeOS-Cursor[^/]*/',   # os cursores (o ecrã de entrada e as Configurações usam-nos)
         r'^usr/share/icons/hicolor/.*carinae',
         r'^usr/share/themes/WhiteSur',
         r'^usr/share/wallpapers/CarinaeOS-',
         r'^usr/share/backgrounds/carinaeos',
         r'^usr/share/gnome-background-properties/carinaeos',
         r'^usr/share/sddm/themes/carinaeos/',
         r'^usr/share/(xsessions|wayland-sessions)/',
         r'^usr/share/xdg-desktop-portal/carinaeos',
         r'^usr/share/xdg-desktop-portal/portals/carinaeos',
         r'^usr/share/dbus-1/services/org\.freedesktop\.impl\.portal\.desktop\.carinaeos',
         r'^usr/share/icons/\.carinaeos-pastas-originais\.tar$',
         r'^usr/share/polkit-1/actions/org\.carinaeos',
         r'^usr/share/color-schemes/CarinaeOS',
         r'^usr/share/Kvantum/CarinaeOS',
         r'^usr/share/images/(desktop-base|vendor-logos)',
         r'^usr/share/desktop-base/',
         r'^usr/share/doc/carinaeos',
         r'^usr/share/dbus-1/services/org\.carinaeos',
         r'^etc/NetworkManager/conf\.d/90-carinaeos',
         r'^etc/apt/apt\.conf\.d/(20auto-upgrades|50unattended-upgrades|52carinaeos|80carinaeos)',
         r'^etc/apt/preferences\.d/carinaeos-sid$',
         r'^etc/apt/sources\.list\.d/carinaeos-sid\.list$',
         r'^etc/carinaeos/(escudo\.json|firewall\.nft)$',
         r'^etc/(chromium|opt/chrome)/policies/',
         r'^etc/firefox/policies/',
         r'^etc/default/grub\.d/carinaeos\.cfg$',
         r'^etc/fail2ban/jail\.d/carinaeos',
         r'^etc/fonts/conf\.d/(10-hinting-slight|70-no-bitmaps)',
         r'^etc/gtk-[34]\.0/settings\.ini$',
         r'^etc/(issue|issue\.net|lsb-release|motd)$',
         r'^etc/pam\.d/(carinae-bloqueio|sddm|login|su|su-l)$',
         r'^etc/security/pwquality\.conf$',
         r'^etc/polkit-1/rules\.d/10-carinaeos',
         r'^etc/sddm\.conf$', r'^etc/sddm\.conf\.d/',
         r'^etc/ssh/sshd_config\.d/10-carinaeos',
         r'^etc/sysctl\.d/[^/]*carinaeos',
         r'^etc/systemd/coredump\.conf\.d/',
         r'^etc/systemd/system/carinaeos-(convidado|escudo|escudo-socorro|firewall)\.service$',
         r'^etc/systemd/user/carinaeos-calendarios\.service\.d/',
         r'^etc/systemd/zram-generator\.conf$',
         r'^etc/systemd/journald\.conf\.d/50-carinaeos',
         r'^etc/xdg/autostart/carinaeos-',
         r'^etc/xdg/(fastfetch/|mimeapps\.list$|kdeglobals$|Kvantum/)',
         r'^etc/X11/default-display-manager$']

# nunca entra (mesmo que uma regra acima o apanhe)
FORA = [r'\.antes', r'\.bom$', r'\.com-tema$', r'\.copia$', r'\.removidos', r'\.dpkg-(old|new|dist)$',
        r'__pycache__', r'\.pyc$', r'\.orig$', r'~$',
        r'smb-.*\.cred', r'montar-rede', r'(senha|token|segredo|secret)s?\.(json|txt|conf)$',
        r'/marca/antigo-', r'escondida-carinaeos$',
        r'calamares',   # o Calamares saiu da ISO (22/12): o instalador é o do CarinaeOS
        # as apps próprias de código fechado entram só pelos .deb (hook 0300-apps-proprias): nada delas
        # instalado à mão no PC (código, cópias antigas, lançadores e ícones repetidos)
        r'^usr/local/(.*/)?avanti[^/]*$', r'^usr/local/share/avanti/',
        r'/[^/]*-antes-[^/]*\.tar(\.gz)?$',   # cópias de segurança em arquivo (pastas-antes-g9.tar.gz)
        r'^usr/local/(.*/)?carinae-(planilha|dossie)[^/]*$', r'^usr/local/share/carinae-(planilha|dossie)/']

# as sessões que o PC esconde (renomeadas para *.escondida-carinaeos) também saem da ISO: anotadas para o hook
ESCONDER = []

def entra(p):
    return any(re.search(r, p) for r in ENTRA) and not any(re.search(r, p) for r in FORA)

def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    tmp = tempfile.mkdtemp()
    with tarfile.open(sys.argv[1]) as t:
        nomes = t.getnames()
        sim = set(n for n in nomes if not n.startswith('v/') and entra(n))
        nao = sorted(n for n in nomes if not n.startswith('v/') and n not in sim)
        for n in nomes:
            if n.endswith('.escondida-carinaeos'):
                ESCONDER.append('/' + n[:-len('.escondida-carinaeos')])
        membros = [m for m in t.getmembers() if m.name in sim and (m.isfile() or m.issym())]
        t.extractall(tmp, members=membros, filter='tar')
    if os.path.isdir(DEST):
        shutil.rmtree(DEST)
    for d in ('usr', 'etc', 'opt'):
        if os.path.isdir(os.path.join(tmp, d)):
            shutil.copytree(os.path.join(tmp, d), os.path.join(DEST, d), symlinks=True)
    shutil.rmtree(tmp)
    # ATENÇÃO (22/12): estes ficheiros substituem os do PC por inteiro. Se o PC mudar um deles, é preciso fundir
    # outra vez (git merge-file com a versão do PC de antes), senão a ISO volta à versão antiga — foi o que
    # aconteceu ao menu do botão direito, às Configurações e ao startcarinae entre 02/12 e 22/12.
    # O curar.py avisa: ver «so-iso mais antigos do que o PC» no relatório.
    # ferramentas/so-iso/: o que a ISO tem de ter diferente do PC e que uma varredura nova não pode desfazer —
    # a foto de reserva (no PC é a do dono; na ISO é o logótipo) e os acertos que só contam num sistema acabado
    # de instalar ou na sessão ao vivo (Primeiros passos, atalho Instalar, 4 áreas, Cor e vidro da Dock…)
    so_iso = os.path.join(AQUI, 'so-iso')
    # a versão do PC com que cada acerto foi fundido (so-iso-base.txt): se o PC já tem outra, a ISO ia
    # voltar atrás nesse ficheiro — avisa (e fica no relatório) para se fundir outra vez
    import hashlib
    bases = {}
    try:
        for ln in open(os.path.join(AQUI, 'so-iso-base.txt'), encoding='utf-8'):
            if '  ' in ln.strip():
                m5, rel = ln.strip().split('  ', 1)
                bases[rel] = m5
    except OSError:
        pass
    desatualizados = []
    for raiz, _, fichs in os.walk(so_iso):
        for n in fichs:
            rel = os.path.relpath(os.path.join(raiz, n), so_iso)
            pc = os.path.join(DEST, rel)
            m5pc = hashlib.md5(open(pc, 'rb').read()).hexdigest() if os.path.isfile(pc) else None
            m5so = hashlib.md5(open(os.path.join(raiz, n), 'rb').read()).hexdigest()
            # (se o PC já tem igual ao acerto — p. ex. a mudança foi instalada lá — não há nada a fundir)
            if m5pc and rel in bases and m5pc != bases[rel] and m5pc != m5so:
                desatualizados.append(rel)
    for rel in desatualizados:
        print('AVISO: o PC mudou %s depois da última fusão do acerto da ISO (ferramentas/so-iso): fundir outra vez' % rel)
    for raiz, _, fichs in os.walk(so_iso):
        for n in fichs:
            org = os.path.join(raiz, n)
            dst = os.path.join(DEST, os.path.relpath(org, so_iso))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(org, dst)
    os.makedirs(os.path.join(DEST, 'usr/share/carinaeos'), exist_ok=True)
    with open(os.path.join(DEST, 'usr/share/carinaeos/sessoes-escondidas.txt'), 'w') as f:
        f.write('\n'.join(sorted(ESCONDER)) + '\n')
    with open(os.path.join(AQUI, 'curar-relatorio.txt'), 'w') as f:
        f.write('ENTRARAM (%d)\n' % len(membros))
        f.write('\nFICARAM DE FORA (%d)\n' % len(nao))
        f.write('\n'.join(nao) + '\n')
    print('sistema/: %d ficheiros; de fora: %d (ver ferramentas/curar-relatorio.txt)' % (len(membros), len(nao)))

main()
