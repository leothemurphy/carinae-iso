#!/bin/bash
# CarinaeOS 1.8 — Ctrl+Alt+Del e Ctrl+Shift+Esc abrem o «Forçar o encerramento» (sessão X11: carinae-wm).
# Quem já tem o seu atalhos.conf não recebe as linhas novas do modelo: acrescentam-se aqui, se faltarem.
A="${XDG_CONFIG_HOME:-$HOME/.config}/carinaeos/atalhos.conf"
[ -f "$A" ] || exit 0                          # sem ficheiro próprio: o carinae-wm já usa o modelo novo
grep -qiE '^\s*Ctrl\+Alt\+(Delete|Del)\s*=' "$A" && exit 0
{
    echo ""
    echo "# como no Windows: Forçar o encerramento (e bloquear, sair, desligar)"
    echo "Ctrl+Alt+Delete = carinaeos-encerrar"
    grep -qiE '^\s*Ctrl\+Shift\+(Escape|Esc)\s*=' "$A" || echo "Ctrl+Shift+Escape = carinaeos-encerrar"
} >> "$A"
pkill -HUP -u "$(id -u)" -x carinae-wm 2>/dev/null
echo "$(date '+%d/%m %H:%M') 0001-ctrl-alt-del: atalhos acrescentados"
exit 0
