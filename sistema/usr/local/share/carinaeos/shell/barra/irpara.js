.pragma library
// CarinaeOS — clicar num aviso leva ao que avisou: o app recebe o clique (a ação "default") e a janela dele vem
// para a frente; se o app não tiver essa ação, ou não vier sozinho, trazemos nós a janela dele (ou abrimos o app).
// Serve aos avisos do canto (Avisos.qml) e aos guardados na central da barra (Central.qml), no X11 e no Wayland.

// os nomes por que o app pode ser conhecido: o ícone (quase sempre o nome do .desktop) e o nome do app
function nomes(n) {
    const l = [];
    for (const x of [n.icone, n.app]) {
        const s = String(x || "");
        if (s.indexOf("/") >= 0 || s.indexOf(":") >= 0) continue;          // caminhos e imagens não são nomes
        const t = s.replace(/[^A-Za-z0-9._ -]/g, "").trim().replace(/\s+/g, "-");
        if (t.length >= 2 && t !== "dialog-information" && l.indexOf(t) < 0) l.push(t);
    }
    return l;
}

function mesmoApp(info, ns) {
    const a = String(info.icone || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    const b = String(info.nomeApp || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    for (const x of ns) {
        const c = x.toLowerCase().replace(/[^a-z0-9]/g, "");
        if (c.length >= 3 && (c === a || c === b || (a.length >= 4 && (a.indexOf(c) >= 0 || c.indexOf(a) >= 0)))) return true;
    }
    return false;
}

// a janela do app vem para a frente (se não houver nenhuma e o app não respondeu ao clique, abre-se o app)
function trazer(sis, ns, wayland, abrirSeNaoHouver) {
    if (!ns.length) return;
    if (wayland) {
        sis.correr("sleep 0.7; gravidade-wl --enviar focar-app " + ns.join(" "), function (saida, codigo) {
            if (codigo !== 0 && abrirSeNaoHouver) sis.abrirAplicativo(ns[0]);
        });
        return;
    }
    sis.correr("sleep 0.7", function () {
        const js = sis.janelasAbertas();
        if (js.length && mesmoApp(js[0], ns)) return;                  // o app já veio sozinho
        for (let i = 0; i < js.length; ++i)
            if (mesmoApp(js[i], ns)) { sis.ativarJanela(js[i].id); return; }
        if (abrirSeNaoHouver) sis.abrirAplicativo(ns[0]);
    });
}

// n: o aviso; notif: o Notificacoes (null nos guardados, que já não têm ações)
function irPara(n, sis, notif, wayland) {
    const ns = nomes(n);
    if (notif && n.temPadrao) {
        // no Wayland o app só pode vir para a frente logo a seguir a este clique: a Gravidade fica a saber primeiro
        if (wayland) sis.correr("gravidade-wl --enviar permitir-ativar", function () { notif.acao(n.id, "default"); });
        else notif.acao(n.id, "default");
        trazer(sis, ns, wayland, false);
    } else {
        if (notif) notif.fechar(n.id);
        trazer(sis, ns, wayland, true);
    }
}
