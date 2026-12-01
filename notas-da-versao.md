## CarinaeOS 1.2

A ISO feita a partir do sistema atual: o mesmo visual (lótus, papéis Lago/Aurora Boreal, modo claro e escuro),
as mesmas apps e as mesmas sessões (X11 e Wayland) que estão no PC de referência.

### Como juntar as partes
Baixe todas as partes (`.parte00`, `.parte01`, …) para a mesma pasta e junte-as:

- **Linux / macOS:** `cat CarinaeOS-*-amd64.iso.parte* > CarinaeOS.iso`
- **Windows (PowerShell):** `cmd /c copy /b CarinaeOS-1.2-amd64.iso.parte00+CarinaeOS-1.2-amd64.iso.parte01 CarinaeOS.iso`

Confirme com o `.sha256` e grave numa pen com o Balena Etcher, o Rufus ou `dd`.
