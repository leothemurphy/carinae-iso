#!/bin/bash
# CarinaeOS - o índice ASSINADO do repositório das atualizações (corre FORA do GitHub: a chave privada só existe no
# PC do Leo, em ~/CarinaeOS/5-Sistema/Atualizacoes/chave/, e nunca entra no repositório).
#     GNUPGHOME=… ferramentas/indice-atualizacoes.sh PASTA_COM_TODOS_OS_DEB
# PASTA_COM_TODOS_OS_DEB: os .deb que estão na release "atualizacoes" (todos, os antigos também), tal e qual.
# Escreve atualizacoes/repo/{Packages,Packages.gz,Release,InRelease,Release.gpg}; ao enviar para o GitHub, o
# workflow «Atualizações» publica-os na release. Precisa do apt-utils (apt-ftparchive) e do gpg.
set -euo pipefail
D=$(cd "$(dirname "$0")/.." && pwd); P=$(readlink -f "$1"); O="$D/atualizacoes/repo"
FPR=63147861685513FBE56E947603C164B73D57BC45
gpg --list-secret-keys "$FPR" >/dev/null 2>&1 || { echo "falta a chave privada das atualizações ($FPR)"; exit 1; }
mkdir -p "$O"
cd "$P"
ls ./*.deb >/dev/null 2>&1 || echo "(sem pacotes: índice vazio — serve para o repositório já existir)"
apt-ftparchive packages . > "$O/Packages"
gzip -9nc "$O/Packages" > "$O/Packages.gz"
cd "$O"
apt-ftparchive -o APT::FTPArchive::Release::Origin=CarinaeOS -o APT::FTPArchive::Release::Label=CarinaeOS \
  -o APT::FTPArchive::Release::Suite=estavel -o APT::FTPArchive::Release::Codename=estavel \
  -o APT::FTPArchive::Release::Architectures="amd64 all" \
  -o APT::FTPArchive::Release::Description="CarinaeOS - atualizações" release . > Release.novo
mv Release.novo Release
rm -f InRelease Release.gpg
gpg --batch --yes --local-user "$FPR" --digest-algo SHA512 --clearsign -o InRelease Release
gpg --batch --yes --local-user "$FPR" --digest-algo SHA512 -abs -o Release.gpg Release
# confirmar: a assinatura é a certa e cada .deb bate com o Packages
gpgv --keyring "$D/atualizador/usr/share/keyrings/carinaeos-atualizacoes.gpg" InRelease
awk '/^Filename:/{f=$2} /^SHA256:/{print $2, f}' Packages | while read -r h f; do
  [ -n "$f" ] || continue
  [ "$(sha256sum "$P/$f" | cut -d' ' -f1)" = "$h" ] || { echo "ERRO: $f não bate"; exit 1; }
done
echo "índice: $(grep -c '^Package:' Packages) pacotes"; grep -E '^(Package|Version):' Packages | paste - - | sed 's/Package: //; s/\tVersion: / /'
