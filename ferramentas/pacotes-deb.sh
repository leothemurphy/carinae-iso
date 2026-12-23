#!/bin/bash
# CarinaeOS - os pacotes .deb do sistema, para as ATUALIZAÇÕES (quem já tem o CarinaeOS instalado recebe a versão
# nova pelo apt, no app Atualizações, sem reinstalar). Corre depois do «lb chroot» e antes do «lb binary»:
#     ferramentas/pacotes-deb.sh CHROOT SAIDA
# Faz, a partir do que está no chroot (o sistema da ISO, já com tudo):
#   carinaeos-sistema   os ficheiros de sistema/ (programas, apps, sessões, tela de entrada…) — menos /etc, /var,
#                       a arte e tudo o que já é de algum pacote do Debian (ou das apps próprias): esses ficam
#                       só na ISO (o apt nunca pode ter dois donos para o mesmo ficheiro)
#   carinaeos-arte      papéis de parede, ícones, temas (pesado e quase nunca muda: só se baixa quando muda)
#   carinaeos-repositorio  o repositório das atualizações (lista do apt e chave pública) e as migrações de
#                       cada utilizador (atualizador/)
#   carinaeos           o pacote que junta tudo; a versão dele é a versão do CarinaeOS e a descrição é
#                       "o que vem nesta atualização" (notas-atualizacao.txt), que o app Atualizações mostra
# e instala-os no chroot (dpkg), para a ISO já saber que versão tem.
set -euo pipefail
CH=$(readlink -f "$1"); SAI=$(readlink -f "${2:-debs}")
D=$(cd "$(dirname "$0")/.." && pwd)
V=$(head -1 "$D/VERSAO" | tr -d ' \n')
[[ "$V" =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "ERRO: versão estranha em VERSAO: $V"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$SAI"
export SOURCE_DATE_EPOCH=$(git -C "$D" log -1 --format=%ct 2>/dev/null || date +%s)

# ---- quem é dono de quê (o Debian e as apps próprias, no próprio chroot) ------------------------------------
# /usr unido: /bin, /sbin e /lib são /usr/bin, /usr/sbin e /usr/lib
{ cat "$CH"/var/lib/dpkg/info/*.list 2>/dev/null || true; } \
  | sed -E 's#^/(bin|sbin|lib|lib32|lib64|libx32)/#/usr/\1/#' | sed 's#^/##' | sort -u > "$T/donos"
echo "ficheiros com dono no Debian: $(wc -l < "$T/donos")"

# ---- o que entra: os caminhos de sistema/ (ficheiros e ligações), com o conteúdo do chroot ------------------
(cd "$D/sistema" && find . \( -type f -o -type l \) -printf '%P\n') | LC_ALL=C sort > "$T/todos"
grep -Ev '^(etc|var|home|root|tmp|run|proc|sys|dev|boot|srv|mnt|media)/' "$T/todos" > "$T/candidatos" || true
# (os nomes com espaços e acentos passam tal e qual: comm compara linhas inteiras)
LC_ALL=C sort -u "$T/donos" > "$T/donos.s"
LC_ALL=C comm -23 "$T/candidatos" "$T/donos.s" > "$T/nossos"
LC_ALL=C comm -12 "$T/candidatos" "$T/donos.s" > "$T/so-iso"
echo "ficam só na ISO (já têm dono no Debian): $(wc -l < "$T/so-iso")"
sed 's/^/  · /' "$T/so-iso" | head -40
ARTE='^usr/share/(wallpapers|icons|themes|Kvantum|backgrounds)/'
grep -E  "$ARTE" "$T/nossos" > "$T/arte" || true
grep -Ev "$ARTE" "$T/nossos" > "$T/sistema" || true

# ---- montar um pacote ---------------------------------------------------------------------------------------
# pacote NOME ARQ LISTA DESCRIÇÃO [DEPENDE] [VERSÃO] [DE_ONDE]
pacote() {
    local nome=$1 arq=$2 lista=$3 desc=$4 dep=${5:-} V=${6:-$V} DE=${7:-$CH} r="$T/raiz-$1" n=0
    rm -rf "$r"; mkdir -p "$r/DEBIAN"
    if [ -n "$lista" ] && [ -s "$lista" ]; then
        # só o que existe mesmo no chroot (ficheiro ou ligação)
        : > "$T/lista-ok"
        while IFS= read -r p; do
            if [ -e "$DE/$p" ] || [ -L "$DE/$p" ]; then printf '%s\n' "$p" >> "$T/lista-ok"; else echo "AVISO: falta em $DE: $p"; fi
        done < "$lista"
        tar -C "$DE" --no-recursion -T "$T/lista-ok" -cf - | tar -C "$r" --no-same-owner -xf -
        n=$(wc -l < "$T/lista-ok")
    fi
    {
        echo "Package: $nome"
        echo "Version: $V"
        echo "Architecture: $arq"
        echo "Maintainer: CarinaeOS <atualizacoes@carinae-os.pt>"
        echo "Section: misc"
        echo "Priority: optional"
        echo "Homepage: https://carinae-os.pt"
        [ -n "$dep" ] && echo "Depends: $dep"
        echo "Installed-Size: $(du -sk --exclude=DEBIAN "$r" | cut -f1)"
        printf 'Description: %s\n' "$desc"
    } > "$r/DEBIAN/control"
    # os ficheiros são de root (como no sistema instalado)
    dpkg-deb --root-owner-group -Zxz -z6 --build "$r" "$SAI/${nome}_${V}_${arq}.deb" >/dev/null
    echo "pacote: ${nome}_${V}_${arq}.deb ($n ficheiros, $(du -h "$SAI/${nome}_${V}_${arq}.deb" | cut -f1))"
}

# a descrição do "carinaeos": o que vem nesta atualização (notas-atualizacao.txt), linha a linha
notas() {
    echo "CarinaeOS $V"
    grep -v '^\s*#' "$D/notas-atualizacao.txt" | sed -E 's/^\s*$/./; s/^/ /'
}

pacote carinaeos-sistema amd64 "$T/sistema" "CarinaeOS: os programas, as apps e as sessões"
# a arte (~95 MB) só muda de versão quando o conteúdo muda: assim uma atualização não a volta a baixar.
# ferramentas/arte.versao guarda "VERSÃO SOMA" da última publicada.
SOMA_ARTE=$(cd "$CH" && python3 -c '
import hashlib, os, sys
h = hashlib.sha256()
for p in open(sys.argv[1], encoding="utf-8", errors="surrogateescape").read().splitlines():
    if os.path.islink(p): h.update(("%s L %s\n" % (p, os.readlink(p))).encode("utf-8", "surrogateescape"))
    elif os.path.isfile(p): h.update(("%s F %s\n" % (p, hashlib.sha256(open(p, "rb").read()).hexdigest())).encode("utf-8", "surrogateescape"))
print(h.hexdigest())' "$T/arte")
{ read -r VA SOMA_ANTES < "$D/ferramentas/arte.versao"; } 2>/dev/null || { VA=""; SOMA_ANTES=""; }
if [ "$SOMA_ARTE" = "$SOMA_ANTES" ] && [ -n "$VA" ]; then
    echo "arte: igual à da versão $VA (não muda)"
else
    VA=$V
    echo "ARTE MUDOU: a nova é a $V — pôr em ferramentas/arte.versao: $V $SOMA_ARTE"
fi
echo "$VA $SOMA_ARTE" > "$SAI/arte.versao"
pacote carinaeos-arte all "$T/arte" "CarinaeOS: papéis de parede, ícones e temas" "" "$VA"
# o repositório e as migrações vêm de atualizador/ (são só da ISO e das atualizações, não do PC)
(cd "$D/atualizador" && find . \( -type f -o -type l \) -printf '%P\n') | LC_ALL=C sort > "$T/repo"
# (vêm diretamente de atualizador/: durante a construção o repositório não pode estar ligado no chroot — o apt dos
# hooks falhava com ele ainda vazio; entra no fim, pelo dpkg)
pacote carinaeos-repositorio all "$T/repo" "CarinaeOS: o repositório das atualizações e as migrações" "" "$V" "$D/atualizador"
# os ficheiros de /etc do repositório ficam como "conffiles" (se alguém os mudar, o apt pergunta)
grep '^etc/' "$T/repo" | sed 's#^#/#' > "$T/conf" || true
if [ -s "$T/conf" ]; then
    # refazer o pacote com a lista dos conffiles
    r="$T/raiz-carinaeos-repositorio"; cp "$T/conf" "$r/DEBIAN/conffiles"
    dpkg-deb --root-owner-group -Zxz -z6 --build "$r" "$SAI/carinaeos-repositorio_${V}_all.deb" >/dev/null
fi
pacote carinaeos all "" "$(notas)" "carinaeos-sistema (= $V), carinaeos-arte (>= $VA), carinaeos-repositorio (= $V)"

# ---- a ISO já sabe que tem esta versão ----------------------------------------------------------------------
if [ "${INSTALAR_NO_CHROOT:-sim}" = sim ]; then
    mkdir -p "$CH/tmp/carinaeos-debs"
    cp "$SAI"/*.deb "$CH/tmp/carinaeos-debs/"
    chroot "$CH" dpkg -i /tmp/carinaeos-debs/carinaeos-sistema_"$V"_amd64.deb /tmp/carinaeos-debs/carinaeos-arte_"$VA"_all.deb \
        /tmp/carinaeos-debs/carinaeos-repositorio_"$V"_all.deb /tmp/carinaeos-debs/carinaeos_"$V"_all.deb
    rm -rf "$CH/tmp/carinaeos-debs"
    chroot "$CH" dpkg-query -W 'carinaeos*'
fi
# a lista do que ficou só na ISO (para o registo da construção)
cp "$T/so-iso" "$SAI/so-na-iso.txt"
ls -lh "$SAI"
