#!/usr/bin/python3
"""CarinaeOS — Armazenamento (como o do Android): os discos, o que ocupa cada um, e limpar/otimizar sem estragar.
carinaeos-armazenamento [limpar]"""
import json
import os
import subprocess
import sys
import threading
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import analise as A  # noqa: E402

ROOT = os.environ.get('CARINAE_ARM_ROOT') or '/usr/local/libexec/carinaeos/armazenamento-root'
GUARDA = os.path.join(A.HOME, '.cache', 'carinaeos', 'armazenamento')
UNIT_DIR = os.path.join(A.HOME, '.config', 'systemd', 'user')
AUTO = 'carinaeos-armazenamento-auto'
LOG = os.path.join(A.HOME, '.cache', 'carinaeos', 'armazenamento.log')


def registo(t):
    try:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, 'a', encoding='utf-8') as f:
            f.write('%s %s\n' % (time.strftime('%d/%m %H:%M:%S'), t))
    except OSError:
        pass


def main():
    sys.path.insert(0, os.environ.get('CARINAE_COMUM') or next(
        (d for d in ('/usr/local/share/carinaeos/comum', '/usr/share/carinaeos/comum') if os.path.isdir(d)),
        '/usr/local/share/carinaeos/comum'))
    from base import iniciar
    from PySide6.QtCore import Property, QObject, QProcess, QTimer, Signal, Slot

    class Armazenamento(QObject):
        mudou = Signal()
        aviso = Signal(str)
        _chegou = Signal(str, 'QVariant')

        def __init__(self):
            super().__init__()
            self._discos, self._sel = [], 0
            self._analise, self._a_analisar, self._prog = {}, False, ''
            self._ferr, self._a_medir = [], False
            self._otim = {}
            self._rever_tipo, self._rever, self._a_rever, self._rever_prog = '', [], False, ''
            self._ocupado, self._passo = False, ''
            self._parar = False
            self._pagina = 'limpar' if 'limpar' in sys.argv[1:] else 'disco'
            self._chegou.connect(self._tratar)
            self.atualizarDiscos()
            QTimer.singleShot(50, lambda: self.escolher(0))
            QTimer.singleShot(400, self.medirFerramentas)

        # ── propriedades
        @Property('QVariantList', notify=mudou)
        def discos(self): return self._discos
        @Property(int, notify=mudou)
        def sel(self): return self._sel
        @Property('QVariantMap', notify=mudou)
        def analise(self): return self._analise
        @Property(bool, notify=mudou)
        def aAnalisar(self): return self._a_analisar
        @Property(str, notify=mudou)
        def progresso(self): return self._prog
        @Property('QVariantList', notify=mudou)
        def ferramentas(self): return self._ferr
        @Property(bool, notify=mudou)
        def aMedir(self): return self._a_medir
        @Property('QVariantMap', notify=mudou)
        def otimizar(self): return self._otim
        @Property(str, notify=mudou)
        def reverTipo(self): return self._rever_tipo
        @Property('QVariantList', notify=mudou)
        def rever(self): return self._rever
        @Property(bool, notify=mudou)
        def aRever(self): return self._a_rever
        @Property(str, notify=mudou)
        def reverProgresso(self): return self._rever_prog
        @Property(bool, notify=mudou)
        def ocupado(self): return self._ocupado
        @Property(str, notify=mudou)
        def passo(self): return self._passo
        @Property(str, notify=mudou)
        def paginaInicial(self): return self._pagina
        @Property(bool, notify=mudou)
        def automatica(self):
            return os.path.exists(os.path.join(UNIT_DIR, 'timers.target.wants', AUTO + '.timer'))
        @Property('qlonglong', notify=mudou)
        def recuperavel(self):
            return sum(int(f.get('bytes') or 0) for f in self._ferr if f.get('grupo') == 'limpar' and f.get('id') not in ('arquivo',))

        # ── trabalho em segundo plano: o resultado volta pelo sinal _chegou (fio principal)
        def _fundo(self, nome, fn):
            def corre():
                try:
                    r = fn()
                except Exception as e:      # nunca deixa a janela pendurada
                    registo('%s falhou: %r' % (nome, e))
                    r = {'_erro': str(e)}
                self._chegou.emit(nome, r)
            threading.Thread(target=corre, daemon=True).start()

        @Slot(str, 'QVariant')
        def _tratar(self, nome, r):
            if isinstance(r, dict) and r.get('_erro'):
                self.aviso.emit('Não consegui: %s' % r['_erro'])
            if nome == 'discos':
                if isinstance(r, list):
                    self._discos = [self._enfeitar(d) for d in r]
                    self._sel = min(self._sel, max(0, len(self._discos) - 1))
            elif nome.startswith('analise:'):
                ponto = nome[8:]
                self._a_analisar = False
                if isinstance(r, dict) and r.get('cats') is not None and not r.get('interrompido'):
                    self._guardar(ponto, r)
                    if self._disco() and self._disco()['ponto'] == ponto:
                        self._analise = self._preparar(r)
            elif nome == 'otimizar':
                self._otim = r if isinstance(r, dict) and not r.get('_erro') else {}
            elif nome == 'ferramentas':
                self._a_medir = False
                if isinstance(r, list):
                    for f in r:
                        f['tamanho'] = A.legivel(f.get('bytes') or 0)
                        for i in f.get('itens') or []:
                            i['tamanho'] = A.legivel(i.get('bytes') or 0)
                    self._ferr = r
            elif nome.startswith('rever:'):
                self._a_rever = False
                if nome[6:] == self._rever_tipo and isinstance(r, list):
                    self._rever = r
            elif nome == 'limpo':
                self._ocupado = False
                self._passo = ''
                if isinstance(r, dict) and not r.get('_erro'):
                    self.aviso.emit(r.get('msg') or 'Feito.')
                self._depois_de_limpar()
            self.mudou.emit()

        def _enfeitar(self, d):
            d['usadoTexto'] = A.legivel(d['usado'])
            d['totalTexto'] = A.legivel(d['usado'] + d['livre'])
            d['livreTexto'] = A.legivel(d['livre'])
            return d

        def _disco(self):
            return self._discos[self._sel] if 0 <= self._sel < len(self._discos) else None

        def _ficheiro_guarda(self, ponto):
            return os.path.join(GUARDA, (ponto.strip('/').replace('/', '_') or 'raiz') + '.json')

        def _guardar(self, ponto, r):
            try:
                os.makedirs(GUARDA, exist_ok=True)
                with open(self._ficheiro_guarda(ponto) + '.tmp', 'w', encoding='utf-8') as f:
                    json.dump(r, f)
                os.replace(self._ficheiro_guarda(ponto) + '.tmp', self._ficheiro_guarda(ponto))
            except OSError:
                pass

        def _preparar(self, r):
            r = dict(r)
            tot = max(1, r['usado'])
            for c in r['cats']:
                c['tamanho'] = A.legivel(c['bytes'])
                c['pct'] = c['bytes'] / tot
                for x in c['topo'] + c['pastas']:
                    x['tamanho'] = A.legivel(x['bytes'])
                    x['nome'] = os.path.basename(x['caminho']) or x['caminho']
                    x['pasta'] = os.path.dirname(x['caminho']).replace(A.HOME, '~', 1)
                    x['curto'] = x['caminho'].replace(A.HOME, '~', 1)
            r['cats'] = sorted(r['cats'], key=lambda c: -c['bytes'])
            idade = time.time() - r.get('quando', 0)
            r['idade'] = ('agora mesmo' if idade < 90 else 'há %d min' % (idade // 60) if idade < 5400
                          else 'há %d h' % (idade // 3600) if idade < 172800 else 'há %d dias' % (idade // 86400))
            return r

        # ── discos
        @Slot()
        def atualizarDiscos(self):
            self._fundo('discos', A.discos)

        @Slot(int)
        def escolher(self, i):
            if not self._discos:
                QTimer.singleShot(300, lambda: self.escolher(i))
                return
            self._sel = max(0, min(i, len(self._discos) - 1))
            d = self._disco()
            self._analise, self._otim = {}, {}
            if not d['rede']:
                try:
                    with open(self._ficheiro_guarda(d['ponto']), encoding='utf-8') as f:
                        self._analise = self._preparar(json.load(f))
                except (OSError, ValueError, KeyError):
                    pass
                if not self._analise or time.time() - self._analise.get('quando', 0) > 1800:
                    self.analisar()
                self._fundo('otimizar', lambda d=dict(d): A.otimizar_info(d))
            self.mudou.emit()

        @Slot()
        def analisar(self):
            d = self._disco()
            if not d or d['rede'] or self._a_analisar:
                return
            self._a_analisar, self._parar = True, False
            self._prog = 'A ver o que ocupa o disco…'
            self.mudou.emit()

            def prog(n, caminho):
                self._prog = '%d ficheiros vistos · %s' % (n, caminho.replace(A.HOME, '~', 1)[-70:])
                self._chegou.emit('progresso', None)
            self._fundo('analise:' + d['ponto'], lambda p=d['ponto']: A.analisar(p, prog, lambda: self._parar))

        # ── ferramentas
        @Slot()
        def medirFerramentas(self):
            if self._a_medir:
                return
            self._a_medir = True
            self.mudou.emit()
            self._fundo('ferramentas', A.ferramentas)

        def _depois_de_limpar(self):
            self.atualizarDiscos()
            self.medirFerramentas()
            d = self._disco()
            if d and not d['rede']:
                QTimer.singleShot(1500, self.analisar)

        @Slot(str, str)
        def limpar(self, fid, escolhidos_json):
            """Limpa uma ferramenta. escolhidos_json: lista dos itens marcados (nomes/caminhos), se ela os tem."""
            f = next((x for x in self._ferr if x['id'] == fid), None)
            if not f or self._ocupado:
                return
            try:
                esc = json.loads(escolhidos_json or '[]')
            except ValueError:
                esc = []
            if f.get('root') and fid in ('antes', 'pacotes', 'diario', 'registos', 'arquivo', 'restos', 'flatpak'):
                def antes_do_root():       # a parte da pasta pessoal faz-se primeiro, sem senha
                    if fid == 'restos':
                        A.limpar_restos_meus()
                    if fid == 'flatpak':
                        A.correr(['flatpak', 'uninstall', '--user', '--unused', '-y', '--noninteractive'], timeout=1800)
                    return {}
                self._ocupado, self._passo = True, 'A preparar…'
                self.mudou.emit()
                self._e_depois(antes_do_root, lambda _r: self._root(['lote', fid]))
                return
            self._ocupado, self._passo = True, 'A limpar «%s»…' % f['titulo']
            self.mudou.emit()

            def faz():
                if fid == 'cache':
                    b, salt = A.limpar_cache(esc)
                    msg = 'Libertado %s da cache.' % A.legivel(b) + (' Ficou: %s (em uso).' % ', '.join(salt) if salt else '')
                elif fid == 'dev':
                    b = A.limpar_dev(esc)
                    msg = 'Libertado %s da cache de programação.' % A.legivel(b)
                elif fid == 'lixeira':
                    b = A.esvaziar_lixeiras(esc)
                    msg = 'Lixeiras esvaziadas: %s.' % A.legivel(b)
                elif fid == 'orfaos':
                    b = A.limpar_orfaos(esc)
                    msg = 'Libertado %s de apps já desinstalados.' % A.legivel(b)
                elif fid == 'restos':
                    n = A.limpar_restos_meus()
                    msg = '%d restos tirados.' % n
                elif fid == 'flatpak':
                    antes = os.statvfs(A.HOME)
                    A.correr(['flatpak', 'uninstall', '--user', '--unused', '-y', '--noninteractive'], timeout=1800)
                    depois = os.statvfs(A.HOME)
                    b = max(0, (depois.f_bavail - antes.f_bavail) * depois.f_frsize)
                    msg = 'Flatpak: libertado %s.' % A.legivel(b) if b > 1024 * 1024 else 'Flatpak: nada sem uso.'
                else:
                    msg = ''
                registo('limpar %s: %s' % (fid, msg))
                return dict(msg=msg)
            self._fundo('limpo', faz)

        @Slot()
        def limparSeguro(self):
            """«Limpar tudo o que é seguro»: cache (o que não está em uso), restos de apps, e do sistema o que não
            precisa de escolha (pacotes, diário, registos, cópias antigas). A lixeira e o arquivo não (pedem confirmação)."""
            if self._ocupado:
                return
            meus = [f for f in self._ferr if not f.get('root') and f['id'] in ('cache', 'orfaos', 'restos')]
            sist = [f['id'] for f in self._ferr if f.get('root') and f['id'] in ('antes', 'pacotes', 'diario', 'registos', 'restos', 'flatpak')]
            self._ocupado, self._passo = True, 'A limpar…'
            self.mudou.emit()

            def faz():
                total = 0
                for f in meus:
                    if f['id'] == 'cache':
                        total += A.limpar_cache([i['nome'] for i in f['itens'] if i.get('marcado')])[0]
                    elif f['id'] == 'orfaos':
                        total += A.limpar_orfaos([i['nome'] for i in f['itens']])
                    elif f['id'] == 'restos':
                        A.limpar_restos_meus()
                A.limpar_restos_meus()
                return dict(msg='', bytes=total)

            def depois(r):
                b = r.get('bytes', 0) if isinstance(r, dict) else 0
                if sist:
                    self._root(['lote', ','.join(sist)], extra=b)
                else:
                    self._chegou.emit('limpo', dict(msg='Libertado %s.' % A.legivel(b)))
            self._e_depois(faz, depois)

        def _e_depois(self, fn, entao):
            """Corre fn em segundo plano e, de volta ao fio principal, chama entao(resultado)."""
            chave = 'depois:%d' % id(fn)

            def chegou(nome, r):
                if nome == chave:
                    self._chegou.disconnect(chegou)
                    entao(r)
            self._chegou.connect(chegou)
            self._fundo(chave, fn)

        def _root(self, args, extra=0):
            if not os.path.exists(ROOT):
                self.aviso.emit('Falta a ajuda de administrador (%s).' % ROOT)
                return
            self._ocupado, self._passo = True, 'À espera da senha…'
            self.mudou.emit()
            p = QProcess(self)
            fim = {}

            def ler():
                for ln in bytes(p.readAllStandardOutput()).decode('utf-8', 'replace').splitlines():
                    if ln.startswith('@passo '):
                        self._passo = ln[7:]
                        self.mudou.emit()
                    elif ln.startswith('@feito '):
                        try:
                            fim.update(json.loads(ln[7:]))
                        except ValueError:
                            pass

            def acabou(codigo, _e):
                ler()
                err = bytes(p.readAllStandardError()).decode('utf-8', 'replace').strip()
                registo('root %s → %s %s %s' % (args, codigo, fim, err[-300:]))
                if codigo in (126, 127) and not fim:
                    self._chegou.emit('limpo', dict(msg='Cancelado: sem a senha não se mexe no sistema.'))
                    return
                b = int(fim.get('livre') or 0) + extra
                msgs = fim.get('msgs') or ([err.splitlines()[-1]] if err else [])
                txt = ('Libertado %s. ' % A.legivel(b) if b > 1024 * 1024 else '') + '; '.join(msgs)
                self._chegou.emit('limpo', dict(msg=(txt[:1].upper() + txt[1:]).strip() or 'Feito.'))
            p.readyReadStandardOutput.connect(ler)
            p.finished.connect(acabou)
            p.start('pkexec', [ROOT] + args)

        # ── otimizar
        @Slot()
        def trimAgora(self):
            d = self._disco()
            if d:
                self._root(['trim', d['ponto']])

        @Slot()
        def trimSemanal(self):
            self._root(['trim-semanal'])

        @Slot(int)
        def reservado(self, pct):
            d = self._disco()
            if d:
                self._root(['reservado', d['ponto'], str(int(pct))])

        @Slot(bool)
        def ligarAutomatica(self, ligar):
            os.makedirs(UNIT_DIR, exist_ok=True)
            svc, tmr = os.path.join(UNIT_DIR, AUTO + '.service'), os.path.join(UNIT_DIR, AUTO + '.timer')
            if ligar:
                with open(svc, 'w', encoding='utf-8') as f:
                    f.write('[Unit]\nDescription=CarinaeOS — limpeza automática (lixeira com +30 dias, miniaturas antigas)\n\n'
                            '[Service]\nType=oneshot\nNice=19\nIOSchedulingClass=idle\n'
                            'ExecStart=/usr/bin/python3 %s --limpeza-automatica\n' % os.path.join(AQUI, 'analise.py'))
                with open(tmr, 'w', encoding='utf-8') as f:
                    f.write('[Unit]\nDescription=CarinaeOS — limpeza automática semanal\n\n'
                            '[Timer]\nOnCalendar=weekly\nPersistent=true\nRandomizedDelaySec=1h\n\n'
                            '[Install]\nWantedBy=timers.target\n')
                A.correr(['systemctl', '--user', 'daemon-reload'])
                A.correr(['systemctl', '--user', 'enable', '--now', AUTO + '.timer'])
                self.aviso.emit('Limpeza automática ligada: uma vez por semana.')
            else:
                A.correr(['systemctl', '--user', 'disable', '--now', AUTO + '.timer'])
                for x in (svc, tmr):
                    try:
                        os.unlink(x)
                    except OSError:
                        pass
                A.correr(['systemctl', '--user', 'daemon-reload'])
                self.aviso.emit('Limpeza automática desligada.')
            self.mudou.emit()

        # ── rever (grandes, instaladores, repetidos)
        @Slot(str)
        def abrirRever(self, tipo):
            self._rever_tipo, self._rever, self._a_rever = tipo, [], True
            self._rever_prog = ''
            self.mudou.emit()

            def prog(n, tot):
                self._rever_prog = 'A comparar %d de %d grupos de ficheiros do mesmo tamanho…' % (n, tot)
                self._chegou.emit('progresso', None)
            fn = {'grandes': A.grandes, 'instaladores': A.instaladores,
                  'duplicados': lambda: A.duplicados(progresso=prog)}.get(tipo)
            if not fn:
                return

            def com_textos():
                r = fn()
                for x in r:
                    x['tamanho'] = A.legivel(x['bytes'])
                    for y in x.get('ficheiros', []):
                        y['tamanho'] = A.legivel(y['bytes'])
                        y['pastaCurta'] = y['pasta'].replace(A.HOME, '~', 1)
                        y['dataTexto'] = time.strftime('%d/%m/%Y', time.localtime(y['data']))
                    if 'sobra' in x:
                        x['sobraTexto'] = A.legivel(x['sobra'])
                    if 'pasta' in x:
                        x['pastaCurta'] = x['pasta'].replace(A.HOME, '~', 1)
                        x['dataTexto'] = time.strftime('%d/%m/%Y', time.localtime(x['data']))
                return r
            self._fundo('rever:' + tipo, com_textos)

        @Slot(str)
        def paraLixeira(self, caminhos_json):
            try:
                l = [c for c in json.loads(caminhos_json) if isinstance(c, str) and c.startswith('/')]
            except ValueError:
                return
            ok = sum(1 for c in l if A.para_lixeira(c))
            registo('para a lixeira: %d de %d' % (ok, len(l)))
            self.aviso.emit('%d %s para a lixeira. Para libertar o espaço, esvazia a lixeira em «Limpar».' %
                            (ok, 'ficheiro foi' if ok == 1 else 'ficheiros foram'))
            if self._rever_tipo:
                self.abrirRever(self._rever_tipo)
            self.medirFerramentas()

        # ── abrir noutras apps
        @Slot(str)
        def abrirPasta(self, caminho):
            subprocess.Popen(['carinaeos-arquivos', caminho], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        @Slot()
        def abrirAplicativos(self):
            subprocess.Popen(['carinaeos-configuracoes', 'aplicativos'], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        @Slot()
        def parar(self):
            self._parar = True

    return iniciar('carinaeos-armazenamento', 'Armazenamento', 'carinaeos-armazenamento',
                   os.path.join(AQUI, 'Main.qml'), {'arm': Armazenamento})


if __name__ == '__main__':
    sys.exit(main())
