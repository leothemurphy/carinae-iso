#!/bin/bash
# CarinaeOS - gera a ISO: Debian 13 + o CarinaeOS exatamente como está no PC de referência
# (pasta sistema/, tirada do PC com ferramentas/varrer.sh e ferramentas/curar.py).
# Correr como root num Debian 13 (ou num contentor Debian 13) com o live-build instalado:
#     sudo ./construir.sh
# Resultado: carinaeos-amd64.hybrid.iso nesta pasta.
set -e
D=$(cd "$(dirname "$0")" && pwd)
cd "$D"
command -v lb >/dev/null || { echo "falta o live-build (apt install live-build)"; exit 1; }
V=$(head -1 VERSAO | tr -d ' \n')

# ---- limpar construções anteriores (mantém a cache de pacotes) ------------------------------
lb clean noauto >/dev/null 2>&1 || true
rm -rf config/includes.chroot config/includes.binary config/bootloaders

# ---- os ficheiros do sistema: os do PC (sistema/) e, por cima, os da sessão ao vivo (ao-vivo/) ----
I=config/includes.chroot
mkdir -p $I
cp -a sistema/. $I/
# (o repositório das atualizações e as migrações — atualizador/ — entram no fim, pelo pacote carinaeos-repositorio:
#  ligado durante a construção, o apt dos hooks falhava enquanto o repositório não existe)
cp -a ao-vivo/. $I/
# as apps próprias de código fechado (Planilha, Dossiê, Avanti): repositórios, chaves e o .deb do Avanti
# (o hook 0300-apps-proprias instala-as)
cp -a apps-proprias/. $I/
find $I -name __pycache__ -prune -exec rm -rf {} +
# a lista dos pacotes do PC (o hook 0200-pacotes-pc instala-os e depois apaga a lista)
mkdir -p $I/usr/share/carinaeos/iso
cp config/pc/pacotes-pc.txt $I/usr/share/carinaeos/iso/
# a versão desta ISO
mkdir -p $I/usr/share/carinaeos
echo "$V" > $I/usr/share/carinaeos/versao
printf 'CarinaeOS %s \\n \\l\n' "$V" > $I/etc/issue
echo "CarinaeOS $V" > $I/etc/issue.net
cat > $I/etc/lsb-release <<EOT
DISTRIB_ID=CarinaeOS
DISTRIB_RELEASE=$V
DISTRIB_CODENAME=eta
DISTRIB_DESCRIPTION="CarinaeOS $V"
EOT

# ---- menus de arranque da ISO (BIOS: syslinux; UEFI: GRUB), com o lótus ----------------------
B=config/bootloaders
mkdir -p $B
cp -a /usr/share/live/build/bootloaders/isolinux /usr/share/live/build/bootloaders/syslinux_common \
      /usr/share/live/build/bootloaders/grub-pc $B/
install -m644 arte/splash.png $B/isolinux/splash.png
install -m644 arte/splash.png $B/syslinux_common/splash.png
install -m644 arte/splash.png $B/grub-pc/splash.png
sed -i 's/^timeout .*/timeout 50/' $B/isolinux/isolinux.cfg
sed -i '/^menu title /d; s/^\tmenu label \^Utilities/\tmenu label ^Utilitarios/' $B/syslinux_common/menu.cfg
sed -i 's/#76a1d0ff/#c09b7cff/g; s/^menu tabmsg .*/menu tabmsg ENTER para iniciar, TAB para editar/; s/^menu vshift .*/menu vshift 13/' $B/syslinux_common/stdmenu.cfg
sed -i 's/menu label \^Live system (@FLAVOUR@)/menu label ^Iniciar o CarinaeOS/; s/menu label Live system (@FLAVOUR@ fail-safe mode)/menu label CarinaeOS (modo de seguranca)/' $B/syslinux_common/live.cfg.in
sed -i 's/^title-text:.*/title-text: ""/; s/top = 52%/top = 62%/; s/item_color = "#a8a8a8"/item_color = "#ffffff"/' $B/grub-pc/live-theme/theme.txt
sed -i 's/set gfxmode=800x600/set gfxmode=800x600\nset timeout=5/' $B/grub-pc/config.cfg
grep -q 'set timeout=5' $B/grub-pc/config.cfg || echo 'set timeout=5' >> $B/grub-pc/config.cfg

# ---- instalador: o grub-pc (BIOS) entra pela lista config/package-lists/instalador-bios.list.binary
# (o live-build descarrega cada lista à parte e assina o índice; o antigo gancho 9200 refazia o índice
# depois da assinatura e o apt recusava-o: «Hash Sum mismatch»)
rm -rf config/packages.binary

# ---- construir ----------------------------------------------------------------------------------
lb config
# (23/12) por etapas: entre o «chroot» (o sistema montado) e o «binary» (a imagem) fazem-se os pacotes .deb do
# CarinaeOS para as atualizações (ferramentas/pacotes-deb.sh → debs/), e a ISO fica a saber que versão tem
rm -rf debs
set -o pipefail
{
    lb bootstrap
    lb chroot
    "$D/ferramentas/pacotes-deb.sh" chroot debs
    if lb installer --help >/dev/null 2>&1; then lb installer; fi
    lb binary
} 2>&1 | tee construir.log
set +o pipefail
ls -lh *.iso debs/
