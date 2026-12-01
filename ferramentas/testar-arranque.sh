#!/bin/bash
# CarinaeOS - arranca a ISO numa máquina virtual (QEMU) e confirma que chega à área de trabalho SEM pedir
# senha, na sessão X11 e na Wayland. Tira capturas do ecrã (capturas-vm/) e escreve-as no registo.
#     ./ferramentas/testar-arranque.sh carinaeos.iso
# Precisa de qemu-system-x86, xorriso e imagemagick. Com /dev/kvm é rápido; sem ele, lento mas funciona.
set -u
ISO=$1
T=$(mktemp -d); C=capturas-vm; mkdir -p $C
xorriso -osirrox on -indev "$ISO" -extract /live/vmlinuz $T/vmlinuz -extract /live/initrd.img $T/initrd.img \
        -extract /isolinux/live.cfg $T/live.cfg >/dev/null 2>&1 || { echo "ERRO: não abri a ISO"; exit 1; }
# os mesmos parâmetros do menu da ISO (o 1.º "append"), mais a consola série para o registo
ARG=$(grep -m1 -E '^\s*append' $T/live.cfg | sed -E 's/^\s*append\s+//; s#initrd=\S+##')
echo "parâmetros: $ARG"
KVM=""; [ -w /dev/kvm ] && KVM="-enable-kvm -cpu host"
echo "aceleração: ${KVM:-nenhuma (lento)}"
falhas=0

arrancar() {   # arrancar NOME "parâmetros a mais" ESPERA
    local nome=$1 mais=$2 espera=$3
    echo "== $nome"
    rm -f $T/mon
    qemu-system-x86_64 $KVM -m 4096 -smp 2 -vga virtio -display none -serial file:$C/$nome-serie.txt \
        -monitor unix:$T/mon,server,nowait -cdrom "$ISO" -kernel $T/vmlinuz -initrd $T/initrd.img \
        -append "$ARG $mais console=ttyS0,115200 console=tty0" -netdev user,id=n -device virtio-net,netdev=n &
    local q=$!
    local t=0 ultimo=""
    while [ $t -lt $espera ]; do
        sleep 30; t=$((t + 30))
        echo "screendump $T/e.ppm" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1
        sleep 2
        [ -f $T/e.ppm ] && convert $T/e.ppm -resize 960x $C/$nome-$t.png 2>/dev/null && ultimo=$C/$nome-$t.png
        echo "  $t s: $(convert $T/e.ppm -colorspace gray -format '%[fx:int(mean*255)]' info: 2>/dev/null) de brilho médio"
    done
    echo "quit" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1; sleep 2; kill $q 2>/dev/null
    # o ecrã de entrada é quase todo preto; a área de trabalho tem o papel de parede (claro e colorido)
    local brilho
    brilho=$(convert "$ultimo" -colorspace gray -format '%[fx:int(mean*255)]' info: 2>/dev/null || echo 0)
    if [ "${brilho:-0}" -ge 60 ]; then echo "  ok   chegou à área de trabalho sem senha (brilho $brilho)"
    else echo "  FALHA não chegou à área de trabalho (ecrã escuro, brilho $brilho: ecrã de entrada ou sessão caída)"; falhas=$((falhas + 1)); fi
    grep -aE 'carinaeos-ao-vivo|sddm|Failed|FAILED' $C/$nome-serie.txt | tail -8 | sed 's/^/  série: /'
}

arrancar x11 "" 210
arrancar wayland "carinaeos.sessao=wayland" 210
echo "FALHAS: $falhas"
exit $falhas
