#!/bin/bash
# CarinaeOS — VARREDURA COMPLETA do sistema para a ISO ficar 100% igual a este PC.
# SÓ LÊ: não muda nada no sistema. Corre como administrador só para conseguir LER tudo.
#   sudo bash varrer.sh   (no PC de referência)
# Resultado (para o Claude): ~/CarinaeOS/6-ISO-e-GitHub/iso/varredura.tar.gz e varredura-resumo.txt
#
# O que junta:
#  1) todos os ficheiros do sistema que NÃO vieram de nenhum pacote Debian (o que o CarinaeOS acrescentou)
#  2) todos os ficheiros de pacotes Debian que foram MUDADOS (ex.: ícones trocados pelo lótus, configs)
#  3) a lista de pacotes instalados, os Flatpak, os serviços ligados e as definições por omissão
# NÃO junta nada pessoal: nada de /home (só os nomes das definições do CarinaeOS), senhas, chaves,
# ligações Wi-Fi/VPN, certificados privados, pontos de restauro.
set -u
export LC_ALL=C
U=${SUDO_USER:-leo}
CASA=$(getent passwd "$U" | cut -d: -f6)
DEST="$CASA/CarinaeOS/6-ISO-e-GitHub/iso"
T=$(mktemp -d)
mkdir -p "$DEST" "$T/v"
echo "A varrer o sistema… (2 a 5 minutos)"

# o que NUNCA sai do PC (segredos e coisas de cada máquina)
FORA='^/etc/(shadow|gshadow|passwd|group|subuid|subgid|sudoers|machine-id|hostname|hosts|fstab|crypttab|mtab|adjtime|resolv\.conf|ld\.so\.cache|\.pwd\.lock)|^/etc/ssh/ssh_host_|^/etc/ssl/private|^/etc/NetworkManager/system-connections|^/etc/wireguard|^/etc/openvpn|^/etc/timeshift|^/etc/samba/(private|.*\.tdb)|^/etc/cups/(ppd|classes|printers|subscriptions)|\.(key|pem|p12|kdbx)$|^/etc/(shadow|gshadow|passwd|group)-|^/var/lib/carinaeos/fantasmas|/__pycache__/|\.pyc$|icon-theme\.cache$|/mimeinfo\.cache$|^/etc/\.|/gschemas\.compiled$|^/etc/apparmor\.d/cache|^/etc/udev/hwdb\.bin|^/usr/lib/modules/|^/usr/src/|^/usr/share/mime/|^/usr/lib/x86_64-linux-gnu/gdk-pixbuf.*loaders\.cache|^/usr/lib/locale/locale-archive|^/etc/alternatives/|^/usr/share/info/dir|^/etc/ld\.so\.conf\.d/x86_64|^/usr/local/share/fonts/.*\.uuid|\.uuid$|^/var/lib/flatpak|^/etc/lvm/(archive|backup)|^/etc/initramfs-tools/conf\.d/resume|^/etc/carinaeos/.*\.cred$|^/usr/local/share/avanti/|^/usr/local/bin/avanti$|^/var/lib/carinaeos/limpeza-arquivo/|/dosdevices/'

# 1) ficheiros que nenhum pacote instalou
# (com o /usr unido, um pacote que diz /lib/x tem o ficheiro em /usr/lib/x: contam os dois)
cat /var/lib/dpkg/info/*.list 2>/dev/null | sed -E 'p; s#^/(lib|lib64|bin|sbin)/#/usr/\1/#' | sort -u > "$T/dos-pacotes.txt"
find /usr /etc /opt /var/lib/carinaeos /boot/grub/themes -xdev \( -type f -o -type l \) 2>/dev/null \
  | grep -vE "$FORA" | sort -u > "$T/todos.txt"
comm -23 "$T/todos.txt" "$T/dos-pacotes.txt" > "$T/v/sem-pacote.txt"

# 2) ficheiros de pacotes que foram mudados (md5 diferente do pacote)
dpkg --verify 2>/dev/null | awk '$1 ~ /5/ {print $NF}' | grep -vE "$FORA" | sort -u > "$T/v/mudados.txt"

# 3) pacotes, Flatpak, serviços, sessões, definições
dpkg-query -W -f='${Package}\t${Version}\t${db:Status-Abbrev}\n' | sort > "$T/v/pacotes.txt"
apt-mark showmanual | sort > "$T/v/pacotes-manuais.txt"
cat /etc/apt/sources.list /etc/apt/sources.list.d/* 2>/dev/null | grep -v '^#' | grep . > "$T/v/fontes-apt.txt"
flatpak list --system --columns=application,origin,branch 2>/dev/null > "$T/v/flatpak-sistema.txt"
sudo -u "$U" flatpak list --user --columns=application,origin,branch 2>/dev/null > "$T/v/flatpak-utilizador.txt"
flatpak remotes --system 2>/dev/null > "$T/v/flatpak-remotos.txt"
systemctl list-unit-files --state=enabled --no-pager 2>/dev/null > "$T/v/servicos-sistema.txt"
sudo -u "$U" XDG_RUNTIME_DIR=/run/user/$(id -u "$U") systemctl --user list-unit-files --state=enabled --no-pager 2>/dev/null > "$T/v/servicos-utilizador.txt"
pip3 list --path /usr/local/lib/python3*/dist-packages 2>/dev/null > "$T/v/pip-sistema.txt"
cat /proc/cmdline > "$T/v/linha-do-kernel.txt"
ls /etc/default/grub.d/ > "$T/v/grub-d.txt" 2>&1
# as definições do CarinaeOS deste utilizador (o que o Leo vê hoje): para saber os valores por omissão.
# Só os ficheiros de aparência/ambiente; nada de redes, contas, senhas, histórico.
mkdir -p "$T/v/definicoes"
for f in "$CASA"/.config/carinaeos/* "$CASA"/.config/carinaeos-shell*.json "$CASA"/.config/gtk-3.0/settings.ini \
         "$CASA"/.config/gtk-4.0/settings.ini "$CASA"/.config/qt6ct/qt6ct.conf "$CASA"/.config/kdeglobals; do
  [ -f "$f" ] || continue
  case "$(basename "$f")" in *rede*|*senha*|*conta*|*historico*|*recentes*|*vpn*|*token*|*.db|*cofre*|*chave*) continue ;; esac
  [ "$(stat -c %s "$f")" -lt 300000 ] && cp "$f" "$T/v/definicoes/"
done
ls -la "$CASA"/.config/carinaeos > "$T/v/definicoes-lista.txt" 2>&1
ls -la /etc/skel /etc/skel/.config 2>/dev/null > "$T/v/skel-lista.txt"

# o arquivo: as cópias dos ficheiros. Ficam SÓ na lista (sem cópia): os maiores de 60 MB, o /opt (menos os
# programas do CarinaeOS, /opt/carinae-*) e os
# módulos de Python/Node instalados à mão (são de terceiros; a ISO instala-os pela lista).
cat "$T/v/sem-pacote.txt" "$T/v/mudados.txt" | sort -u > "$T/candidatos.txt"
xargs -d '\n' -a "$T/candidatos.txt" stat -c '%F|%s|%n' 2>/dev/null \
  | awk -F'|' '$1 ~ /link/ || $2 < 62914560 {sub(/^[^|]*\|[^|]*\|/, ""); print}' \
  | grep -vE '^/usr/local/lib/python[0-9.]*/|^/usr/(local/)?lib/node_modules/|^/usr/lib/jvm/' \
  | awk '!/^\/opt\// || /^\/opt\/carinae-/' > "$T/levar.txt"
xargs -d '\n' -a "$T/candidatos.txt" stat -c '%s %n' 2>/dev/null | awk '$1 >= 62914560' > "$T/v/grandes-de-fora.txt"
# só ficheiros normais: um atalho para um dispositivo (/dev/ttyS0, um disco) prendia o md5sum para sempre
xargs -d '\n' -a "$T/levar.txt" stat -c '%F|%n' 2>/dev/null | awk -F'|' '$1 == "regular file" || $1 == "regular empty file" {sub(/^[^|]*\|/, ""); print}' > "$T/normais.txt"
xargs -d '\n' -a "$T/normais.txt" timeout -s KILL 600 md5sum 2>/dev/null > "$T/v/md5.txt"
xargs -d '\n' -a "$T/levar.txt" stat -c '%a %U:%G %s %n' 2>/dev/null > "$T/v/permissoes.txt"
tar -czf "$DEST/varredura.tar.gz" -C "$T" v -C / -T <(sed 's#^/##' "$T/levar.txt") 2>"$DEST/varredura-avisos.txt"

{
  echo "VARREDURA $(date '+%d/%m/%Y %H:%M')"
  echo "ficheiros sem pacote:      $(wc -l < "$T/v/sem-pacote.txt")"
  echo "ficheiros de pacotes mudados: $(wc -l < "$T/v/mudados.txt")"
  echo "pacotes instalados:        $(wc -l < "$T/v/pacotes.txt")"
  echo "tamanho do arquivo:        $(du -h "$DEST/varredura.tar.gz" | cut -f1)"
  echo; echo "por pasta (sem pacote):"
  awk -F/ '{print "/"$2"/"$3"/"$4"/"$5}' "$T/v/sem-pacote.txt" | sort | uniq -c | sort -rn | head -60
} > "$DEST/varredura-resumo.txt"
chown -R "$U": "$DEST"
rm -rf "$T"
cat "$DEST/varredura-resumo.txt" | head -8
echo "Pronto. Diga ao Claude \"varredura pronta\"."
