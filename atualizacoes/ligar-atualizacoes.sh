#!/bin/bash
# CarinaeOS — ligar as atualizações num CarinaeOS 1.7 (ou mais antigo). Uma vez só: depois disto as versões novas
# aparecem sozinhas no app Atualizações (com o número e o que vem em cada uma).
#   sudo bash ligar-atualizacoes.sh
# Faz: põe o repositório das atualizações (assinado com a chave do CarinaeOS), cria um ponto de restauro e instala
# a versão mais nova do CarinaeOS. Não mexe nos seus ficheiros pessoais.
set -u
[ "$(id -u)" -eq 0 ] || { echo "Corra com sudo:  sudo bash $0"; exit 1; }
FPR=63147861685513FBE56E947603C164B73D57BC45
URL=${CARINAEOS_REPO:-https://github.com/leothemurphy/carinae-iso/releases/download/atualizacoes}
K=/usr/share/keyrings/carinaeos-atualizacoes.gpg
L=/etc/apt/sources.list.d/carinaeos.list
diz() { echo "» $*"; }
erro() { echo "✗ $*"; exit 1; }
[ -f /usr/share/carinaeos/versao ] || erro "Isto não parece um CarinaeOS (falta /usr/share/carinaeos/versao)."
diz "CarinaeOS instalado: $(cat /usr/share/carinaeos/versao)"

# 1) a chave pública (vem junto deste ficheiro) — só se aceita se for a do CarinaeOS
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
base64 -d > "$T/chave.gpg" <<'CHAVE'
mDMEayw9MxYJKwYBBAHaRw8BAQdAvyo4NCtI21AkKAKO52Lt8tHjvxqydBMzCP2MqghdbsC0OUNh
cmluYWVPUyBBdHVhbGl6YcODwqfDg8K1ZXMgPGF0dWFsaXphY29lc0BjYXJpbmFlLW9zLnB0PoiT
BBMWCgA7FiEEYxR4YWhVE/vlbpR2A8Fktz1XvEUFAmssPTMCGwMFCwkIBwICIgIGFQoJCAsCBBYC
AwECHgcCF4AACgkQA8Fktz1XvEUh1AD/b+ep1pOl9PvEzAzea7j4ZhV2t+uc9IFf4dpMVa+H4c0A
/RzjwgNB6fP318trP2stebdP7zdN0f3UJGUQKFiQLuII
CHAVE
f=$(gpg --show-keys --with-colons "$T/chave.gpg" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}')
[ "$f" = "$FPR" ] || erro "a chave não é a do CarinaeOS ($f): não fiz nada."
install -m 644 "$T/chave.gpg" "$K"
cat > "$L" <<LISTA
# CarinaeOS — as atualizações do sistema (versões novas do CarinaeOS, sem reinstalar). Assinado com a chave
# do CarinaeOS (impressão digital 6314 7861 6855 13FB E56E 9476 03C1 64B7 3D57 BC45). O app Atualizações mostra
# o que vem em cada versão. https://github.com/leothemurphy/carinae-iso/releases/tag/atualizacoes
deb [signed-by=$K] $URL ./
LISTA
diz "repositório das atualizações ligado"

# 2) ler o repositório (só o do CarinaeOS, para ser rápido; os do Debian já estão em dia)
apt-get update -q -o Dir::Etc::sourcelist="$L" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 \
  || erro "não consegui ler o repositório das atualizações (há internet?)."
NOVA=$(apt-cache policy carinaeos | awk '/Candidat/{print $2; exit}')
[ -n "$NOVA" ] && [ "$NOVA" != "(none)" ] && [ "$NOVA" != "(nenhum)" ] || erro "o repositório não tem o CarinaeOS (tente mais tarde)."
diz "versão nova: CarinaeOS $NOVA"
apt-cache show "carinaeos=$NOVA" | sed -n '/^Description/,/^[A-Z]/p' | sed '1s/^Description: //; /^[A-Z][a-z-]*:/d; s/^ //; s/^\.$//'

# 3) um ponto de restauro antes (se o Timeshift estiver instalado), como o app Atualizações faz
if [ -x /usr/lib/carinaeos/atualizar ] && command -v timeshift >/dev/null; then
    diz "a criar um ponto de restauro (a primeira vez pode demorar vários minutos)…"
    /usr/lib/carinaeos/atualizar ponto "Antes do CarinaeOS $NOVA" | grep -v '^@' || erro "não consegui criar o ponto de restauro: não instalei nada."
fi

# 4) instalar
diz "a instalar o CarinaeOS $NOVA…"
DEBIAN_FRONTEND=noninteractive apt-get install -y -q -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold carinaeos \
  || erro "a instalação falhou. Pode voltar atrás no app Atualizações › Pontos de restauro."
echo "$NOVA" > /usr/share/carinaeos/versao

# 5) os acertos da pessoa que correu isto (ex.: o Ctrl+Alt+Del no atalhos.conf)
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] && [ -x /usr/lib/carinaeos/migracoes/correr ]; then
    runuser -u "$SUDO_USER" -- env HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" /usr/lib/carinaeos/migracoes/correr
fi
echo
echo "✓ CarinaeOS $NOVA instalado. Termine a sessão e volte a entrar (ou reinicie) para ficar tudo ativo."
echo "  As próximas versões aparecem no app Atualizações, com o número e o que vem em cada uma."
