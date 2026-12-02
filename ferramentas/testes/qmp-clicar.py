#!/usr/bin/python3
"""Clique (ou duplo clique) do rato numa máquina virtual QEMU, pelo QMP (com um usb-tablet: posição absoluta).
Uso: qmp-clicar.py SOCKET LARGURA ALTURA X Y [N_CLIQUES]"""
import json, socket, sys, time
sock, W, H, X, Y = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
n = int(sys.argv[6]) if len(sys.argv) > 6 else 1
s = socket.socket(socket.AF_UNIX); s.connect(sock); f = s.makefile('rw')
f.readline()


def cmd(c, a=None):
    f.write(json.dumps({'execute': c, **({'arguments': a} if a else {})}) + '\n'); f.flush()
    while True:
        r = json.loads(f.readline())
        if 'return' in r or 'error' in r:
            return r


cmd('qmp_capabilities')
ax = lambda v, t: int(v * 32767 / max(1, t - 1))
print(cmd('input-send-event', {'events': [{'type': 'abs', 'data': {'axis': 'x', 'value': ax(X, W)}},
                                          {'type': 'abs', 'data': {'axis': 'y', 'value': ax(Y, H)}}]}))
time.sleep(0.6)
for i in range(n):
    for down in (True, False):
        cmd('input-send-event', {'events': [{'type': 'btn', 'data': {'down': down, 'button': 'left'}}]})
        time.sleep(0.06)
    time.sleep(0.12)
print('clicado %dx em %d,%d (ecrã %dx%d)' % (n, X, Y, W, H))
