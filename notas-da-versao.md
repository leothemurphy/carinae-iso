## CarinaeOS 1.7

A ISO feita a partir do sistema atual (23/12/2026), agora com um instalador próprio.

### Novidades
- **Instalador do CarinaeOS** (no lugar do Calamares), em ecrã inteiro sobre o papel de parede Lago e em
  8 línguas (português de Portugal e do Brasil, inglês dos EUA e do Reino Unido, espanhol, francês, alemão e
  italiano):
  - todas as línguas do Debian, com os formatos de números, datas e moeda à parte;
  - mapa do mundo para o fuso horário (clicar ou procurar; deteção automática quando há internet);
  - teclado completo (modelo, disposição, variante), com o desenho das teclas e uma caixa para experimentar;
    muda logo, por isso a senha é escrita com as teclas certas;
  - disco: apagar o disco inteiro, ao lado do Windows (com uma régua para dividir o espaço) ou numa partição
    escolhida, com a pasta pessoal noutra partição se quiser; mostra o disco antes e depois;
  - conta: nome, utilizador, senha (com a força), nome do computador, entrar sem senha e, se quiser, a mesma
    senha para o administrador;
  - instala sem internet, em UEFI e em BIOS; o Windows fica no menu do arranque.
- **Primeiros passos**: depois das boas-vindas, o ecrã escurece e mostra cada parte do CarinaeOS (o lançador,
  a beira direita, Ctrl+Espaço, as áreas de trabalho, a barra de cima, o botão direito) e acaba com um resumo
  das apps.
- Quem instala começa com **3 áreas de trabalho**; um **+** na barra cria mais.
- A ISO volta a ser igual ao sistema: o menu do botão direito novo, as Configurações e o arranque da sessão
  atuais, os cursores do CarinaeOS e a **Restauração com barra de progresso**.
- O repositório de pacotes da ISO passou a ser aceite pelo apt (na 1.6 a instalação sem internet podia
  falhar ao instalar o GRUB).

### Como juntar as partes
Baixe todas as partes (`.parte00`, `.parte01`, …) para a mesma pasta e junte-as:

- **Linux / macOS:** `cat CarinaeOS-*-amd64.iso.parte* > CarinaeOS.iso`
- **Windows (PowerShell):** `cmd /c copy /b CarinaeOS-1.7-amd64.iso.parte00+CarinaeOS-1.7-amd64.iso.parte01 CarinaeOS.iso`

Confirme com o `.sha256` e grave numa pen com o Balena Etcher, o Rufus ou `dd`.
