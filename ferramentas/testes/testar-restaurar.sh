#!/bin/bash
# Teste do "Restaurar uma cópia" (/usr/lib/carinaeos/restaurar) em discos virtuais (loop): cria uma cópia
# .carinae de um sisteminha de mentira, com senha, e restaura-a num disco virtual vazio. Corre como root.
set -u
R=$(cd "$(dirname "$0")/../.." && pwd)/sistema/usr/lib/carinaeos/restaurar
export CARINAEOS_RESTAURAR_TESTE=1
T=$(mktemp -d)
falhas=0
ok() { if eval "$2"; then echo "  ok   $1"; else echo "  FALHA $1"; falhas=$((falhas+1)); fi; }

# o "sistema" da cópia
S=$T/sis; mkdir -p $S/bin $S/etc/timeshift $S/home/leo $S/usr/lib
cp /bin/busybox $S/bin/sh 2>/dev/null || cp /bin/sh $S/bin/sh
echo "UUID=antigo-1234 / ext4 defaults 0 1
UUID=antigo-efi /boot/efi vfat umask=0077 0 1
tmpfs /tmp tmpfs defaults 0 0
//servidor/fotos /mnt/fotos cifs credentials=/etc/x 0 0" > $S/etc/fstab
echo '{"backup_device_uuid" : "antigo-1234"}' > $S/etc/timeshift/timeshift.json
echo "CarinaeOS de teste" > $S/etc/issue
echo "olá" > $S/home/leo/nota.txt
J=$T/meta; mkdir -p $J
cat > $J/carinaeos-restauro.json <<J2
{"formato": 1, "ponto": "2026-11-30_13-20-00", "comentario": "Antes da atualização", "computador": "pc-leo",
 "sistema_bytes": $(du -sb $S | cut -f1), "pastas_pessoais": true, "pessoais": [{"pasta":"leo","bytes":4}],
 "utilizadores": ["leo"], "pacotes": 1, "flatpaks": 0, "compressao": "zstd", "cifra": "gpg-aes256"}
J2
echo '{}' > $J/discos.json; cp $S/etc/fstab $J/fstab

# o disco da cópia (uma pen de 1 GB) e o disco de destino (4 GB)
truncate -s 1G $T/pen.img; truncate -s 4G $T/destino.img
PEN=$(losetup -fP --show $T/pen.img); DEST=$(losetup -fP --show $T/destino.img)
mkfs.ext4 -q -F $PEN; udevadm settle; mkdir -p $T/pen; mount $PEN $T/pen
C=$T/pen/CarinaeOS-restauro-2026-11-30_13-20-00.carinae
{ tar --create --numeric-owner -f - -C $J carinaeos-restauro.json discos.json fstab -C $S --exclude='./home/*' .
  tar --create --numeric-owner -f - -C $S ./home; } | zstd -q | gpg --batch --yes --quiet --pinentry-mode loopback \
  --passphrase-fd 3 --symmetric --cipher-algo AES256 --compress-algo none -o $C 3<<<"segredo123"
cp $J/carinaeos-restauro.json $C.json
umount $T/pen   # o restaurar monta sozinho para procurar

echo "== procurar"
out=$($R procurar); echo "$out" | head -5
lsblk -o NAME,FSTYPE,MOUNTPOINT | grep loop | head -4
ok "encontra a cópia na pen" 'echo "$out" | grep -q "Antes da atualização"'
COPIA=$(echo "$out" | sed -n 's/^@json //p' | python3 -c 'import json,sys; print(json.loads(sys.stdin.readline())["copia"])')
echo "== senha"
ok "senha errada é recusada" '! echo errada | $R senha "$COPIA" | grep -q "@feito"'
ok "a senha certa é aceite" 'echo segredo123 | $R senha "$COPIA" | grep -q "@feito"'
echo "== restaurar (sem confirmação)"
ok "sem a confirmação não apaga nada" 'printf "segredo123\nnao\n" | $R restaurar "$COPIA" $DEST | grep -q "Falta a confirmação"'
ok "não restaura para o disco onde está a cópia" 'printf "segredo123\nAPAGAR DISCO\n" | $R restaurar "$COPIA" $PEN | grep -q "@erro"'
echo "== restaurar"
printf "segredo123\nAPAGAR DISCO\n" | $R restaurar "$COPIA" $DEST | tee $T/r.txt | grep -v "^@passo A restaurar o sistema…" | head -30
mkdir -p $T/v
RAIZ=$(lsblk -lnpo NAME $DEST | tail -1)
mount $RAIZ $T/v
ok "o sistema voltou (etc/issue)" 'grep -q "CarinaeOS de teste" $T/v/etc/issue'
ok "as pastas pessoais voltaram" 'grep -q olá $T/v/home/leo/nota.txt'
ok "o fstab tem o disco novo" 'grep -q "UUID=$(blkid -s UUID -o value $RAIZ)  /  ext4" $T/v/etc/fstab'
ok "o fstab perdeu os discos antigos" '! grep -q "antigo-" $T/v/etc/fstab'
ok "o fstab guarda o tmpfs e a partilha de rede" 'grep -q "^tmpfs" $T/v/etc/fstab && grep -q servidor $T/v/etc/fstab'
ok "o fstab antigo ficou guardado" 'grep -q antigo-1234 $T/v/etc/fstab.antes-restauro'
ok "o Timeshift aponta para o disco novo" 'grep -q "$(blkid -s UUID -o value $RAIZ)" $T/v/etc/timeshift/timeshift.json'
ok "os ficheiros da cópia não ficam na raiz" '[ ! -e $T/v/carinaeos-restauro.json ]'
ok "pediu o GRUB (este sistema de mentira não o tem: erro esperado)" 'grep -q "GRUB\|BIOS" $T/r.txt'
umount $T/v
echo "== a cópia pela entrada (como a de um disco na rede, lida pelo app com o utilizador)"
ok "senha errada pela entrada é recusada" '! { echo errada; cat "$COPIA"; } | $R senha - zstd | grep -q "@feito"'
ok "senha certa pela entrada" '{ echo segredo123; cat "$COPIA"; } | $R senha - zstd | grep -q "@feito"'
{ printf "segredo123\nAPAGAR DISCO\n"; cat "$COPIA"; } | $R restaurar - $DEST zstd 2200000 > $T/r2.txt
grep -v "^@passo A restaurar o sistema…" $T/r2.txt | head -12
RAIZ=$(lsblk -lnpo NAME $DEST | tail -1)
mount $RAIZ $T/v
ok "pela entrada: o sistema voltou" 'grep -q "CarinaeOS de teste" $T/v/etc/issue'
ok "pela entrada: as pastas pessoais voltaram" 'grep -q olá $T/v/home/leo/nota.txt'
umount $T/v; losetup -d $PEN $DEST
echo "FALHAS: $falhas"
exit $falhas
