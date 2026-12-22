# carinae-iso

A ISO do **CarinaeOS** — Debian 13 com o ambiente do CarinaeOS, **igual ao PC de referência**.

## Como é

| | |
|---|---|
| ![Área de trabalho](capturas/area.jpg) | ![Lançador](capturas/faixa.jpg) |
| ![Menu do lótus](capturas/menu.jpg) | ![Dock e leitor de música](capturas/musica.jpg) |

*Capturas do ambiente atual (30/11/2026), as mesmas do site carinae-os.pt.*

## Como funciona

| Pasta | O que é |
|---|---|
| `sistema/` | Os ficheiros do CarinaeOS **tal como estão no PC de referência** (programas, apps, ícones WhiteSur e do lótus, papéis de parede, sessões X11 e Wayland, tela de entrada, instalador). Não se mexe à mão: é gerada pelas ferramentas abaixo. |
| `ao-vivo/` | O que só existe na ISO: a sessão ao vivo (entra sem senha) e as definições por omissão de cada utilizador novo (`/etc/skel`). |
| `config/` | O live-build: lista de pacotes (a mesma do PC) e os passos dentro da imagem (`hooks`). |
| `arte/` | O fundo do menu de arranque da ISO. |
| `ferramentas/` | `varrer.sh` (corre no PC), `curar.py` e `pacotes.sh` (passam a varredura para esta pasta). |

## Atualizar a ISO a partir do PC

1. No PC: `sudo bash ferramentas/varrer.sh` → cria `varredura.tar.gz` (só lê; nada pessoal).
2. Aqui: `python3 ferramentas/curar.py varredura.tar.gz` e `bash ferramentas/pacotes.sh varredura.tar.gz`.
3. Ver `ferramentas/curar-relatorio.txt` (o que entrou e o que ficou de fora), enviar, e mudar `VERSAO`.

A construção **para** se algum programa do CarinaeOS ficar sem bibliotecas ou sem módulos de Python
(`config/hooks/normal/8900-verificar.hook.chroot`), por isso nunca sai uma ISO com um app partido.

As apps próprias de código fechado (**Carinae Planilha**, **Carinae Dossiê**, **Avanti**) entram só já
compiladas: a Planilha e o Dossiê pelos repositórios assinados delas e o Avanti pelo `.deb` publicado
(`apps-proprias/`, hook `0300-apps-proprias`). A construção **para** se faltar alguma, ou se aparecer código delas.

## Construir

- **No GitHub:** mudar `VERSAO` (publica essa versão) ou *Actions › ISO › Run workflow* (teste).
- **Num Debian 13:** `sudo apt install live-build && sudo ./construir.sh`

O que ficou de fora de propósito: o que é só daquele PC (NVIDIA antiga, VirtualBox, partilhas de rede,
monitores, a entrada "Wayland (nouveau)" no arranque), os programas pessoais, e tudo o que é privado.
