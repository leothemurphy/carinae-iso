#!/bin/bash
# CarinaeOS - abre a ISO montada e confirma que ficou IGUAL ao PC de referência:
#  1) cada ficheiro de sistema/ está na ISO, igual (os de ao-vivo/ e os poucos que a ISO muda de propósito
#     comparam-se com o que devem ser);
#  2) os pacotes são os do PC: nenhum em falta e NENHUM A MAIS com programas ou arranques próprios
#     (era assim que entravam o Discover, o Spectacle, o KWallet… que o PC não tem);
#  3) nenhum desenho antigo da estrela ficou (ferramentas/estrela-antiga.md5);
#  4) identidade CarinaeOS e sessão ao vivo com a sessão do CarinaeOS.
# Corre como root num Debian com xorriso e squashfs-tools:   ./ferramentas/verificar-iso.sh carinaeos.iso
set -u
export LC_ALL=C
ISO=$1
A=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
xorriso -osirrox on -indev "$ISO" -extract /live/filesystem.squashfs "$T/fs.sqfs" >/dev/null 2>&1 || { echo "ERRO: não abri a ISO"; exit 1; }
# só as pastas onde o CarinaeOS mexe (assim não é preciso espaço para o sistema inteiro)
printf '%s\n' usr/local usr/share/carinaeos usr/lib/carinaeos usr/share/icons usr/share/themes usr/share/wallpapers \
  usr/share/backgrounds usr/share/sddm usr/share/xsessions usr/share/wayland-sessions usr/share/applications usr/bin \
  usr/share/xdg-desktop-portal usr/share/polkit-1 usr/share/color-schemes usr/share/Kvantum usr/share/images \
  usr/share/desktop-base usr/share/doc/carinaeos usr/share/dbus-1 usr/share/gnome-background-properties usr/share/keyrings \
  usr/lib/systemd usr/lib/udev usr/lib/live usr/lib/os-release usr/lib/modules-load.d usr/lib/sysctl.d usr/lib/tmpfiles.d \
  etc opt var/lib/dpkg/status var/lib/dpkg/info > "$T/pastas"
unsquashfs -n -d "$T/r" -ef "$T/pastas" "$T/fs.sqfs" >/dev/null 2>&1 || { echo "ERRO: não abri o squashfs"; exit 1; }
rm -f "$T/fs.sqfs"
R="$T/r"
erros=0

echo "== 1) ficheiros do PC de referência"
# o que a ISO muda de propósito (a versão, e o que o 8000-carinaeos.hook muda com motivo)
# org.gnome.Nautilus.desktop: o PC esconde o Nautilus, que a ISO nem tem; o limpar-fantasmas do CarinaeOS tira
# os atalhos de programas que não existem (como deve ser)
MUDAM='^(etc/issue|etc/issue\.net|etc/lsb-release|usr/share/images/desktop-base/|usr/share/desktop-base/|usr/local/share/applications/org\.gnome\.Nautilus\.desktop)'
iguais=0; dif=0; faltam=0; pastas=0; > "$T/dif"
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
  # as pastas do CarinaeOS (o 8000-carinaeos.hook corre "pastas cinza"): nos temas, a pasta é um atalho para
  # /usr/share/carinaeos/pastas, mesmo que o PC de referência esteja com as azuis
  if [[ $f =~ ^usr/share/icons/(WhiteSur|WhiteSur-dark|CarinaeOS)/ ]] && [ -L "$R/$f" ] \
     && [[ $(readlink "$R/$f") == *carinaeos/pastas/* ]] && [ -e "$R/$f" ]; then
    pastas=$((pastas+1)); continue
  fi
  if [ -e "$R/$f" ] || [ -L "$R/$f" ]; then dif=$((dif+1)); echo "  DIFERENTE  /$f" >> "$T/dif"
  else faltam=$((faltam+1)); echo "  FALTA      /$f" >> "$T/dif"; fi
done < <(find . \( -type f -o -type l \) -print0)
cd - >/dev/null
echo "  iguais: $iguais   diferentes: $dif   em falta: $faltam   (pastas do CarinaeOS nos temas: $pastas)"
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

echo "== 2b) os mesmos pacotes do PC, nos dois sentidos"
nao_ha="$R/usr/share/doc/carinaeos/pacotes-do-pc-que-a-iso-nao-tem.txt"
faltam_pc=$(comm -23 <(sort -u "$A/config/pc/pacotes-pc.txt") "$T/instalados" | comm -23 - <(sort -u "$nao_ha" 2>/dev/null))
if [ -n "$faltam_pc" ]; then echo "  PACOTES DO PC QUE FALTAM:"; echo "$faltam_pc" | fmt -w 110 | sed 's/^/    /'; erros=1
else echo "  todos os $(wc -l < "$A/config/pc/pacotes-pc.txt") pacotes do PC: instalados ($(grep -c . "$nao_ha" 2>/dev/null || echo 0) não existem no Debian 13: $(tr '\n' ' ' < "$nao_ha" 2>/dev/null))"; fi
# a mais: só o que a sessão ao vivo e o instalador precisam. Um pacote a mais que traga um programa
# (usr/share/applications) ou um arranque automático (etc/xdg/autostart) é erro, tal como qualquer KDE/GNOME.
comm -13 "$A/config/pc/instalados-no-pc.txt" "$T/instalados" > "$T/a-mais"
PERMITIDOS='^(live-|user-setup|squashfs-tools$|sudo$|grub|shim|efibootmgr|os-prober|mokutil|linux-image|firmware-|avanti$|carinae-planilha$|carinae-dossie$|carinaeos$|carinaeos-(sistema|arte|repositorio)$)'
DESKTOPS='^(plasma|kde-|kwin|kwallet|kinfocenter|kmenuedit|systemsettings|discover|spectacle|kde-spectacle|gnome-shell|gnome-session|gnome-control|nautilus|evolution$|xterm$|konsole|dolphin)'
mais_apps=""
while read -r p; do
  [[ $p =~ $PERMITIDOS ]] && continue
  if [[ $p =~ $DESKTOPS ]] || grep -qE '^/(usr/share/applications/[^/]+\.desktop|etc/xdg/autostart/)' "$R/var/lib/dpkg/info/$p.list" "$R/var/lib/dpkg/info/$p:amd64.list" 2>/dev/null; then
    mais_apps="$mais_apps $p"
  fi
done < "$T/a-mais"
echo "  pacotes a mais que o PC: $(wc -l < "$T/a-mais") (bibliotecas e o que a sessão ao vivo/instalador precisam)"
if [ -n "$mais_apps" ]; then echo "  PROGRAMAS A MAIS QUE O PC NÃO TEM:$mais_apps"; erros=1; else echo "  nenhum programa nem arranque a mais que o PC"; fi

echo "== 2c) as apps próprias (código fechado, só compiladas)"
for p in carinae-planilha carinae-dossie avanti; do
  v=$(awk -v p="$p" '$1=="Package:"{n=$2} $1=="Version:" && n==p {print $2; exit}' "$R/var/lib/dpkg/status")
  if [ -n "$v" ]; then echo "  $p $v"; else echo "  FALTA: $p"; erros=1; fi
done
codigo=$(find "$R/usr/lib/avanti" "$R/usr/local/share/avanti" -name '*.py' ! -name 'arrancar.py' 2>/dev/null | head -3)
if [ -n "$codigo" ]; then echo "  ERRO: há código do Avanti na ISO: $codigo"; erros=1; else echo "  sem código do Avanti (só o compilado)"; fi

echo "== 2d) as atualizações do CarinaeOS (os pacotes desta versão e o repositório assinado)"
V=$(head -1 "$A/VERSAO" | tr -d ' \n')
for p in carinaeos carinaeos-sistema carinaeos-arte carinaeos-repositorio; do
  v=$(awk -v p="$p" '$1=="Package:"{n=$2} $1=="Version:" && n==p {print $2; exit}' "$R/var/lib/dpkg/status")
  if [ -z "$v" ]; then echo "  FALTA: $p"; erros=1; else echo "  $p $v"; fi
done
v=$(awk '$1=="Package:"{n=$2} $1=="Version:" && n=="carinaeos" {print $2; exit}' "$R/var/lib/dpkg/status")
[ "$v" = "$V" ] || { echo "  ERRO: o pacote carinaeos é a $v, a ISO é a $V"; erros=1; }
grep -q 'releases/download/atualizacoes' "$R/etc/apt/sources.list.d/carinaeos.list" 2>/dev/null \
  && echo "  repositório das atualizações: ligado" || { echo "  ERRO: falta o repositório das atualizações"; erros=1; }
fpr=$(gpg --show-keys --with-colons "$R/usr/share/keyrings/carinaeos-atualizacoes.gpg" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
[ "$fpr" = 63147861685513FBE56E947603C164B73D57BC45 ] && echo "  chave das atualizações: a certa" || { echo "  ERRO: a chave das atualizações não é a certa ($fpr)"; erros=1; }

echo "== 3) nada da estrela antiga"
achou=$(find "$R/usr" "$R/etc" -type f \( -name '*.svg' -o -name '*.png' \) -exec md5sum {} + 2>/dev/null | awk '{print $1}' | sort -u | comm -12 - <(awk '{print $1}' "$A/ferramentas/estrela-antiga.md5" | sort -u))
if [ -n "$achou" ]; then
  echo "  AINDA HÁ DESENHOS ANTIGOS:"; for m in $achou; do find "$R/usr" "$R/etc" -type f -exec md5sum {} + 2>/dev/null | grep "^$m" | sed "s#$R##"; done; erros=1
else echo "  nenhum desenho antigo da estrela"; fi
cmp -s "$R/usr/share/icons/hicolor/scalable/apps/carinaeos-estrela.svg" "$A/sistema/usr/share/icons/hicolor/scalable/apps/carinaeos-estrela.svg" \
  && echo "  o botão do menu (carinaeos-estrela) é o lótus" || { echo "  ERRO: carinaeos-estrela não é o do PC"; erros=1; }

echo "== 4) identidade e sessão ao vivo"
grep -q '^NAME="CarinaeOS"' "$R/usr/lib/os-release" && echo "  os-release: CarinaeOS" || { echo "  ERRO: os-release"; erros=1; }
grep -q 'SESSAO=carinae.desktop' "$R/usr/lib/carinaeos/ao-vivo" && echo "  sessão ao vivo: CarinaeOS" || { echo "  ERRO: sessão ao vivo"; erros=1; }
[ -L "$R/etc/systemd/system/multi-user.target.wants/carinaeos-ao-vivo.service" ] && echo "  entrada sem senha na sessão ao vivo: ligada" || { echo "  ERRO: o carinaeos-ao-vivo não está ligado"; erros=1; }
ls "$R/usr/share/xsessions" "$R/usr/share/wayland-sessions" 2>/dev/null | grep '\.desktop$' | tr '\n' ' ' | sed 's/^/  sessões: /'; echo
[ -f "$R/usr/share/wallpapers/CarinaeOS-Lago/contents/images/2560x1440.jpg" ] && echo "  papel Lago: sim" || { echo "  ERRO: falta o papel Lago"; erros=1; }
grep -q 'papelClaro": "Lago"' "$R/etc/skel/.config/carinaeos/aparencia.json" && echo "  utilizadores novos: tema claro com o Lago" || { echo "  ERRO: skel"; erros=1; }

echo "== 5) nada pessoal e o que a 1.5 trouxe"
cmp -s "$R/usr/share/carinaeos/marca/avatar-redondo.png" "$A/ferramentas/so-iso/usr/share/carinaeos/marca/avatar-redondo.png" \
  && echo "  foto de reserva: o logótipo (nenhuma foto pessoal)" || { echo "  ERRO: a foto de reserva não é a neutra"; erros=1; }
ls -a "$R/etc/skel" 2>/dev/null | grep -q '^\.face' && { echo "  ERRO: há uma .face no /etc/skel"; erros=1; } || echo "  /etc/skel sem .face"
grep -q ': 3;   // sem nada guardado' "$R/usr/local/share/carinaeos/shell/shell/areas.js" && grep -q ': 3;   // sem nada guardado' "$R/usr/local/share/carinaeos-wl/shell/shell/areas.js" \
  && echo "  utilizadores novos: 3 áreas de trabalho" || { echo "  ERRO: áreas de trabalho"; erros=1; }
grep -q 'definirAparenciaDock' "$R/usr/local/share/carinaeos/configuracoes/configuracoes.py" && echo "  Configurações › Dock › Cor e vidro: sim" || { echo "  ERRO: Cor e vidro da Dock"; erros=1; }
grep -q 'coresAbertas' "$R/usr/local/share/carinaeos-wl/shell/dock/Faixa.qml" && echo "  lançador: cores e páginas" || { echo "  ERRO: lançador"; erros=1; }
grep -q '/usr/local/share/carinaeos/configuracoes' "$R/usr/share/carinaeos/boasvindas/boasvindas.py" && echo "  primeiros passos: tema e papel do CarinaeOS" || { echo "  ERRO: primeiros passos"; erros=1; }
[ -x "$R/usr/lib/carinaeos/juntar" ] && [ -f "$R/usr/share/polkit-1/actions/org.carinaeos.juntar-ver.policy" ] && echo "  Juntar discos: sim" || { echo "  ERRO: Juntar discos"; erros=1; }
grep -q 'Icon=carinaeos-juntar' "$R/usr/local/share/applications/carinaeos-juntar.desktop" && echo "  ícones novos: sim" || { echo "  ERRO: ícones"; erros=1; }

echo "== 6) o instalador do CarinaeOS (sem o Calamares) e o GRUB sem internet"
[ -x "$R/usr/lib/carinaeos/instalador" ] && [ -f "$R/usr/local/share/carinaeos/instalador/Main.qml" ] && [ -f "$R/usr/local/share/carinaeos/instalador/traducoes.js" ] && [ -f "$R/usr/local/share/carinaeos/instalador/mapa.svg" ] && [ -x "$R/usr/local/bin/carinaeos-instalador" ] \
  && echo "  instalador: sim" || { echo "  ERRO: falta o instalador"; erros=1; }
grep -q 'carinaeos-instalador' "$R/usr/local/share/carinaeos/shell/shell/Fundo.qml" && grep -q 'carinaeos-instalador' "$R/usr/local/share/carinaeos-wl/shell/shell/Fundo.qml" \
  && echo "  o atalho «Instalar o CarinaeOS» abre-o (X11 e Wayland)" || { echo "  ERRO: o atalho não abre o instalador"; erros=1; }
# (os programas que o instalador usa, pelos pacotes: aqui só se abrem algumas pastas da imagem)
for p in squashfs-tools ntfs-3g dosfstools fdisk e2fsprogs util-linux os-prober; do
  grep -qxF "$p" "$T/instalados" || { echo "  ERRO: falta o pacote $p (o instalador precisa)"; erros=1; }
done
ls "$R/usr/share/applications" "$R/usr/local/share/applications" 2>/dev/null | grep -qi calamares && { echo "  ERRO: ainda há atalhos do Calamares"; erros=1; } || echo "  sem o Calamares"
# o repositório da ISO (dists/ + pool/): o índice tem de bater com o Release (senão o apt recusa-o) e ter os dois GRUB
xorriso -osirrox on -indev "$ISO" -extract /dists "$T/dists" >/dev/null 2>&1
rel=$(ls "$T"/dists/*/Release 2>/dev/null | head -1)
if [ -z "$rel" ]; then echo "  ERRO: a ISO não tem o repositório (dists/)"; erros=1
else
  d=$(dirname "$rel"); mal=0
  while read -r h tam f; do
    [ -f "$d/$f" ] && [ "$f" != Release ] || continue   # (o Release lista-se a si próprio)
    [ "$(sha256sum "$d/$f" | cut -d' ' -f1)" = "$h" ] || { echo "  ERRO: $f não bate com o Release (o apt recusa-o)"; mal=1; erros=1; }
  done < <(awk '/^SHA256:/{f=1; next} /^[A-Za-z]/{f=0} f' "$rel")
  [ $mal = 0 ] && echo "  repositório da ISO: índices iguais ao Release"
  for p in grub-pc grub-efi-amd64 grub-efi-amd64-signed shim-signed; do
    zcat "$d"/main/binary-amd64/Packages.gz 2>/dev/null | grep -qx "Package: $p" || { echo "  ERRO: falta o $p no repositório da ISO"; erros=1; }
  done
  echo "  GRUB no repositório da ISO: $(zcat "$d"/main/binary-amd64/Packages.gz 2>/dev/null | grep -cE '^Package: (grub-pc|grub-efi-amd64|grub-efi-amd64-signed|shim-signed)$') de 4"
fi

[ $erros = 0 ] && echo "== A ISO ESTÁ IGUAL AO PC DE REFERÊNCIA" || echo "== HÁ DIFERENÇAS (ver acima)"
exit $erros
