// CarinaeOS — os widgets de cada ecrã (cada um na sua janela) ficam a saber logo quando outro muda
// alguma coisa (por exemplo, um widget que passou de um monitor para o outro).
.pragma library
var quem = [];
function juntar(w) { if (quem.indexOf(w) < 0) quem.push(w); }
function tirar(w) { var i = quem.indexOf(w); if (i >= 0) quem.splice(i, 1); }
function avisar(deQuem) {
    for (var i = 0; i < quem.length; i++)
        if (quem[i] !== deQuem) { try { quem[i].lerJa(); } catch (e) {} }
}
