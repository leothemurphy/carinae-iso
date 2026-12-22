/*
    CarinaeOS — widgets na área de trabalho, por trás das janelas (como no Android). Cada widget é um
    ficheiro em widgets/ (Relogio, Analogico, Calendario, Musica, Pc, Rede, Som, Casa, Notas, Tarefas,
    Temporizador, Contagem, Fotos, Pastas). Botão direito no papel de parede → "Adicionar widget…".
    Arrastam-se para onde se quiser (cada ecrã tem os seus); botão direito num widget: configurar,
    aparência (vidro escuro ou vidro líquido), remover. Guardado em ~/.config/carinaeos/widgets.json (as
    notas em ~/.config/carinaeos/widgets/notas-ID.txt). Igual em X11 e Wayland. Sem widgets não corre nada.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "widgets/aviso.js" as Aviso

Item {
    id: widgets

    property var fundo                       // a janela do papel de parede
    property Item papel: null                // a imagem do papel de parede (para o vidro líquido)
    property string ajudanteCasa: "/usr/local/lib/carinaeos/widgets-casa.py"   // o widget Casa fala com o HA por aqui
    // aparência: "escuro" (vidro escuro, leve) ou "liquido" (vidro líquido, como no macOS Tahoe)
    readonly property bool liquido: conf.aparencia === "liquido" && papel !== null
    function mudarAparencia(a) { const c = copia(); c.aparencia = a; gravar(c); }
    readonly property string ecra: fundo && fundo.ecra ? fundo.ecra.name : ""
    readonly property bool principal: fundo ? fundo.principal : true
    readonly property string ficheiroConf: Sistema.casa + "/.config/carinaeos/widgets.json"
    readonly property string pastaNotas: Sistema.casa + "/.config/carinaeos/widgets"
    property var conf: ({ lista: [] })
    property string confTexto: ""
    property point ultimoClique: Qt.point(width - 380, 90)
    property string ajustarId: ""            // o widget a que se está a mudar o tamanho (puxando o canto)

    // os widgets que há: tipo (= ficheiro widgets/Nome.qml), nome, texto, ícone, largura e altura
    readonly property var tipos: [
        { tipo: "relogio", qml: "Relogio", nome: "Relógio e tempo", texto: "As horas, a data e o tempo lá fora", icone: "preferences-system-time", l: 330, a: 134 },
        { tipo: "analogico", qml: "Analogico", nome: "Relógio de ponteiros", texto: "Um relógio redondo, com segundos", icone: "clock", l: 190, a: 190 },
        { tipo: "calendario", qml: "Calendario", nome: "Calendário", texto: "O mês, com o dia de hoje marcado", icone: "office-calendar", l: 300, a: 270 },
        { tipo: "musica", qml: "Musica", nome: "A tocar agora", texto: "A capa, os botões e o volume do que está a tocar", icone: "multimedia-player", l: 360, a: 150 },
        { tipo: "pc", qml: "Pc", nome: "Estado do PC", texto: "Processador, memória, disco e temperatura", icone: "utilities-system-monitor", l: 290, a: 196 },
        { tipo: "rede", qml: "Rede", nome: "Rede", texto: "Velocidade a descer e a subir, e o IP", icone: "network-wired", l: 290, a: 170 },
        { tipo: "som", qml: "Som", nome: "Som", texto: "O volume e silenciar, à mão", icone: "audio-volume-high", l: 260, a: 110 },
        { tipo: "casa", qml: "Casa", nome: "Casa", texto: "Sensores, luzes, interruptores e cenas do Home Assistant", icone: "go-home", l: 340, a: 160 },
        { tipo: "notas", qml: "Notas", nome: "Notas rápidas", texto: "Um papel para apontar coisas", icone: "accessories-text-editor", l: 270, a: 230 },
        { tipo: "tarefas", qml: "Tarefas", nome: "Tarefas", texto: "Uma lista para ir marcando", icone: "checkbox", l: 280, a: 200 },
        { tipo: "temporizador", qml: "Temporizador", nome: "Temporizador", texto: "Conta o tempo e avisa no fim", icone: "chronometer", l: 330, a: 142 },
        { tipo: "contagem", qml: "Contagem", nome: "Contagem", texto: "Quantos dias faltam para uma data", icone: "view-calendar-day", l: 240, a: 160 },
        { tipo: "fotos", qml: "Fotos", nome: "Fotos", texto: "As suas fotos, a passar", icone: "folder-pictures", l: 320, a: 220 },
        { tipo: "pastas", qml: "Pastas", nome: "Pastas", texto: "Atalhos para as pastas de sempre", icone: "folder", l: 330, a: 200 }
    ]
    function tipoDe(t) { for (const x of tipos) if (x.tipo === t) return x; return tipos[0]; }

    // ---- guardar e ler ------------------------------------------------------------------------------
    function ler() {
        const t = Sistema.lerTexto(ficheiroConf) || "";
        if (t === confTexto) return;
        confTexto = t;
        let c = {};
        try { c = t ? JSON.parse(t) : {}; } catch (e) { c = {}; }
        if (!Array.isArray(c.lista)) c.lista = [];
        conf = c;
    }
    function gravar(c) {
        const t = JSON.stringify(c, null, 1);
        confTexto = t;
        conf = c;
        Sistema.gravarTexto(ficheiroConf, t);
        Aviso.avisar(widgets);
    }
    function copia() { return JSON.parse(JSON.stringify(conf)); }
    function lerJa() { ler(); }
    Component.onCompleted: { ler(); Aviso.juntar(widgets); }
    Component.onDestruction: Aviso.tirar(widgets)
    Timer { interval: 1000; running: true; repeat: true; onTriggered: widgets.ler() }   // o outro ecrã pode ter mudado

    // os ecrãs ligados agora: um widget de um ecrã desligado aparece no principal
    function ecraLigado(n) {
        const ss = Qt.application.screens;
        for (let i = 0; i < ss.length; i++) if (ss[i].name === n) return true;
        return false;
    }
    // cada área de trabalho tem os seus widgets (os de antes, sem área, ficam na primeira)
    readonly property int area: Sistema.area
    readonly property var meus: {
        const r = [];
        for (const w of (conf.lista || []))
            if ((w.area || 0) === area && (w.ecra === ecra || (principal && !ecraLigado(w.ecra)))) r.push(w);
        return r;
    }

    function dentro(x, y, l, a) {
        return Qt.point(Math.round(Math.max(8, Math.min(width - l - 8, x))),
                        Math.round(Math.max(44, Math.min(height - a - 70, y))));
    }
    function adicionar(tipo) {
        const t = tipoDe(tipo);
        const p = dentro(ultimoClique.x - t.l / 2, ultimoClique.y - 20, t.l, t.a);
        const c = copia();
        const id = tipo + "-" + Date.now().toString(36);
        c.lista.push({ id: id, tipo: tipo, ecra: ecra, area: area, x: p.x, y: p.y });
        gravar(c);
        escolha.visible = false;
        return id;
    }
    function remover(id) {
        const c = copia();
        const w = c.lista.find(x => x.id === id);
        c.lista = c.lista.filter(x => x.id !== id);
        gravar(c);
        if (w && w.tipo === "notas") Sistema.correr("rm -f " + aspas(pastaNotas + "/notas-" + id + ".txt"), function () {});
    }
    // largar um widget: se o meio dele ficou noutro monitor, passa para esse monitor
    function ecraPorNome(n) {
        const ss = Qt.application.screens;
        for (let i = 0; i < ss.length; i++) if (ss[i].name === n) return ss[i];
        return null;
    }
    function passarAoLado(id, p, pega, l, a) {
        const eu = ecraPorNome(ecra);
        if (!eu) return false;
        // um pouco para lá da beira onde o rato está
        const gx = eu.virtualX + p.x + (p.x >= width - 12 ? 24 : p.x <= 12 ? -24 : 0);
        const gy = eu.virtualY + p.y + (p.y >= height - 12 ? 24 : p.y <= 12 ? -24 : 0);
        const ss = Qt.application.screens;
        for (let i = 0; i < ss.length; i++) {
            const o = ss[i];
            if (o.name === ecra || gx < o.virtualX || gx >= o.virtualX + o.width || gy < o.virtualY || gy >= o.virtualY + o.height) continue;
            const c = copia();
            const w = c.lista.find(z => z.id === id);
            if (!w) return false;
            w.ecra = o.name;
            w.x = Math.round(Math.max(8, Math.min(o.width - l - 8, gx - o.virtualX - pega.x)));
            w.y = Math.round(Math.max(44, Math.min(o.height - a - 70, gy - o.virtualY - pega.y)));
            Qt.callLater(function () { widgets.gravar(c); });      // (fora do arrasto que ainda está a acontecer)
            return true;
        }
        return false;
    }
    function mover(id, x, y, l, a) {
        const c = copia();
        const w = c.lista.find(z => z.id === id);
        if (!w) return;
        const eu = ecraPorNome(ecra);
        if (eu) {
            let gx = eu.virtualX + x + l / 2, gy = eu.virtualY + y + a / 2;
            // largado mesmo na beira do ecrã (o rato já não "vê" além dela): conta como para lá da beira
            if (gx > eu.virtualX + eu.width - 30) gx += l / 2 + 40;
            else if (gx < eu.virtualX + 30) gx -= l / 2 + 40;
            if (gy > eu.virtualY + eu.height - 30) gy += a / 2 + 40;
            else if (gy < eu.virtualY + 30) gy -= a / 2 + 40;
            const ss = Qt.application.screens;
            for (let i = 0; i < ss.length; i++) {
                const o = ss[i];
                if (o.name === ecra || gx < o.virtualX || gx >= o.virtualX + o.width || gy < o.virtualY || gy >= o.virtualY + o.height) continue;
                w.ecra = o.name;
                w.x = Math.round(Math.max(8, Math.min(o.width - l - 8, gx - o.virtualX - l / 2)));
                w.y = Math.round(Math.max(44, Math.min(o.height - a - 70, gy - o.virtualY - a / 2)));
                gravar(c);
                return;
            }
        }
        const p = dentro(x, y, l, a);
        w.x = p.x; w.y = p.y; w.ecra = ecra;
        gravar(c);
    }
    function aspas(t) { return "'" + String(t).replace(/'/g, "'\\''") + "'"; }

    // mudar as definições de um widget (a cidade, as tarefas, o que mostrar da Casa…) ou as de todos
    function mudar(id, valores) {
        const c = copia();
        const w = c.lista.find(z => z.id === id);
        if (!w) return;
        for (const k in valores) { if (valores[k] === null) delete w[k]; else w[k] = valores[k]; }
        gravar(c);
    }
    function corEmTodos(c) {
        const x = copia();
        for (const w of x.lista) {
            if (c.dados.cor) w.cor = c.dados.cor; else delete w.cor;
            if (c.dados.opac !== undefined) w.opac = c.dados.opac; else delete w.opac;
        }
        gravar(x);
    }
    function mudarGeral(valores) {
        const c = copia();
        for (const k in valores) { if (valores[k] === null) delete c[k]; else c[k] = valores[k]; }
        gravar(c);
    }
    readonly property var dias: ["domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado"]
    readonly property var meses: ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]

    // ---- os widgets deste ecrã: uma lista que se atualiza no sítio (mudar um não refaz os outros) -----
    ListModel { id: modelo }
    onMeusChanged: {
        const ids = meus.map(x => x.id);
        for (let i = modelo.count - 1; i >= 0; i--)
            if (ids.indexOf(modelo.get(i).wid) < 0) modelo.remove(i);
        for (const x of meus) {
            const j = JSON.stringify(x);
            let i = 0;
            while (i < modelo.count && modelo.get(i).wid !== x.id) i++;
            if (i < modelo.count) { if (modelo.get(i).json !== j) modelo.setProperty(i, "json", j); }
            else modelo.append({ wid: x.id, json: j });
        }
    }

    // ---- o que está a tocar (MPRIS), partilhado pelos widgets "A tocar agora" --------------------------
    Loader {
        id: leitoresL
        active: widgets.meus.some(x => x.tipo === "musica")
        sourceComponent: Item {
            readonly property var p: leitores.p
            C.Mpris2Model { id: modeloMpris }
            QtObject {
                id: leitores
                property var lista: []
                readonly property var p: {
                    let melhor = null, nota = -1;
                    for (const c of lista) {
                        if (!c) continue;
                        const st = c.playbackStatus;
                        let n = st === widgets.aTocar ? 100 : st === widgets.emPausa ? 10 : -1;
                        if (n < 0) continue;
                        if (/music player daemon|mpd|tube|youtube|music|pulsar/i.test((c.identity || "") + " " + (c.desktopEntry || ""))) n += 3;
                        if (n > nota) { nota = n; melhor = c; }
                    }
                    return melhor;
                }
            }
            Instantiator {
                model: modeloMpris
                delegate: QtObject {
                    required property var container
                    Component.onCompleted: leitores.lista = leitores.lista.concat([container])
                    Component.onDestruction: { const c = container; leitores.lista = leitores.lista.filter(x => x !== c); }
                }
            }
        }
    }
    readonly property var leitor: leitoresL.item ? leitoresL.item.p : null
    readonly property int aTocar: 2          // PlaybackStatus.Playing (CarinaeOS.Compat, mpris.h)
    readonly property int emPausa: 3         // PlaybackStatus.Paused

    // ---- escolher um widget novo (botão direito no papel de parede → Adicionar widget…) -------------
    function escolher() { escolha.visible = true; }

    // um clique no papel de parede (fora dos widgets) larga o teclado de uma nota ou tarefa
    TapHandler {
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.DragThreshold
        onTapped: (ev) => {
            const c = widgets.childAt(ev.position.x, ev.position.y);
            if (!c || c.wid === undefined) { widgets.forceActiveFocus(); widgets.ajustarId = ""; }
        }
    }
    // lembra onde foi o botão direito (o widget novo aparece aí); não fica com o clique
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onPressed: (m) => { widgets.ultimoClique = Qt.point(m.x, m.y); m.accepted = false; }
    }

    Repeater {
        model: modelo
        // o cartão onde vive cada widget (vidro escuro ou vidro líquido)
        delegate: Rectangle {
            id: cartao
            required property string wid
            required property string json
            readonly property var dados: JSON.parse(json)
            readonly property var tipo: widgets.tipoDe(dados.tipo)
            property bool editando: false
            readonly property var conteudoItem: conteudo.item
            // o tamanho: o que se escolheu (puxando o canto) ou o normal do widget
            property real puxaL: -1
            property real puxaA: -1
            readonly property real alturaAuto: conteudo.item && conteudo.item.altura > 0 ? conteudo.item.altura + 32 : tipo.a
            x: dados.x; y: dados.y
            width: puxaL > 0 ? puxaL : (dados.l || tipo.l)
            height: puxaA > 0 ? puxaA : (dados.a && !editando ? dados.a : alturaAuto)
            Behavior on height { enabled: cartao.puxaA < 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            readonly property bool comVidro: vidroL.status === Loader.Ready
            // a cor e a opacidade escolhidas (no menu); sem escolha: vidro escuro a 46%
            readonly property color cor: dados.cor || "#120f1c"
            readonly property real opac: dados.opac !== undefined ? dados.opac : (comVidro ? 0 : 0.46)
            radius: comVidro ? 28 : 22
            color: comVidro ? "transparent" : Qt.rgba(cor.r, cor.g, cor.b, opac)
            border.width: comVidro ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, sobre.hovered || arrasto.active ? 0.28 : 0.12)
            z: arrasto.active || puxar.pressed ? 10 : 1

            Loader {
                id: vidroL
                anchors.fill: parent
                active: widgets.liquido
                source: active ? Qt.resolvedUrl("VidroLiquido.qml") : ""
                onLoaded: {
                    item.papel = Qt.binding(() => widgets.papel);
                    item.zona = Qt.binding(() => Qt.rect(cartao.x, cartao.y, cartao.width, cartao.height));
                    item.raio = Qt.binding(() => cartao.radius);
                    item.tinta = Qt.binding(() => Qt.rgba(cartao.cor.r, cartao.cor.g, cartao.cor.b, cartao.opac * 0.85));
                }
            }
            HoverHandler { id: sobre }
            DragHandler {
                id: arrasto
                enabled: !cartao.editando && !cartao.ajustar
                acceptedButtons: Qt.LeftButton
                property bool passou: false
                onActiveChanged: {
                    if (active) { passou = false; return; }
                    if (!passou) widgets.mover(cartao.wid, cartao.x, cartao.y, cartao.width, cartao.height);
                }
                // o rato chegou à beira deste ecrã e há outro ecrã do lado: o widget passa já para lá
                onCentroidChanged: {
                    if (!active || passou) return;
                    const p = centroid.scenePosition;
                    if (p.x > 12 && p.x < widgets.width - 12 && p.y > 12 && p.y < widgets.height - 12) return;
                    const pega = Qt.point(p.x - cartao.x, p.y - cartao.y);     // onde o widget está agarrado
                    if (widgets.passarAoLado(cartao.wid, p, pega, cartao.width, cartao.height)) passou = true;
                }
            }
            MouseArea {
                id: rato
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: (ev) => menu.abrir(cartao, rato.mapToItem(widgets, ev.x, ev.y))
            }
            Loader {
                id: conteudo
                anchors.fill: parent
                anchors.margins: 16
                clip: !!cartao.dados.a
                Component.onCompleted: setSource(Qt.resolvedUrl("widgets/" + cartao.tipo.qml + ".qml"), { w: widgets, cartao: cartao })
            }
            // ajustar o tamanho (escolhido no menu do botão direito): contorno, o canto para puxar e "Pronto"
            readonly property bool ajustar: widgets.ajustarId === wid
            Rectangle {
                visible: cartao.ajustar
                anchors.fill: parent; anchors.margins: -3
                radius: cartao.radius + 3
                color: "transparent"
                border.width: 2; border.color: "#9f86ff"
                z: 5
            }
            Rectangle {
                visible: cartao.ajustar
                anchors.horizontalCenter: parent.horizontalCenter; anchors.top: parent.bottom; anchors.topMargin: 8
                width: tPronto.implicitWidth + 26; height: 28; radius: 14; z: 5
                color: rPronto.containsMouse ? "#9a7bff" : "#7c4dff"
                Text { id: tPronto; anchors.centerIn: parent; text: "Pronto"; color: "white"; font.pixelSize: 12; font.weight: Font.DemiBold }
                MouseArea { id: rPronto; anchors.fill: parent; hoverEnabled: true; onClicked: widgets.ajustarId = "" }
            }
            // o canto para mudar o tamanho
            Item {
                id: canto
                width: 26; height: 26
                anchors.right: parent.right; anchors.bottom: parent.bottom
                z: 5
                visible: cartao.ajustar
                Canvas {
                    anchors.fill: parent; anchors.margins: 7
                    onPaint: {
                        const c = getContext("2d"); c.reset();
                        c.strokeStyle = "rgba(255,255,255,0.95)"; c.lineWidth = 2.2; c.lineCap = "round";
                        for (const k of [10, 5]) { c.beginPath(); c.moveTo(width, height - k); c.lineTo(width - k, height); c.stroke(); }
                    }
                }
                MouseArea {
                    id: puxar
                    anchors.fill: parent
                    cursorShape: Qt.SizeFDiagCursor
                    preventStealing: true
                    property point inicio
                    property size antes
                    onPressed: (m) => { inicio = mapToItem(widgets, m.x, m.y); antes = Qt.size(cartao.width, cartao.height); }
                    onPositionChanged: (m) => {
                        if (!pressed) return;
                        const p = mapToItem(widgets, m.x, m.y);
                        cartao.puxaL = Math.max(cartao.tipo.minL || 160, Math.min(widgets.width - cartao.x - 8, antes.width + p.x - inicio.x));
                        cartao.puxaA = Math.max(cartao.tipo.minA || 90, Math.min(widgets.height - cartao.y - 8, antes.height + p.y - inicio.y));
                    }
                    onReleased: {
                        if (cartao.puxaL > 0) widgets.mudar(cartao.wid, { l: Math.round(cartao.puxaL), a: Math.round(cartao.puxaA) });
                        cartao.puxaL = -1; cartao.puxaA = -1;
                    }
                }
            }
        }
    }

    // ---- o menu de um widget (botão direito ou o botão ⋯) -------------------------------------------
    Item {
        id: menu
        anchors.fill: parent
        z: 40
        visible: cartao !== null
        property var cartao: null
        property point onde
        readonly property var item: cartao ? cartao.conteudoItem : null
        readonly property var d: cartao ? cartao.dados : ({})
        readonly property var t: cartao ? cartao.tipo : ({})
        function abrir(c, p) { onde = p; cartao = c; }
        function fechar() { cartao = null; }
        function fazer(f) { const c = cartao; fechar(); f(c); }
        // o tamanho normal de cada widget, maior ou mais pequeno
        function tamanho(c, f) {
            if (f === 0) { widgets.mudar(c.wid, { l: null, a: null }); return; }
            widgets.mudar(c.wid, { l: Math.round(c.tipo.l * f), a: c.conteudoItem && c.conteudoItem.altura > 0 ? null : Math.round(c.tipo.a * f) });
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: menu.fechar() }
        Rectangle {
            id: caixaMenu
            width: 290
            height: colMenu.implicitHeight + 20
            x: Math.max(8, Math.min(widgets.width - width - 8, menu.onde.x))
            y: Math.max(40, Math.min(widgets.height - height - 70, menu.onde.y))
            radius: 20
            color: Qt.rgba(0.11, 0.10, 0.17, 0.96)
            border.color: Qt.rgba(1, 1, 1, 0.16)
            transformOrigin: Item.TopLeft
            scale: menu.visible ? 1 : 0.92
            opacity: menu.visible ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
            MouseArea { anchors.fill: parent }        // não fecha ao clicar dentro
            Column {
                id: colMenu
                x: 10; y: 10; width: parent.width - 20
                spacing: 4
                // cabeça: o widget
                Item {
                    width: parent.width; height: 46
                    Rectangle {
                        id: icMenu
                        width: 36; height: 36; radius: 11; anchors.verticalCenter: parent.verticalCenter; x: 4
                        gradient: Gradient { GradientStop { position: 0; color: "#9a7bff" } GradientStop { position: 1; color: "#6a3df0" } }
                        C.Icon { anchors.centerIn: parent; width: 22; height: 22; source: menu.t.icone || ""; color: "white"; fallback: "applications-other" }
                    }
                    Column {
                        anchors.left: icMenu.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        Text { text: menu.t.nome || ""; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { text: menu.t.texto || ""; color: "white"; opacity: 0.6; font.pixelSize: 11; width: 220; elide: Text.ElideRight }
                    }
                }
                Separador {}
                Opcao {
                    visible: !!(menu.item && menu.item.textoConfigurar)
                    icone: "document-edit"; texto: menu.item && menu.item.textoConfigurar ? menu.item.textoConfigurar : ""
                    onFeito: menu.fazer(c => c.conteudoItem.configurar())
                }
                // tamanho
                Text { text: "Tamanho"; color: "white"; opacity: 0.55; font.pixelSize: 11; leftPadding: 8; topPadding: 4 }
                Row {
                    x: 6; spacing: 6
                    Repeater {
                        model: [{ t: "Pequeno", f: 0.8 }, { t: "Normal", f: 0 }, { t: "Grande", f: 1.3 }]
                        delegate: Pilula {
                            required property var modelData
                            texto: modelData.t
                            ativo: modelData.f === 0 ? !menu.d.l : Math.abs((menu.d.l || 0) - Math.round((menu.t.l || 0) * modelData.f)) <= 1
                            onFeito: menu.fazer(c => menu.tamanho(c, modelData.f))
                        }
                    }
                }
                Row {
                    x: 6
                    Pilula { texto: "Ajustar à mão…"; onFeito: menu.fazer(c => widgets.ajustarId = c.wid) }
                }
                // cor e opacidade (deste widget; "em todos" copia para os outros)
                Text { text: "Cor e opacidade"; color: "white"; opacity: 0.55; font.pixelSize: 11; leftPadding: 8; topPadding: 6 }
                Row {
                    x: 8; spacing: 7
                    Repeater {
                        model: ["#120f1c", "#2b2b31", "#4b2aa0", "#1d4e89", "#16706f", "#1f6b3a", "#a3561c", "#a12a5e"]
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool escolhida: String(menu.cartao ? menu.cartao.cor : "").toLowerCase() === Qt.color(modelData).toString().toLowerCase()
                            width: 24; height: 24; radius: 12
                            color: modelData
                            border.width: escolhida ? 2.5 : 1
                            border.color: escolhida ? "white" : Qt.rgba(1, 1, 1, 0.35)
                            scale: rcor.containsMouse ? 1.12 : 1
                            Behavior on scale { NumberAnimation { duration: 100 } }
                            MouseArea { id: rcor; anchors.fill: parent; hoverEnabled: true
                                        onClicked: widgets.mudar(menu.cartao.wid, { cor: modelData, opac: menu.cartao.dados.opac !== undefined ? menu.cartao.dados.opac : 0.46 }) }
                        }
                    }
                }
                Item {
                    width: parent.width; height: 30
                    Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "Opacidade"; color: "white"; font.pixelSize: 12; opacity: 0.85 }
                    Item {
                        id: trilhoOp
                        x: 80; width: parent.width - 80 - 52; height: parent.height
                        readonly property real v: menu.cartao ? menu.cartao.opac : 0.46
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.08) }
                                GradientStop { position: 1; color: menu.cartao ? Qt.rgba(menu.cartao.cor.r, menu.cartao.cor.g, menu.cartao.cor.b, 1) : "#120f1c" } }
                            border.color: Qt.rgba(1, 1, 1, 0.2)
                        }
                        Rectangle { x: trilhoOp.width * trilhoOp.v - 8; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: "white" }
                        MouseArea {
                            anchors.fill: parent
                            preventStealing: true
                            function por(x) { if (menu.cartao) widgets.mudar(menu.cartao.wid, { opac: Math.round(Math.max(0, Math.min(1, x / width)) * 100) / 100,
                                                                                               cor: menu.cartao.dados.cor || "#120f1c" }); }
                            onPressed: (m) => por(m.x)
                            onPositionChanged: (m) => { if (pressed) por(m.x); }
                        }
                    }
                    Text { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                           text: Math.round(trilhoOp.v * 100) + "%"; color: "white"; font.pixelSize: 12 }
                }
                Row {
                    x: 6; spacing: 6
                    Pilula { texto: "Usar em todos"; onFeito: widgets.corEmTodos(menu.cartao) }
                    Pilula { texto: "Repor"; onFeito: widgets.mudar(menu.cartao.wid, { cor: null, opac: null }) }
                }
                // aparência (de todos)
                Text { visible: widgets.papel !== null; text: "Aparência (de todos os widgets)"; color: "white"; opacity: 0.55; font.pixelSize: 11; leftPadding: 8; topPadding: 6 }
                Row {
                    x: 6; spacing: 6
                    visible: widgets.papel !== null
                    Pilula { texto: "Vidro escuro"; ativo: widgets.conf.aparencia !== "liquido"; onFeito: widgets.mudarAparencia("escuro") }
                    Pilula { texto: "Vidro líquido"; ativo: widgets.conf.aparencia === "liquido"; onFeito: widgets.mudarAparencia("liquido") }
                }
                Separador {}
                Opcao { icone: "list-add"; texto: "Adicionar outro widget…"; onFeito: menu.fazer(c => widgets.escolher()) }
                Opcao { icone: "edit-delete"; texto: "Remover este widget"; perigo: true; onFeito: menu.fazer(c => widgets.remover(c.wid)) }
            }
        }
    }
    component Separador: Rectangle { width: parent ? parent.width : 0; height: 1; color: Qt.rgba(1, 1, 1, 0.10) }
    component Opcao: Rectangle {
        id: op
        property string icone
        property string texto
        property bool perigo: false
        signal feito()
        width: parent ? parent.width : 0; height: 36; radius: 10
        color: ro.containsMouse ? (perigo ? Qt.rgba(1, 0.33, 0.33, 0.28) : Qt.rgba(0.49, 0.30, 1, 0.38)) : "transparent"
        C.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; source: op.icone; color: op.perigo ? "#ff8a80" : "white" }
        Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: op.texto; color: op.perigo ? "#ffb4ab" : "white"; font.pixelSize: 13 }
        MouseArea { id: ro; anchors.fill: parent; hoverEnabled: true; onClicked: op.feito() }
    }
    component Pilula: Rectangle {
        id: pi
        property string texto
        property bool ativo: false
        signal feito()
        width: rp.implicitWidth + 24; height: 28; radius: 14
        color: ativo ? "#7c4dff" : rpm.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07)
        border.color: ativo ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.12)
        Text { id: rp; anchors.centerIn: parent; text: pi.texto; color: "white"; font.pixelSize: 12 }
        MouseArea { id: rpm; anchors.fill: parent; hoverEnabled: true; onClicked: pi.feito() }
    }

    // ---- a janela de escolher (Adicionar widget…) ----------------------------------------------------
    Item {
        id: escolha
        visible: false
        anchors.fill: parent
        z: 50
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: escolha.visible = false }
        Rectangle {
            id: painel
            width: Math.min(widgets.width - 24, 760)
            height: Math.min(widgets.height - 130, 600)
            x: Math.max(12, Math.min(widgets.width - width - 12, widgets.ultimoClique.x - width / 2))
            y: Math.max(48, Math.min(widgets.height - height - 80, widgets.ultimoClique.y - 40))
            radius: 24
            color: Qt.rgba(0.10, 0.09, 0.15, 0.94)
            border.color: Qt.rgba(1, 1, 1, 0.18)
            MouseArea { anchors.fill: parent }       // não fecha ao clicar dentro
            Text { x: 22; y: 18; text: "Adicionar um widget"; color: "white"; font.pixelSize: 18; font.weight: Font.DemiBold }
            Text { x: 22; y: 44; text: "Ficam no papel de parede desta área de trabalho, por trás das janelas. Arraste-os para onde quiser."; color: "white"; font.pixelSize: 12; opacity: 0.7 }
            Flickable {
                id: lista
                x: 16; y: 74
                width: parent.width - 32; height: parent.height - 74 - 62
                contentHeight: grelha.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Grid {
                    id: grelha
                    columns: Math.max(1, Math.floor((lista.width + 10) / 240))
                    spacing: 10
                    Repeater {
                        model: widgets.tipos
                        delegate: Rectangle {
                            required property var modelData
                            width: (lista.width - (grelha.columns - 1) * 10) / grelha.columns; height: 92; radius: 16
                            color: opcao.containsMouse ? Qt.rgba(0.49, 0.30, 1, 0.45) : Qt.rgba(1, 1, 1, 0.07)
                            border.color: opcao.containsMouse ? Qt.rgba(1, 1, 1, 0.5) : Qt.rgba(1, 1, 1, 0.10)
                            C.Icon { x: 14; y: 14; width: 38; height: 38; source: modelData.icone; fallback: "applications-other" }
                            Text { x: 62; y: 14; width: parent.width - 74; text: modelData.nome; color: "white"; elide: Text.ElideRight; font.pixelSize: 15; font.weight: Font.DemiBold }
                            Text { x: 62; y: 36; width: parent.width - 74; text: modelData.texto; color: "white"; opacity: 0.75; font.pixelSize: 12
                                   wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
                            MouseArea { id: opcao; anchors.fill: parent; hoverEnabled: true; onClicked: widgets.adicionar(modelData.tipo) }
                        }
                    }
                }
            }
            // a aparência de todos os widgets
            Row {
                x: 22; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                spacing: 10
                visible: widgets.papel !== null
                Text { text: "Aparência:"; color: "white"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter; opacity: 0.85 }
                Repeater {
                    model: [{ a: "escuro", t: "Vidro escuro" }, { a: "liquido", t: "Vidro líquido" }]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool ativo: (widgets.conf.aparencia || "escuro") === modelData.a
                        width: rotulo.implicitWidth + 28; height: 32; radius: 16
                        color: ativo ? "#7c4dff" : pilula.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07)
                        border.color: ativo ? Qt.rgba(1, 1, 1, 0.6) : Qt.rgba(1, 1, 1, 0.14)
                        Text { id: rotulo; anchors.centerIn: parent; text: modelData.t; color: "white"; font.pixelSize: 13 }
                        MouseArea { id: pilula; anchors.fill: parent; hoverEnabled: true; onClicked: widgets.mudarAparencia(modelData.a) }
                    }
                }
            }
        }
    }
}
