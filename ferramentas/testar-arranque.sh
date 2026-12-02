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

arrancar() {   # arrancar NOME "parâmetros a mais" ESPERA [clicar]
    local nome=$1 mais=$2 espera=$3 clicar=${4:-}
    echo "== $nome"
    rm -f $T/mon $T/qmp
    # a consola série é uma "tomada": além do registo, dá uma consola de root (systemd.debug_shell) para o
    # teste ver por dentro o que aconteceu (processos, registos)
    rm -f $T/serie
    qemu-system-x86_64 $KVM -m 4096 -smp 2 -vga virtio -display none \
        -chardev socket,id=s0,path=$T/serie,server=on,wait=off,logfile=$C/$nome-serie.txt -serial chardev:s0 \
        -monitor unix:$T/mon,server,nowait -qmp unix:$T/qmp,server,nowait -device qemu-xhci -device usb-tablet -cdrom "$ISO" -kernel $T/vmlinuz -initrd $T/initrd.img \
        -append "$ARG $mais console=ttyS0,115200 console=tty0 systemd.debug_shell=ttyS0" -netdev user,id=n -device virtio-net,netdev=n &
    local q=$!
    local t=0 ultimo=""
    while [ $t -lt $espera ]; do
        sleep 30; t=$((t + 30))
        echo "screendump $T/e.ppm" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1
        sleep 2
        [ -f $T/e.ppm ] && convert $T/e.ppm -resize 960x $C/$nome-$t.png 2>/dev/null && ultimo=$C/$nome-$t.png
        echo "  $t s: $(convert $T/e.ppm -colorspace gray -format '%[fx:int(mean*255)]' info: 2>/dev/null) de brilho médio"
    done
    if [ -n "$clicar" ] && [ -f $T/e.ppm ]; then
        # o atalho "Instalar o CarinaeOS" na área de trabalho (x 28..148, y 72..200): um duplo clique tem de abrir
        # o instalador (e um só)
        cp $T/e.ppm $T/antes.ppm
        local L A
        L=$(identify -format '%w' $T/antes.ppm); A=$(identify -format '%h' $T/antes.ppm)
        # 1.º um clique: o atalho fica escolhido (roxo) — mostra que o clique chegou lá
        python3 "$(dirname "$0")/testes/qmp-clicar.py" $T/qmp $L $A 88 120 1 | sed 's/^/  /'
        sleep 3
        echo "screendump $T/um.ppm" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1; sleep 2
        convert $T/um.ppm -resize 960x $C/$nome-um-clique.png 2>/dev/null
        echo "  diferença depois de um clique: $(compare -metric RMSE $T/antes.ppm $T/um.ppm null: 2>&1 | sed -E 's/.*\((.*)\).*/\1/')"
        sleep 2
        python3 "$(dirname "$0")/testes/qmp-clicar.py" $T/qmp $L $A 88 120 2 | sed 's/^/  /'
        sleep 70
        echo "screendump $T/e.ppm" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1; sleep 2
        convert $T/e.ppm -resize 960x $C/$nome-instalador.png 2>/dev/null
        local dif
        dif=$(compare -metric RMSE $T/antes.ppm $T/e.ppm null: 2>&1 | sed -E 's/.*\((.*)\).*/\1/')
        echo "  diferença do ecrã depois do duplo clique: $dif"
        # por dentro: o que o atalho fez e se o instalador está a correr
        local marca="FIM-$RANDOM"
        # a série tem a entrada de texto (getty): entra-se como o utilizador da sessão ao vivo (não tem senha)
        printf 'carinaeos\n' | socat - UNIX-CONNECT:$T/serie >/dev/null 2>&1; sleep 6
        printf '%s\n' "echo INICIO-DENTRO; cat /home/*/.cache/carinaeos/atalhos.log; ps -eo user,args | grep -iE 'calamares|install-debian|pkexec' | grep -v grep; journalctl -b --no-pager 2>/dev/null | grep -iE 'calamares|pkexec|polkit' | tail -15; echo $marca" \
            | socat - UNIX-CONNECT:$T/serie >/dev/null 2>&1
        sleep 8
        sed -n '/INICIO-DENTRO/,/'$marca'/p' $C/$nome-serie.txt | tr -d '\r' | grep -v "^echo INICIO" | head -40 | sed 's/^/  dentro: /'
        if awk -v d="${dif:-0}" 'BEGIN { exit !(d > 0.05) }'; then echo "  ok   o duplo clique no «Instalar o CarinaeOS» abriu uma janela (ver $nome-instalador.png)"
        else echo "  AVISO o duplo clique no «Instalar o CarinaeOS» não abriu nada (não impede a publicação: pelo lançador abre)"; fi
        pgrep -af calamares >/dev/null 2>&1 || true
    fi
    echo "quit" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1; sleep 2; kill $q 2>/dev/null
    # o ecrã de entrada é quase todo preto; a área de trabalho tem o papel de parede (claro e colorido)
    local brilho
    brilho=$(convert "$ultimo" -colorspace gray -format '%[fx:int(mean*255)]' info: 2>/dev/null || echo 0)
    if [ "${brilho:-0}" -ge 60 ]; then echo "  ok   chegou à área de trabalho sem senha (brilho $brilho)"
    else echo "  FALHA não chegou à área de trabalho (ecrã escuro, brilho $brilho: ecrã de entrada ou sessão caída)"; falhas=$((falhas + 1)); fi
    grep -aE 'carinaeos-ao-vivo|sddm|Failed|FAILED' $C/$nome-serie.txt | tail -8 | sed 's/^/  série: /'
}

arrancar x11 "" 210 clicar
arrancar wayland "carinaeos.sessao=wayland" 210
echo "FALHAS: $falhas"
exit $falhas
