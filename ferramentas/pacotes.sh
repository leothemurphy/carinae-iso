#!/bin/bash
# CarinaeOS - refaz a lista de pacotes da ISO a partir da varredura do PC de referência:
# os pacotes que o Leo instalou à mão (sem os de compilar — C, Rust, MinGW —, o Wine, os da NVIDIA antiga, VirtualBox, GNOME/KDE e
# os programas pessoais; a Planilha, o Dossiê e o Avanti entram pelo hook 0300-apps-proprias) + as bibliotecas de execução dos "-dev" + o que só a ISO precisa.
#     bash ferramentas/pacotes.sh /caminho/varredura.tar.gz
set -e
export LC_ALL=C
A=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf $T' EXIT
tar xzf "$1" -C $T v/pacotes.txt v/pacotes-manuais.txt
EXC='^(calamares|nvidia|libnvidia|virtualbox|linux-(image|headers)-[0-9]|linux-headers-amd64|grub-efi|gcc|g\+\+|cpp-|cmake|build-essential|make$|automake|autoconf|pkg-config|chatgpt|claude-desktop|proton-pass|alwaysclean|gdm3|gnome-shell|gnome-session|plasma-|kde-plasma|task-|adb$|android-|debootstrap|gdb$|npm$|xserver-xorg-video-nvidia|firmware-nvidia|glx-alternative|nvidia-|dkms|intel-microcode$|libwlroots-|libdisplay-info3$)|craft|-dev$|-dev-tools$|-doc$|^(cargo$|rustc$|rust-|libstd-rust|clang|libclang|lld-|llvm-|binutils-mingw|mingw-|gcc-mingw|g\+\+-mingw|libz-mingw|wine|libwine|sunshine|termius|twindesk|helium-bin|home-assistant-installer|evdi-dkms|libevdi|carinae-documentos$|carinae-planilha$|carinae-dossie$|avanti$)'
awk -F'\t' '$3 ~ /^ii/ {print $1}' $T/v/pacotes.txt | sed 's/:amd64$//;s/:i386$//' | sort -u > $T/inst
grep -vE "$EXC" $T/v/pacotes-manuais.txt > $T/l
for d in $(grep -E -- '-dev$' $T/v/pacotes-manuais.txt); do grep -E "^${d%-dev}[0-9a-z.-]*$" $T/inst | grep -vE -- '-dev$|-doc$|-dev-' || true; done >> $T/l
{ echo "# CarinaeOS - os pacotes do sistema: os mesmos que estão no PC de referência (gerado por"
  echo "# ferramentas/pacotes.sh a partir da varredura), mais o que só a ISO precisa (sessão ao vivo e instalador)."
  echo; echo "# ---- só a ISO ----"
  echo "live-boot live-config live-config-systemd user-setup sudo live-tools squashfs-tools ntfs-3g dosfstools"
  echo "breeze-cursor-theme"
  echo; echo "# ---- a base gráfica (no PC vieram como dependências; aqui ficam explícitas) ----"
  echo "xserver-xorg xserver-xorg-input-all xserver-xorg-video-all x11-xkb-utils xinit xdg-desktop-portal"
  echo "xdg-desktop-portal-gtk xdg-utils xdg-user-dirs-gtk polkitd pkexec upower adwaita-icon-theme dconf-cli"
  echo "gstreamer1.0-pipewire gstreamer1.0-plugins-ugly heif-gdk-pixbuf heif-thumbnailer webp-pixbuf-loader"
  echo "iio-sensor-proxy fprintd lm-sensors cups-pk-helper system-config-printer-udev usbmuxd kdeconnect"
  echo "bind9-dnsutils inxi tree zip"
  echo; echo "# ---- como no PC ----"
  sort -u $T/l | grep -vE "$EXC" | fmt -w 110; } > "$A/config/package-lists/carinaeos.list.chroot"
echo "lista refeita: $(sort -u $T/l | wc -l) pacotes"
# TODOS os pacotes instalados no PC (não só os escolhidos à mão), com as mesmas exclusões: a ISO instala
# exatamente estes, sem os "recomendados" do Debian (era por aí que entravam o Discover, o Spectacle, o
# KWallet… que o PC não tem). O hook 0200-pacotes-pc instala-os; o verificar-iso compara nos dois sentidos.
mkdir -p "$A/config/pc"
awk -F'\t' '$3 ~ /^ii/ {print $1}' $T/v/pacotes.txt | grep -v ':i386$' | sed 's/:amd64$//' | sort -u > "$A/config/pc/instalados-no-pc.txt"
grep -vE "$EXC" "$A/config/pc/instalados-no-pc.txt" > "$A/config/pc/pacotes-pc.txt"
echo "pacotes do PC para a ISO: $(wc -l < "$A/config/pc/pacotes-pc.txt") (de $(wc -l < "$A/config/pc/instalados-no-pc.txt") instalados no PC)"
