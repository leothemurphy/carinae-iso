## CarinaeOS 1.8.2

Quem já tem a 1.8 recebe esta versão no app **Atualizações**.

### O que vem
- **As atualizações chegam sozinhas**: o sistema procura versões novas 10 minutos depois de entrar e de 6 em 6 horas, e avisa com uma notificação.
- O **«Procurar de novo»** do app Atualizações vai mesmo procurar.

## CarinaeOS 1.8.1

Quem já tem a 1.8 recebe esta versão no app **Atualizações** (não é preciso reinstalar).

### O que vem
- **Ecrã de entrada** na cor do lótus: o aro da foto, a senha e o botão de entrar em lilás.
- **Forçar o encerramento** (Ctrl+Alt+Del): mostra também o que corre **em segundo plano** (sem janela), como no Windows.

## CarinaeOS 1.8

A primeira versão com **atualizações**: quem instala a 1.8 recebe as versões seguintes (1.8.1, 1.8.2, …) no app
**Atualizações**, sem reinstalar — cada uma com o número e a lista do que vem nela, e com um ponto de restauro antes.

### Novidades
- **Atualizações do CarinaeOS** pelo apt, num repositório assinado com a chave do CarinaeOS. Quem tem a 1.7 liga-as
  uma vez com o `ligar-atualizacoes.sh` (release «atualizacoes»).
- **Dock**: o menu do botão direito dos ícones já não desaparece sozinho (com a Dock em «esconder e aparecer com o rato»).
- **Ctrl+Alt+Del** e **Ctrl+Shift+Esc**, como no Windows: abrem o «Forçar o encerramento» (fechar um aplicativo
  travado; bloquear, sair, desligar, Monitor) — nas sessões X11 e Wayland.
- **Ecrã de entrada**: o campo de entrada novo (foto redonda, cartão de vidro, senha numa pílula com o botão de entrar).

### Como juntar as partes
Baixe todas as partes (`.parte00`, `.parte01`, …) para a mesma pasta e junte-as:

- **Linux / macOS:** `cat CarinaeOS-*-amd64.iso.parte* > CarinaeOS.iso`
- **Windows (PowerShell):** `cmd /c copy /b CarinaeOS-1.8.2-amd64.iso.parte00+CarinaeOS-1.8.2-amd64.iso.parte01 CarinaeOS.iso`

Confirme com o `.sha256` e grave numa pen com o Balena Etcher, o Rufus ou `dd`.
