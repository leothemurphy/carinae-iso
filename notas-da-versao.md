## CarinaeOS 1.6

A ISO feita a partir do sistema atual (22/12/2026), com as apps do CarinaeOS todas lá dentro.

### Novidades
- **As apps próprias já vêm instaladas** e recebem as versões novas pelas Atualizações:
  **Carinae Planilha 0.9.32** (folhas de cálculo; abre e grava .xlsx do Excel), **Carinae Dossiê 0.13**
  (texto; abre e grava .docx do Word) e o navegador **Avanti 1.0**.
- **Terminal Carinae com dispositivos SSH** (como o Termius): cada separador novo pergunta onde ligar
  (por omissão, este computador); as senhas ficam num cofre cifrado e cada dispositivo pode passar a entrar
  com chave.
- **Armazenamento**: o que ocupa espaço em cada disco e o que se pode limpar.
- **Documentos**: pastas da rede, quanto ocupa cada pasta e cada disco, passar ficheiros entre os dois
  painéis, aspeto novo.
- **Área de trabalho (Wayland)**: widgets (relógio, calendário, notas, música, temporizador, …), menu do
  papel de parede novo, efeito de vidro; barra, dock e lançador também por cima de janelas em ecrã inteiro.
- **Supernova**, limpeza automática da pasta temporária (a memória já não enche) e muitas correções
  (som, Documentos, barra, firewall, arranque).
- Pastas do CarinaeOS (cinza e roxo) por omissão; as azuis continuam em Configurações › Aparência › Pastas.

### Como juntar as partes
Baixe todas as partes (`.parte00`, `.parte01`, …) para a mesma pasta e junte-as:

- **Linux / macOS:** `cat CarinaeOS-*-amd64.iso.parte* > CarinaeOS.iso`
- **Windows (PowerShell):** `cmd /c copy /b CarinaeOS-1.6-amd64.iso.parte00+CarinaeOS-1.6-amd64.iso.parte01 CarinaeOS.iso`

Confirme com o `.sha256` e grave numa pen com o Balena Etcher, o Rufus ou `dd`.
