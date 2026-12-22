# CarinaeOS — recibos de instalação: o que cada instalação pôs no computador, para a desinstalação tirar tudo.
# Um ficheiro JSON por app em ~/.local/share/carinaeos/recibos/. Escrito pelo carinae-instalar; lido pelas
# Configurações › Aplicativos (instalados.py). Sem recibo (apps instalados antes disto), a desinstalação
# funciona na mesma, pelo que se consegue descobrir.
#
#   {"id", "nome", "tipo": deb|flatpak|appimage|programa|site, "data",
#    "desktops": [...], "ficheiros": [...], "pastas": [...],
#    "pacote": "nome-deb", "pecas": [pacotes que vieram para o app abrir], "flatpak": "org.x.App",
#    "origem": ficheiro de onde se instalou}
import hashlib
import json
import os
import time

PASTA = os.path.join(os.path.expanduser('~'), '.local/share/carinaeos/recibos')


def _ficheiro(ident):
    return os.path.join(PASTA, hashlib.sha1(ident.encode()).hexdigest()[:16] + '.json')


def gravar(ident, **campos):
    campos['id'] = ident
    campos.setdefault('data', int(time.time()))
    os.makedirs(PASTA, exist_ok=True)
    p = _ficheiro(ident)
    with open(p + '.tmp', 'w', encoding='utf-8') as f:
        json.dump(campos, f, ensure_ascii=False, indent=1)
    os.replace(p + '.tmp', p)
    return p


def todos():
    res = []
    try:
        nomes = os.listdir(PASTA)
    except OSError:
        return res
    for n in nomes:
        if n.endswith('.json'):
            try:
                with open(os.path.join(PASTA, n), encoding='utf-8') as f:
                    r = json.load(f)
                if isinstance(r, dict) and r.get('id'):
                    r['_ficheiro'] = os.path.join(PASTA, n)
                    res.append(r)
            except (OSError, ValueError):
                pass
    return res


def de(desktop='', pacote='', flatpak=''):
    """O recibo de um app, pelo .desktop, pelo pacote ou pelo id do Flatpak (o que se souber)."""
    b = os.path.basename(desktop or '')
    for r in todos():
        if b and any(os.path.basename(d) == b for d in r.get('desktops', [])):
            return r
        if pacote and r.get('pacote') == pacote:
            return r
        if flatpak and r.get('flatpak') == flatpak:
            return r
    return None


def apagar(r):
    try:
        os.remove(r['_ficheiro'])
    except (OSError, KeyError, TypeError):
        pass


def pecas_em_uso(exceto_id):
    """As peças (pacotes) que OUTROS apps instalados ainda precisam (não se tiram com este)."""
    usadas = set()
    for r in todos():
        if r.get('id') != exceto_id:
            usadas.update(r.get('pecas', []))
    return usadas
