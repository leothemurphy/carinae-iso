#!/bin/bash
# CarinaeOS - abre a ISO montada e confirma que ficou IGUAL ao PC de referência:
#  1) cada ficheiro de sistema/ está na ISO, igual (os de ao-vivo/ e os poucos que a ISO muda de propósito
#     comparam-se com o que devem ser);
#  2) todos os pacotes da lista estão instalados;
#  3) nenhum desenho antigo da estrela ficou (ferramentas/estrela-antiga.md5);
#  4) identidade CarinaeOS e sessão ao vivo com a sessão do CarinaeOS.
# Corre como root num Debian com xorriso e squashfs-tools:   ./ferramentas/verificar-iso.sh carinaeos.iso
set -u
ISO=$1
A=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
xorriso -osirrox on -indev "$ISO" -extract /live/filesystem.squashfs "$T/fs.sqfs" >/dev/null 2>&1 || { echo "ERRO: não abri a ISO"; exit 1; }
# só as pastas onde o CarinaeOS mexe (assim não é preciso espaço para o sistema inteiro)
printf '%s\n' usr/local usr/share/carinaeos usr/lib/carinaeos usr/share/icons usr/share/themes usr/share/wallpapers \
  usr/share/backgrounds usr/share/sddm usr/share/xsessions usr/share/wayland-sessions usr/share/applications usr/bin \
  usr/share/xdg-desktop-portal usr/share/polkit-1 usr/share/color-schemes usr/share/Kvantum usr/share/images \
  usr/share/desktop-base usr/share/doc/carinaeos usr/share/dbus-1 usr/share/gnome-background-properties \
  usr/lib/systemd usr/lib/udev usr/lib/live usr/lib/os-release usr/lib/modules-load.d usr/lib/sysctl.d usr/lib/tmpfiles.d \
  etc opt var/lib/dpkg/status > "$T/pastas"
unsquashfs -n -d "$T/r" -ef "$T/pastas" "$T/fs.sqfs" >/dev/null 2>&1 || { echo "ERRO: não abri o squashfs"; exit 1; }
rm -f "$T/fs.sqfs"
R="$T/r"
erros=0

echo "== 1) ficheiros do PC de referência"
# o que a ISO muda de propósito (a versão, e o que o 8000-carinaeos.hook muda com motivo)
# org.gnome.Nautilus.desktop: o PC esconde o Nautilus, que a ISO nem tem; o limpar-fantasmas do CarinaeOS tira
# os atalhos de programas que não existem (como deve ser)
MUDAM='^(etc/issue|etc/issue\.net|etc/lsb-release|usr/share/images/desktop-base/|usr/share/desktop-base/|usr/local/share/applications/org\.gnome\.Nautilus\.desktop)'
iguais=0; dif=0; faltam=0; > "$T/dif"
cd "$A/sistema"
while IFS= read -r -d '' f; do
  f=${f#./}
  [[ $f =~ $MUDAM ]] && continue
  o="$A/sistema/$f"; [ -e "$A/ao-vivo/$f" ] && o="$A/ao-vivo/$f"
  if [ -L "$o" ]; then
    [ -L "$R/$f" ] && [ "$(readlink "$o")" = "$(readlink "$R/$f")" ] && { iguais=$((iguais+1)); continue; }
  elif [ -f "$R/$f" ] && cmp -s "$o" "$R/$f"; then
    iguais=$((iguais+1)); continue
  fi
  if [ -e "$R/$f" ] || [ -L "$R/$f" ]; then dif=$((dif+1)); echo "  DIFERENTE  /$f" >> "$T/dif"
  else faltam=$((faltam+1)); echo "  FALTA      /$f" >> "$T/dif"; fi
done < <(find . \( -type f -o -type l \) -print0)
cd - >/dev/null
echo "  iguais: $iguais   diferentes: $dif   em falta: $faltam"
head -60 "$T/dif"
[ $((dif + faltam)) -eq 0 ] || erros=1

echo "== 2) pacotes"
lista=$(grep -v '^#' "$A/config/package-lists/carinaeos.list.chroot" | tr -s ' \t' '\n' | grep .)
sem=""
# os pacotes instalados (nome exato; um "+" no nome, como libstdc++6, não confunde a procura)
awk 'BEGIN{RS=""} /\nStatus: install ok installed/ {for (i=1;i<=NF;i++) if ($i=="Package:") {print $(i+1); break}}' \
  "$R/var/lib/dpkg/status" | sort -u > "$T/instalados"
for p in $lista libwlroots-0.19; do
  grep -qxF "$p" "$T/instalados" || sem="$sem $p"
done
if [ -n "$sem" ]; then echo "  NÃO INSTALADOS:$sem"; erros=1; else echo "  todos os $(echo $lista | wc -w) pacotes da lista + wlroots 0.19: instalados"; fi

echo "== 3) nada da estrela antiga"
achou=$(find "$R/usr" "$R/etc" -type f \( -name '*.svg' -o -name '*.png' \) -exec md5sum {} + 2>/dev/null | awk '{print $1}' | sort -u | comm -12 - <(awk '{print $1}' "$A/ferramentas/estrela-antiga.md5" | sort -u))
if [ -n "$achou" ]; then
  echo "  AINDA HÁ DESENHOS ANTIGOS:"; for m in $achou; do find "$R/usr" "$R/etc" -type f -exec md5sum {} + 2>/dev/null | grep "^$m" | sed "s#$R##"; done; erros=1
else echo "  nenhum desenho antigo da estrela"; fi
cmp -s "$R/usr/share/icons/hicolor/scalable/apps/carinaeos-estrela.svg" "$A/sistema/usr/share/icons/hicolor/scalable/apps/carinaeos-estrela.svg" \
  && echo "  o botão do menu (carinaeos-estrela) é o lótus" || { echo "  ERRO: carinaeos-estrela não é o do PC"; erros=1; }

echo "== 4) identidade e sessão ao vivo"
grep -q '^NAME="CarinaeOS"' "$R/usr/lib/os-release" && echo "  os-release: CarinaeOS" || { echo "  ERRO: os-release"; erros=1; }
grep -q 'Session=carinae.desktop' "$R/usr/lib/live/config/2100-carinaeos-ao-vivo" && echo "  sessão ao vivo: CarinaeOS" || { echo "  ERRO: sessão ao vivo"; erros=1; }
ls "$R/usr/share/xsessions" "$R/usr/share/wayland-sessions" 2>/dev/null | grep '\.desktop$' | tr '\n' ' ' | sed 's/^/  sessões: /'; echo
[ -f "$R/usr/share/wallpapers/CarinaeOS-Lago/contents/images/2560x1440.jpg" ] && echo "  papel Lago: sim" || { echo "  ERRO: falta o papel Lago"; erros=1; }
grep -q 'papelClaro": "Lago"' "$R/etc/skel/.config/carinaeos/aparencia.json" && echo "  utilizadores novos: tema claro com o Lago" || { echo "  ERRO: skel"; erros=1; }

[ $erros = 0 ] && echo "== A ISO ESTÁ IGUAL AO PC DE REFERÊNCIA" || echo "== HÁ DIFERENÇAS (ver acima)"
exit $erros
