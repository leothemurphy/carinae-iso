#!/bin/bash
# CarinaeOS - instala a ISO em máquinas virtuais com o instalador do CarinaeOS e arranca do disco instalado:
#   1) UEFI, apagar um disco vazio        2) UEFI, ao lado de um Windows (falso)        3) BIOS, apagar um disco vazio
# As máquinas não têm rede: o GRUB tem de vir da própria ISO. O instalador é o mesmo ajudante que a janela usa
# (/usr/lib/carinaeos/instalador), chamado pela consola série da sessão ao vivo. No fim de cada um, o disco é
# aberto aqui fora para confirmar o que lá ficou (e, ao lado do Windows, que o Windows ficou inteiro).
#     sudo ./ferramentas/testar-instalador.sh carinaeos.iso
# Precisa de qemu-system-x86, ovmf, xorriso, imagemagick, socat, ntfs-3g, dosfstools e fdisk. Corre como root.
set -u
ISO=$(readlink -f "$1")
T=$(mktemp -d); C=capturas-instalacao; mkdir -p $C
xorriso -osirrox on -indev "$ISO" -extract /live/vmlinuz $T/vmlinuz -extract /live/initrd.img $T/initrd.img \
        -extract /isolinux/live.cfg $T/live.cfg >/dev/null 2>&1 || { echo "ERRO: não abri a ISO"; exit 1; }
ARG=$(grep -m1 -E '^\s*append' $T/live.cfg | sed -E 's/^\s*append\s+//; s#initrd=\S+##')
UTIL=$(sed -n 's/.*username=\([^ ]*\).*/\1/p' <<<"$ARG"); UTIL=${UTIL:-carinae}   # o utilizador da sessão ao vivo
echo "utilizador da sessão ao vivo: $UTIL"
KVM=""; [ -w /dev/kvm ] && KVM="-enable-kvm -cpu host"
echo "aceleração: ${KVM:-nenhuma (muito lento)}"
CODE=""; VARS=""
for d in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd; do [ -f $d ] && { CODE=$d; break; }; done
for d in /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd; do [ -f $d ] && { VARS=$d; break; }; done
[ -n "$CODE" ] && [ -n "$VARS" ] || { echo "ERRO: falta o OVMF (pacote ovmf)"; exit 1; }
falhas=0
ok()    { echo "  ok    $*"; }
falha() { echo "  FALHA $*"; falhas=$((falhas + 1)); }
M=$T/m; mkdir -p $M

# ---- a máquina ------------------------------------------------------------------------------------------------
Q=""
ligar() {   # ligar NOME UEFI(0|1) DISCO COM_ISO(0|1)
    local nome=$1 uefi=$2 disco=$3 iso=$4
    rm -f $T/mon $T/serie
    local fw=() arr=()
    # UEFI na máquina q35 (SATA/AHCI, como os PCs com UEFI): na i440fx o OVMF não deixa o Linux ver o leitor de CD (IDE)
    [ "$uefi" = 1 ] && fw=(-machine q35 -drive "if=pflash,format=raw,readonly=on,file=$CODE" -drive "if=pflash,format=raw,file=$T/vars.fd")
    # a consola principal é a série (o login da sessão ao vivo aparece lá)
    [ "$iso" = 1 ] && arr=(-cdrom "$ISO" -kernel "$T/vmlinuz" -initrd "$T/initrd.img" -append "$ARG console=tty0 console=ttyS0,115200")
    qemu-system-x86_64 $KVM -m 4096 -smp 2 -vga virtio -display none -nic none "${fw[@]}" \
        -drive file="$disco",format=raw,if=virtio \
        -chardev socket,id=s0,path=$T/serie,server=on,wait=off,logfile=$C/$nome-serie.txt -serial chardev:s0 \
        -monitor unix:$T/mon,server,nowait "${arr[@]}" &
    Q=$!
    sleep 3
}
enviar()   { printf '%s\n' "$1" | socat - UNIX-CONNECT:$T/serie >/dev/null 2>&1; }
monitor()  { echo "$1" | socat - UNIX-CONNECT:$T/mon >/dev/null 2>&1; }
esperar()  {   # esperar FICHEIRO TEXTO SEGUNDOS
    local i=0
    while [ $i -lt "$3" ]; do grep -aq -- "$2" "$1" 2>/dev/null && return 0; sleep 5; i=$((i + 5)); done
    return 1
}
foto() {   # foto NOME -> o brilho médio (0..255)
    monitor "screendump $T/e.ppm"; sleep 2
    convert $T/e.ppm -resize 960x "$C/$1.png" 2>/dev/null
    convert $T/e.ppm -colorspace gray -format '%[fx:int(mean*255)]' info: 2>/dev/null || echo 0
}
desligar() {   # pede para desligar; ao fim de 120 s, desliga à força
    local i=0
    while kill -0 $Q 2>/dev/null && [ $i -lt 120 ]; do sleep 5; i=$((i + 5)); done
    kill -0 $Q 2>/dev/null && { echo "  (a máquina não desligou sozinha: desligada à força)"; kill $Q; sleep 3; }
    wait $Q 2>/dev/null
}

# ---- um cenário -----------------------------------------------------------------------------------------------
cenario() {   # cenario NOME UEFI PEDIDO_JSON VERIFICAÇÃO_EXTRA
    local nome=$1 uefi=$2 pedido=$3 extra=${4:-}
    local disco=$T/$nome.raw
    echo "== $nome"
    cp $VARS $T/vars.fd
    [ -f "$disco" ] || truncate -s 40G "$disco"

    # 1) a sessão ao vivo, sem rede: entra na consola série e corre o instalador
    ligar "$nome-ao-vivo" "$uefi" "$disco" 1
    local serie=$C/$nome-ao-vivo-serie.txt
    if ! esperar "$serie" "login:" 300; then
        falha "a sessão ao vivo não chegou ao login da consola série (brilho do ecrã: $(foto "$nome-sem-login"))"
        tr -d '\r' < "$serie" | tail -n 40 | sed 's/^/  série: /'
        kill $Q; wait $Q 2>/dev/null; return
    fi
    sleep 20
    enviar "$UTIL"; sleep 8
    enviar "echo CONSOLA-\$((1+1))"
    if ! esperar "$serie" "CONSOLA-2" 60; then
        falha "a consola série não respondeu depois de entrar como $UTIL"
        tr -d '\r' < "$serie" | tail -n 25 | sed 's/^/  série: /'
        kill $Q; wait $Q 2>/dev/null; return
    fi
    enviar "[ -d /sys/firmware/efi ] && echo FIRMWARE-\$((6+1))-UEFI || echo FIRMWARE-\$((6+1))-BIOS"
    local inicio=$SECONDS
    # o "$((40+2))" faz com que o marcador só apareça na saída (o eco do que se escreve mostra a conta)
    enviar "echo '$pedido' | sudo /usr/lib/carinaeos/instalador instalar >/tmp/i.txt 2>&1; echo CODIGO=\$?; grep -aE '^@(erro|json|feito)' /tmp/i.txt; sudo tail -n 25 /var/log/carinaeos-instalador.log; echo FIM-INST-\$((40+2))"
    if ! esperar "$serie" "FIM-INST-42" 2400; then
        falha "a instalação não acabou em 40 minutos"; foto "$nome-preso" >/dev/null
        tr -d '\r' < "$serie" | tail -n 30 | sed 's/^/  série: /'
        kill $Q; wait $Q 2>/dev/null; return
    fi
    echo "  instalação: $(( (SECONDS - inicio) / 60 )) min $(( (SECONDS - inicio) % 60 )) s"
    sed -n '/FIM-INST-\$/,/FIM-INST-42/p' "$serie" | tr -d '\r' | grep -vE '^echo |FIM-INST' | tail -40 | sed 's/^/  saída: /'
    # (sem "^": o terminal põe códigos de controlo no início de algumas linhas)
    if [ "$uefi" = 1 ]; then grep -aq "FIRMWARE-7-UEFI" "$serie" && ok "a sessão ao vivo arrancou em modo UEFI" || falha "a sessão ao vivo não arrancou em modo UEFI"
    else grep -aq "FIRMWARE-7-BIOS" "$serie" && ok "a sessão ao vivo arrancou em modo BIOS" || falha "a sessão ao vivo não arrancou em modo BIOS"; fi
    if grep -aq "CODIGO=0" "$serie" && grep -aq "@feito" "$serie"; then ok "o instalador acabou sem erros"
    else falha "o instalador deu erro"; tr -d '\r' < "$serie" | grep -ao "@erro.*" | sed 's/^/  /'; fi
    tr -d '\r' < "$serie" | grep -ao '@json {.*' | tail -1 > $T/resultado.json
    enviar "sudo poweroff"
    desligar

    # 2) arrancar do disco instalado (sem a ISO): tem de chegar à área de trabalho (entrar sem senha)
    ligar "$nome-instalado" "$uefi" "$disco" 0
    local t=0 brilho=0
    while [ $t -lt 240 ]; do sleep 30; t=$((t + 30)); brilho=$(foto "$nome-instalado-$t"); echo "  $t s: brilho $brilho"; done
    monitor "system_powerdown"
    desligar

    # 3) o disco, visto de fora
    local L P
    L=$(losetup -fP --show "$disco") || { falha "não abri o disco"; return; }
    sleep 2
    P=$(lsblk -lnpo NAME,LABEL "$L" | awk '$2=="CarinaeOS" {print $1}' | head -1)
    if [ -z "$P" ] || ! mount -o ro "$P" $M; then
        falha "não há a partição «CarinaeOS» no disco"; lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTTYPENAME "$L" | sed 's/^/  /'
        losetup -d "$L"; return
    fi
    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTTYPENAME "$L" | sed 's/^/  disco: /'
    local u
    u=$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["utilizador"])' "$pedido")
    [ "$(cat $M/etc/hostname 2>/dev/null)" = "$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["computador"])' "$pedido")" ] \
        && ok "nome do computador: $(cat $M/etc/hostname)" || falha "o nome do computador está errado: $(cat $M/etc/hostname 2>/dev/null)"
    grep -q "^$u:" $M/etc/passwd && ok "a conta «$u» existe" || falha "a conta «$u» não existe"
    grep -E "^sudo:" $M/etc/group | grep -qw "$u" && ok "«$u» é administrador (sudo)" || falha "«$u» não está no grupo sudo"
    if ls $M/home/$u/.local/share/sddm/*session.log >/dev/null 2>&1; then
        ok "a sessão gráfica abriu no sistema instalado ($(basename "$(ls -t $M/home/$u/.local/share/sddm/*session.log | head -1)"); brilho final $brilho)"
    else
        falha "a sessão gráfica não abriu no sistema instalado (brilho final $brilho; ver $nome-instalado-*.png)"
    fi
    for p in live-boot live-config calamares; do
        grep -q "^Package: $p$" $M/var/lib/dpkg/status && falha "o pacote $p ficou no sistema instalado"
    done
    [ -e $M/usr/lib/carinaeos/instalador ] || [ -e $M/usr/local/share/carinaeos/instalador ] \
        && falha "o instalador ficou no sistema instalado" || ok "sem o instalador nem a sessão ao vivo no sistema instalado"
    grep -q "^UUID=" $M/etc/fstab && ok "fstab por UUID" || falha "o fstab não usa UUID"
    [ -f $M/boot/grub/grub.cfg ] || falha "não há /boot/grub/grub.cfg (o GRUB não ficou instalado)"
    echo "  menu do arranque: $(grep -c '^menuentry\|^submenu' $M/boot/grub/grub.cfg 2>/dev/null) entradas: $(grep -oE "^(menuentry|submenu) '[^']*'" $M/boot/grub/grub.cfg | cut -d"'" -f2 | tr '\n' '|')"
    [ -n "$extra" ] && $extra "$L"
    umount $M
    if [ "$uefi" = 1 ]; then
        local E
        E=$(lsblk -lnpo NAME,PARTTYPE "$L" | awk 'tolower($2)=="c12a7328-f81f-11d2-ba4b-00a0c93ec93b" {print $1}' | head -1)
        if [ -n "$E" ] && mount -o ro "$E" $M; then
            echo "  partição EFI: $(cd $M && find EFI -type f | sort | tr '\n' ' ')"
            [ -f $M/EFI/debian/grub.cfg ] && ok "EFI/debian/grub.cfg (o GRUB assinado lê-o)" || falha "falta EFI/debian/grub.cfg"
            umount $M
        else
            falha "não abri a partição EFI"
        fi
    fi
    losetup -d "$L"
    rm -f "$disco"
}

# ---- o Windows falso: partição EFI com o arranque da Microsoft + reservada + NTFS com Windows/System32 -----------
windows_falso() {
    local disco=$T/uefi-ao-lado-do-windows.raw L
    truncate -s 40G $disco
    sfdisk -q $disco <<'FIM'
label: gpt
size=100MiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI system partition"
size=16MiB, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name="Microsoft reserved partition"
type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
FIM
    L=$(losetup -fP --show $disco); sleep 2
    mkfs.vfat -F 32 -n SYSTEM ${L}p1 >/dev/null
    mkntfs -Q -L Windows ${L}p3 >/dev/null
    mount ${L}p1 $M && mkdir -p $M/EFI/Microsoft/Boot && head -c 1M /dev/urandom > $M/EFI/Microsoft/Boot/bootmgfw.efi \
        && head -c 32K /dev/urandom > $M/EFI/Microsoft/Boot/BCD && umount $M   # (o os-prober só o reconhece com o BCD)
    mount -t ntfs-3g ${L}p3 $M && mkdir -p $M/Windows/System32 && head -c 300M /dev/urandom > $M/teste.bin \
        && echo "não apagar" > $M/Windows/System32/nota.txt && (cd $M && md5sum teste.bin Windows/System32/nota.txt) > $T/windows.md5 && umount $M
    echo "  Windows falso: $(numfmt --to=iec "$(blockdev --getsize64 ${L}p3)") em NTFS ($(wc -l < $T/windows.md5) ficheiros de controlo)"
    losetup -d $L
}
ver_windows() {   # o Windows depois de instalar o CarinaeOS ao lado
    local L=$1 W
    W=$(lsblk -lnpo NAME,FSTYPE "$L" | awk '$2=="ntfs" {print $1}' | head -1)
    grep -q "Windows" $M/boot/grub/grub.cfg && ok "o Windows está no menu do arranque" || falha "o Windows não está no menu do arranque"
    grep -q '"outros": \[[^]]*Windows' $T/resultado.json && ok "o instalador avisou que o Windows fica no arranque" || falha "o instalador não encontrou o Windows: $(cat $T/resultado.json)"
    [ -n "$W" ] || { falha "a partição do Windows desapareceu"; return; }
    echo "  Windows agora: $(numfmt --to=iec "$(blockdev --getsize64 "$W")")"
    ntfsfix -n "$W" >/dev/null 2>&1 && ok "o NTFS do Windows está consistente (ntfsfix)" || falha "o NTFS do Windows tem erros"
    mkdir -p $T/w
    if mount -t ntfs-3g -o ro "$W" $T/w; then
        (cd $T/w && md5sum -c --quiet $T/windows.md5) && ok "os ficheiros do Windows estão intactos" || falha "os ficheiros do Windows mudaram"
        umount $T/w
    else
        falha "não consegui abrir o Windows"
    fi
    local E
    E=$(lsblk -lnpo NAME,PARTTYPE "$L" | awk 'tolower($2)=="c12a7328-f81f-11d2-ba4b-00a0c93ec93b" {print $1}' | head -1)
    mkdir -p $T/e
    mount -o ro "$E" $T/e && { [ -f $T/e/EFI/Microsoft/Boot/bootmgfw.efi ] && ok "o arranque do Windows continua na partição EFI" \
                                   || falha "o arranque do Windows desapareceu"; umount $T/e; }
}

P_UEFI='{"modo":"disco","disco":"vda","nome":"Ana Teste","utilizador":"ana","senha":"teste1","senha_root":true,"computador":"ana-carinaeos","entrar_sem_senha":true,"idioma":"pt_PT.UTF-8","formatos":"en_GB.UTF-8","teclado":"us","variante":"intl","modelo":"pc104","fuso":"Europe/Lisbon"}'
P_LADO='{"modo":"lado","disco":"vda","particao":"vda3","linux_bytes":21474836480,"nome":"Bruno Teste","utilizador":"bruno","senha":"teste2","computador":"bruno-pc","entrar_sem_senha":true,"idioma":"pt_BR.UTF-8","teclado":"br","variante":"","fuso":"America/Sao_Paulo"}'
P_BIOS='{"modo":"disco","disco":"vda","nome":"Carla Teste","utilizador":"carla","senha":"teste3","computador":"carla-carinaeos","entrar_sem_senha":true,"idioma":"pt_PT.UTF-8","teclado":"pt","variante":"","fuso":"Europe/Lisbon"}'

ver_opcoes() {   # a língua com outros formatos, o modelo do teclado e a senha do administrador (pedido P_UEFI)
    grep -q '^LANG=pt_PT.UTF-8' $M/etc/default/locale && grep -q '^LC_TIME=en_GB.UTF-8' $M/etc/default/locale \
        && ok "língua pt_PT com formatos en_GB" || falha "a língua/formatos: $(tr '\n' ' ' < $M/etc/default/locale)"
    grep -q 'XKBMODEL="pc104"' $M/etc/default/keyboard && grep -q 'XKBLAYOUT="us"' $M/etc/default/keyboard && grep -q 'XKBVARIANT="intl"' $M/etc/default/keyboard \
        && ok "teclado us/intl, modelo pc104" || falha "o teclado: $(grep XKB $M/etc/default/keyboard | tr '\n' ' ')"
    grep -q '^root:\$' $M/etc/shadow && ok "o administrador (root) tem a senha" || falha "o root não ficou com senha"
}
cenario uefi-disco-inteiro 1 "$P_UEFI" ver_opcoes
echo "== a preparar um Windows falso"
windows_falso
cenario uefi-ao-lado-do-windows 1 "$P_LADO" ver_windows
cenario bios-disco-inteiro 0 "$P_BIOS"
rm -rf $T
echo "FALHAS: $falhas"
exit $falhas
