#!/usr/bin/python3
# CarinaeOS — o widget Casa fala com o Home Assistant por aqui (a mesma ligação da app Casa, em
# ~/.config/carinaeos/casa.json). O token nunca passa para o ambiente: fica só neste programa.
#   widgets-casa.py estado                  -> {"ligado": bool, "nome": "Casa"}
#   widgets-casa.py lista                   -> todas as entidades (para escolher)
#   widgets-casa.py ver ID [ID ...]         -> só essas
#   widgets-casa.py alternar ID [on|off]    -> ligar/desligar/carregar (luz, interruptor, cena, botão…)
#   widgets-casa.py brilho ID PCT | valor ID V | temperatura ID G | media ID anterior|seguinte|pausa
import json
import sys
import urllib.error
import urllib.parse

sys.path[0:0] = ['/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum']   # o mais novo primeiro
try:
    import casa_ha as HA
except ImportError:
    print(json.dumps({"erro": "sem-casa"}))
    sys.exit(0)

CAMPOS = ('id', 'dominio', 'nome', 'estado', 'unidade', 'classe', 'brilho', 'temperatura', 'alvo', 'icone',
          'humidade', 'titulo_media', 'artista', 'volume', 'minimo', 'maximo', 'passo', 'posicao')


def curto(e):
    return {k: e.get(k) for k in CAMPOS if e.get(k) not in (None, '', [], -1) or k in ('id', 'estado', 'nome')}


def so_estas(cfg, ids):
    """17/12: pergunta só pelas entidades do widget (antes pedia as da casa toda de 10 em 10 s)."""
    if len(ids) > 12:
        return [e for e in HA.entidades(cfg) if e['id'] in ids]
    estados = []
    for i in sorted(ids):
        try:
            estados.append(HA.pedido(cfg, '/api/states/' + urllib.parse.quote(i), timeout=8))
        except urllib.error.HTTPError as e:
            if e.code != 404:             # 404: já não existe no Home Assistant
                raise
    original = HA.pedido
    HA.pedido = lambda *a, **k: [s for s in estados if s]
    try:
        return HA.entidades(cfg)          # a mesma tradução de sempre
    finally:
        HA.pedido = original


def main(a):
    cfg = HA.ler()
    if not a or a[0] == 'estado':
        return {"ligado": HA.ligado(cfg), "nome": cfg.get('nome') or 'Casa'}
    if not HA.ligado(cfg):
        return {"erro": "desligado"}
    c = a[0]
    try:
        if c == 'lista':
            return {"entidades": [curto(e) for e in HA.entidades(cfg)
                                  if e['dominio'] not in ('zone', 'event', 'image', 'update', 'calendar', 'todo')]}
        if c == 'ver':
            quero = set(a[1:])
            return {"nome": cfg.get('nome') or 'Casa',
                    "entidades": [curto(e) for e in so_estas(cfg, quero)]}
        if c == 'alternar':
            HA.alternar(a[1], None if len(a) < 3 else a[2] == 'on', cfg)
        elif c == 'brilho':
            HA.brilho(a[1], float(a[2]), cfg)
        elif c == 'valor':
            HA.valor(a[1], a[2], cfg)
        elif c == 'temperatura':
            HA.temperatura(a[1], float(a[2]), cfg)
        elif c == 'media':
            HA.media(a[1], a[2], cfg)
        else:
            return {"erro": "comando"}
        return {"ok": True}
    except Exception as e:        # sem rede, Home Assistant desligado, token recusado…
        return {"erro": "ha", "texto": str(getattr(e, 'reason', e))[:200]}


print(json.dumps(main(sys.argv[1:])))
