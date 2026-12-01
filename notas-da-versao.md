## CarinaeOS 1.4

A ISO feita a partir do sistema atual: o mesmo visual (lótus, papéis Lago/Aurora Boreal, modo claro e escuro),
as mesmas apps e as mesmas sessões (X11 e Wayland) que estão no PC de referência.

### Novidades
- Os mesmos pacotes do PC, nem mais nem menos (sem os programas do KDE que entravam como "recomendados").
- A sessão ao vivo entra sozinha, sem senha; o instalador também não pede senha.
- Na área de trabalho da sessão ao vivo: **Instalar o CarinaeOS** e **Restaurar uma cópia** (volta a pôr o
  computador como estava numa cópia `.carinae` guardada nas Atualizações).
- Máquinas virtuais: o Wayland desenha por software e o X11 sem zonas pretas.
- O Documentos é a janela de Abrir/Salvar dos outros programas, atualiza a pasta sozinho e seleciona arrastando o rato.
- Pastas no modelo do Ubuntu (Yaru), em cinza-escuro com o roxo do lótus.
- Etiquetas no Documentos: 5 padrão, criar mais, mudar o nome e a cor, apagar as criadas.
- Janelas: botões sempre à esquerda, maximizar no monitor certo, menus do botão direito que abrem para cima,
  arrastar e largar ficheiros no Wayland.
- Testada a arrancar numa máquina virtual antes de ser publicada (ver `arranque.txt`).

### Como juntar as partes
Baixe todas as partes (`.parte00`, `.parte01`, …) para a mesma pasta e junte-as:

- **Linux / macOS:** `cat CarinaeOS-*-amd64.iso.parte* > CarinaeOS.iso`
- **Windows (PowerShell):** `cmd /c copy /b CarinaeOS-1.4-amd64.iso.parte00+CarinaeOS-1.4-amd64.iso.parte01 CarinaeOS.iso`

Confirme com o `.sha256` e grave numa pen com o Balena Etcher, o Rufus ou `dd`.
