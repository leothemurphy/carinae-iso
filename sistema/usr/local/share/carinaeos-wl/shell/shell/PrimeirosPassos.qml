/*
    CarinaeOS — os primeiros passos: depois das boas-vindas, o ecrã escurece e destaca cada parte do CarinaeOS
    (o lótus da Dock, a beira direita, Ctrl+Espaço, as áreas de trabalho — e criar a primeira —, a barra de cima,
    o botão direito no papel de parede) e acaba com um resumo das apps. Uma vez por pessoa:
        ~/.config/carinaeos/primeiros-passos-vistos   (apagar = ver outra vez, ao fim de uns segundos)
    Não aparece na sessão ao vivo da ISO. Duas janelas: o véu (escuro, com o buraco; não apanha cliques, para se
    poder experimentar o que está destacado) e o balão (o texto e os botões), por cima.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "areas.js" as Areas

QtObject {
    id: pp

    property var dock: null          // a JanelaDock
    property var barra: null         // a BarraLotus
    readonly property var monitor: Qt.application.screens[Sistema.indicePrincipal]
    readonly property string marca: Sistema.casa + "/.config/carinaeos/primeiros-passos-vistos"
    readonly property string aurora: Sistema.isPlatformWayland ? "aurora-wl" : "aurora"

    property bool ativo: false
    property int passo: 0
    property int areasAoComecar: 0
    property rect alvo: Qt.rect(0, 0, 0, 0)      // o que está destacado, nas coordenadas do ecrã principal

    // ---- os passos -----------------------------------------------------------------------------------------------
    //   alvo: objectName da peça (pp-…), "borda" (a beira direita) ou "" (nada destacado: o balão ao centro)
    //   onde: onde fica o balão em relação ao destaque (cima, baixo, esquerda)
    //   espera: "area" = só segue quando a pessoa criar uma área de trabalho
    readonly property var passos: [
        { titulo: "Primeiros passos", alvo: "",
          texto: "Em um minuto mostramos o essencial do CarinaeOS. Pode experimentar cada coisa enquanto lê, ou saltar quando quiser." },
        { titulo: "O lançador", alvo: "pp-lotus", onde: "cima",
          texto: "O lótus da Dock abre o lançador com todos os aplicativos, por categorias. Experimente: clique no lótus." },
        { titulo: "A beira direita", alvo: "borda", onde: "esquerda",
          texto: "Encoste o rato ao lado direito do ecrã: o lançador também abre. Experimente agora." },
        { titulo: "Ctrl + Espaço", alvo: "", teclas: ["Ctrl", "Espaço"],
          texto: "Abre o Comando: procura aplicativos, ficheiros e definições, faz contas e guarda o que copiou. Experimente: carregue em Ctrl + Espaço." },
        { titulo: "As áreas de trabalho", alvo: "pp-areas", onde: "baixo",
          texto: "São ambientes separados: cada um tem o seu papel de parede, a sua Dock e as suas apps — por exemplo um para o trabalho, outro para o lazer. Clique num número para mudar (ou Windows + ↑ / ↓)." },
        { titulo: "Crie a sua primeira área", alvo: "pp-area-nova", onde: "baixo", espera: "area",
          texto: "Clique no + para criar uma área de trabalho nova. Depois dê-lhe um nome e escolha o papel de parede." },
        { titulo: "Muito bem!", alvo: "pp-areas", onde: "baixo",
          texto: "A sua área nova já está aí. Na janela que abriu escolhe o nome, o papel de parede e as apps da Dock. Para voltar, clique no 1." },
        { titulo: "A data e a agenda", alvo: "pp-data", onde: "baixo",
          texto: "Clique na data para ver o calendário e os seus eventos." },
        { titulo: "O estado do computador", alvo: "pp-monitor", onde: "baixo",
          texto: "Processador, memória e temperatura, sempre à vista. Um clique abre o Monitor." },
        { titulo: "Rede, som e ajustes", alvo: "pp-rede", onde: "baixo",
          texto: "Wi-Fi, Bluetooth, som e brilho num só sítio. A roda do rato aqui muda o volume." },
        { titulo: "Desligar", alvo: "pp-desligar", onde: "baixo",
          texto: "Bloquear, terminar a sessão, suspender, reiniciar e desligar." },
        { titulo: "O botão direito", alvo: "", rato: true,
          texto: "Clique com o botão direito no papel de parede: muda o papel de parede, junta widgets à área de trabalho e cria áreas novas." },
        { titulo: "As suas apps", alvo: "", apps: true,
          texto: "Tudo isto vem com o CarinaeOS. Clique numa para a abrir." }
    ]
    readonly property var p: passos[Math.max(0, Math.min(passo, passos.length - 1))]

    readonly property var apps: [
        { nome: "Documentos", icone: "carinaeos-arquivos", cmd: "carinaeos-arquivos", texto: "Ficheiros, discos e rede" },
        { nome: "Configurações", icone: "carinaeos-configuracoes", cmd: "carinaeos-configuracoes", texto: "Tudo o que se ajusta" },
        { nome: "Central", icone: "carinaeos-central", cmd: "carinaeos-central", texto: "Todas as ferramentas" },
        { nome: "Terminal", icone: "carinaeos-terminal", cmd: "carinaeos-terminal", texto: "Comandos e SSH" },
        { nome: "Fotos", icone: "carinaeos-fotos", cmd: "carinaeos-fotos", texto: "As suas imagens" },
        { nome: "Música", icone: "carinaeos-musica", cmd: "carinaeos-musica", texto: "A sua biblioteca" },
        { nome: "Pulsar", icone: "carinaeos-pulsar", cmd: "carinaeos-pulsar", texto: "Música, rádios e vídeos" },
        { nome: "Tube", icone: "carinaeos-tube", cmd: "carinaeos-tube", texto: "YouTube sem anúncios" },
        { nome: "Calendário", icone: "carinaeos-calendario", cmd: "carinaeos-calendario", texto: "Eventos e lembretes" },
        { nome: "Calculadora", icone: "carinaeos-calculadora", cmd: "carinaeos-calculadora", texto: "Contas e ciência" },
        { nome: "Notas", icone: "carinaeos-notas", cmd: "carinaeos-notas", texto: "Texto simples" },
        { nome: "PDF", icone: "carinaeos-pdf", cmd: "carinaeos-pdf", texto: "Ler e imprimir" },
        { nome: "Captura", icone: "carinaeos-captura", cmd: "carinaeos-captura", texto: "Fotografar e gravar o ecrã" },
        { nome: "Monitor", icone: "carinaeos-monitor", cmd: "carinaeos-monitor", texto: "Processos e desempenho" },
        { nome: "Armazenamento", icone: "carinaeos-armazenamento", cmd: "carinaeos-armazenamento", texto: "Espaço e limpeza" },
        { nome: "Atualizações", icone: "carinaeos-atualizacoes", cmd: "carinaeos-atualizacoes", texto: "Com ponto de restauro" },
        { nome: "Órbita", icone: "carinaeos-orbita", cmd: "carinaeos-orbita", texto: "Instalar mais programas" },
        { nome: "Escudo", icone: "carinaeos-escudo", cmd: "carinaeos-escudo", texto: "Sem anúncios nem rastreio" },
        { nome: "Compactador", icone: "carinaeos-compactador", cmd: "carinaeos-compactador", texto: "ZIP, RAR, 7Z" },
        { nome: "Planilha", icone: "carinae-planilha", cmd: "carinae-planilha", texto: "Folhas de cálculo" },
        { nome: "Dossiê", icone: "carinae-dossie", cmd: "carinae-dossie", texto: "Documentos e processos" },
        { nome: "Avanti", icone: "avanti", cmd: "avanti", texto: "O navegador" },
        { nome: "Emojis", icone: "carinaeos-emojis", cmd: "carinaeos-emojis", texto: "Super + ." },
        { nome: "Manual", icone: "carinaeos-manual", cmd: "carinaeos-manual", texto: "Tudo explicado" }
    ]

    // ---- quando aparece ------------------------------------------------------------------------------------------
    // depois das boas-vindas (boas-vindas-vista), uma vez, e nunca na sessão ao vivo (boot=live)
    property var vigia: Timer {
        interval: 5000; running: !pp.ativo; repeat: true; triggeredOnStart: false
        onTriggered: {
            const c = Sistema.casa + "/.config/carinaeos/";
            Sistema.correr("test -e '" + c + "boas-vindas-vista' && test ! -e '" + pp.marca + "' && ! grep -qw boot=live /proc/cmdline && echo sim",
                           function (saida) { if (String(saida).trim() === "sim" && !pp.ativo) pp.comecar(); });
        }
    }

    function comecar() {
        passo = 0;
        areasAoComecar = Sistema.numAreas;
        ativo = true;
        atualizar();
    }
    function terminar() {
        ativo = false;
        Sistema.gravarTexto(marca, "vistos\n");
    }
    function seguinte() {
        if (passo >= passos.length - 1) { terminar(); return; }
        passo += 1;
        // «Crie a sua primeira área»: se já não se pode criar (máximo de áreas), salta
        if (p.espera === "area" && Sistema.numAreas >= Areas.MAX) passo += 2;
        atualizar();
    }
    function anterior() { if (passo > 0) { passo -= 1; if (p.espera === "area") passo -= 1; atualizar(); } }

    // a peça com aquele objectName, dentro de uma janela da Aurora
    function procurar(item, nome) {
        if (!item) return null;
        if (item.objectName === nome && item.visible) return item;
        const filhos = item.children || [];
        for (let i = 0; i < filhos.length; i++) {
            const r = procurar(filhos[i], nome);
            if (r) return r;
        }
        return null;
    }
    function atualizar() {
        const m = pp.monitor;
        const mx = m ? m.virtualX : 0, my = m ? m.virtualY : 0;
        const a = p.alvo;
        if (a === "borda") {
            alvo = Qt.rect((m ? m.width : 1920) - 34, 60, 34, (m ? m.height : 1080) - 160);
            return;
        }
        if (!a) { alvo = Qt.rect(0, 0, 0, 0); return; }
        for (const j of [pp.dock, pp.barra]) {
            if (!j || !j.contentItem) continue;
            const it = procurar(j.contentItem, a);
            if (!it) continue;
            const q = it.mapToItem(null, 0, 0);
            const folga = 6;
            alvo = Qt.rect(j.x - mx + q.x - folga, j.y - my + q.y - folga, it.width + 2 * folga, it.height + 2 * folga);
            return;
        }
        alvo = Qt.rect(0, 0, 0, 0);     // a peça não está à vista (barra desligada, Dock escondida): balão ao centro
    }
    // a Dock e a barra mexem-se (ícones a crescer, áreas novas): o destaque acompanha
    property var seguir: Timer { interval: 400; running: pp.ativo; repeat: true; onTriggered: pp.atualizar() }

    // «Crie a sua primeira área»: segue sozinho quando aparece uma área nova
    property var esperaArea: Connections {
        target: Sistema
        function onAreasChanged() {
            if (pp.ativo && pp.p.espera === "area" && Sistema.numAreas > pp.areasAoComecar) esperaAreaTimer.restart();
        }
    }
    property var esperaAreaTimer: Timer { id: esperaAreaTimer; interval: 1600; onTriggered: { pp.passo += 1; pp.atualizar(); } }

    // ---- o véu: escurece tudo menos o destaque (não apanha cliques) ----------------------------------------------------
    property var veu: Window {
        id: veu
        screen: pp.monitor
        x: pp.monitor ? pp.monitor.virtualX : 0
        y: pp.monitor ? pp.monitor.virtualY : 0
        width: pp.monitor ? pp.monitor.width : 1920
        height: pp.monitor ? pp.monitor.height : 1080
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        title: "CarinaeOS Primeiros passos (véu)"
        visible: pp.ativo
        onVisibleChanged: if (visible) balao.visible = true
        readonly property bool comBuraco: pp.alvo.width > 0
        Canvas {
            id: escuro
            anchors.fill: parent
            property rect r: pp.alvo
            property real raio: Math.min(16, r.height / 2)
            onRChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                g.fillStyle = Qt.rgba(0.05, 0.02, 0.08, pp.p.apps ? 0.78 : 0.62);
                g.beginPath();
                g.rect(0, 0, width, height);
                if (veu.comBuraco) {     // o buraco (redondo nos cantos): a regra "evenodd" deixa-o por pintar
                    const x = r.x, y = r.y, w = r.width, h = r.height, k = raio;
                    g.moveTo(x + k, y);
                    g.arcTo(x + w, y, x + w, y + h, k);
                    g.arcTo(x + w, y + h, x, y + h, k);
                    g.arcTo(x, y + h, x, y, k);
                    g.arcTo(x, y, x + w, y, k);
                    g.closePath();
                }
                g.fillRule = Qt.OddEvenFill;
                g.fill();
            }
            Connections { target: pp; function onPassoChanged() { escuro.requestPaint() } }
        }
        // o anel à volta do destaque, a pulsar
        Rectangle {
            visible: veu.comBuraco
            x: pp.alvo.x - 3; y: pp.alvo.y - 3
            width: pp.alvo.width + 6; height: pp.alvo.height + 6
            radius: Math.min(18, height / 2)
            color: "transparent"
            border.width: 3; border.color: "#b9a0ff"
            Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            SequentialAnimation on opacity {
                running: veu.visible; loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.35; duration: 900; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 0.35; to: 1; duration: 900; easing.type: Easing.InOutQuad }
            }
        }
        // na beira direita: uma seta a apontar para lá
        Text {
            visible: pp.p.alvo === "borda"
            x: pp.alvo.x - 70; y: pp.alvo.y + pp.alvo.height / 2 - height / 2
            text: "→"; color: "#b9a0ff"; font.pixelSize: 64; font.weight: Font.Bold
            SequentialAnimation on x {
                running: veu.visible && pp.p.alvo === "borda"; loops: Animation.Infinite
                NumberAnimation { from: pp.alvo.x - 90; to: pp.alvo.x - 50; duration: 700; easing.type: Easing.InOutQuad }
                NumberAnimation { from: pp.alvo.x - 50; to: pp.alvo.x - 90; duration: 700; easing.type: Easing.InOutQuad }
            }
        }
    }

    // ---- o balão: o texto e os botões ------------------------------------------------------------------------------
    property var balao: Window {
        id: balao
        screen: pp.monitor
        readonly property real mx: pp.monitor ? pp.monitor.virtualX : 0
        readonly property real my: pp.monitor ? pp.monitor.virtualY : 0
        readonly property real mw: pp.monitor ? pp.monitor.width : 1920
        readonly property real mh: pp.monitor ? pp.monitor.height : 1080
        width: pp.p.apps ? Math.min(980, mw - 80) : 420
        height: caixa.implicitHeight
        // perto do destaque (por cima, por baixo ou à esquerda), sem sair do ecrã; sem destaque, ao centro
        readonly property real cx: {
            const a = pp.alvo;
            if (a.width <= 0) return (mw - width) / 2;
            if (pp.p.onde === "esquerda") return a.x - width - 110;
            return Math.max(16, Math.min(mw - width - 16, a.x + a.width / 2 - width / 2));
        }
        readonly property real cy: {
            const a = pp.alvo;
            if (a.width <= 0) return (mh - height) / 2;
            if (pp.p.onde === "cima") return Math.max(16, a.y - height - 18);
            if (pp.p.onde === "esquerda") return Math.max(16, Math.min(mh - height - 16, a.y + a.height / 2 - height / 2));
            return Math.min(mh - height - 16, a.y + a.height + 18);
        }
        x: mx + cx
        y: my + cy
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        color: "transparent"
        title: "CarinaeOS Primeiros passos"
        visible: false
        onVisibleChanged: if (visible) { raise(); requestActivate() }
        Connections { target: pp; function onAtivoChanged() { if (!pp.ativo) balao.visible = false } }

        Rectangle {
            id: caixa
            width: parent.width
            implicitHeight: col.implicitHeight + 44
            radius: 18
            color: "#2b1230"
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)
            focus: true
            Keys.onEscapePressed: pp.terminar()
            Keys.onReturnPressed: if (pp.p.espera !== "area") pp.seguinte()
            Keys.onRightPressed: if (pp.p.espera !== "area") pp.seguinte()
            Keys.onLeftPressed: pp.anterior()

            Column {
                id: col
                x: 22; y: 22
                width: parent.width - 44
                spacing: 12

                Row {
                    spacing: 10
                    Image { source: "file:///usr/share/carinaeos/marca/logo.svg"; sourceSize: Qt.size(56, 56); width: 26; height: 26
                            anchors.verticalCenter: parent.verticalCenter }
                    Text { text: pp.p.titulo; color: "#f6eefa"; font.pixelSize: 19; font.weight: Font.DemiBold
                           anchors.verticalCenter: parent.verticalCenter }
                }
                Text { width: parent.width; wrapMode: Text.WordWrap; text: pp.p.texto; color: Qt.rgba(1, 1, 1, 0.78); font.pixelSize: 14
                       lineHeight: 1.15 }

                // as teclas (Ctrl + Espaço)
                Row {
                    visible: !!pp.p.teclas
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10
                    Repeater {
                        model: pp.p.teclas || []
                        delegate: Row {
                            required property string modelData
                            required property int index
                            spacing: 10
                            Text { visible: index > 0; text: "+"; color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: 22; anchors.verticalCenter: parent.verticalCenter }
                            Rectangle {
                                width: Math.max(64, t.implicitWidth + 32); height: 48; radius: 10
                                color: Qt.rgba(1, 1, 1, 0.10); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 4; radius: 2; color: Qt.rgba(0, 0, 0, 0.25) }
                                Text { id: t; anchors.centerIn: parent; text: modelData; color: "white"; font.pixelSize: 16; font.weight: Font.Medium }
                            }
                        }
                    }
                }

                // o botão direito do rato
                Item {
                    visible: !!pp.p.rato
                    width: parent.width; height: 92
                    Rectangle {
                        anchors.centerIn: parent
                        width: 58; height: 86; radius: 29
                        color: Qt.rgba(1, 1, 1, 0.08); border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.35)
                        Rectangle { x: parent.width / 2; y: 2; width: parent.width / 2 - 3; height: 36; radius: 14
                                    color: "#8b5cf6"
                                    SequentialAnimation on opacity { running: balao.visible && !!pp.p.rato; loops: Animation.Infinite
                                        NumberAnimation { from: 1; to: 0.3; duration: 600 } NumberAnimation { from: 0.3; to: 1; duration: 600 } } }
                        Rectangle { x: parent.width / 2 - 1; y: 4; width: 2; height: 34; color: Qt.rgba(1, 1, 1, 0.35) }
                    }
                }

                // o resumo das apps
                Grid {
                    visible: !!pp.p.apps
                    width: parent.width
                    columns: Math.max(3, Math.floor(width / 150))
                    columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: pp.p.apps ? pp.apps : []
                        delegate: Rectangle {
                            id: app
                            required property var modelData
                            width: (col.width - 8 * (Math.max(3, Math.floor(col.width / 150)) - 1)) / Math.max(3, Math.floor(col.width / 150))
                            height: 64; radius: 12
                            color: maApp.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                            C.Icon { id: ic; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; source: app.modelData.icone }
                            Column {
                                anchors.left: ic.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text { text: app.modelData.nome; color: "#f6eefa"; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
                                Text { text: app.modelData.texto; color: Qt.rgba(1, 1, 1, 0.55); font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                            }
                            MouseArea { id: maApp; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: Sistema.executar(app.modelData.cmd) }
                        }
                    }
                }

                // os botões e o progresso
                Item {
                    width: parent.width; height: 38
                    Text {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        text: (pp.passo + 1) + " de " + pp.passos.length
                        color: Qt.rgba(1, 1, 1, 0.45); font.pixelSize: 12
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        component Botao: Rectangle {
                            property string texto
                            property bool principal: false
                            signal clicado()
                            width: tb.implicitWidth + 30; height: 36; radius: 18
                            color: principal ? (mb.pressed ? "#7a4fe6" : "#8b5cf6") : (mb.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                            Text { id: tb; anchors.centerIn: parent; text: parent.texto; color: "white"; font.pixelSize: 13; font.weight: Font.DemiBold }
                            MouseArea { id: mb; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicado() }
                        }
                        Botao { visible: pp.passo < pp.passos.length - 1; texto: pp.passo === 0 ? "Agora não" : "Saltar tudo"; onClicado: pp.terminar() }
                        Botao { visible: pp.passo > 0; texto: "Voltar"; onClicado: pp.anterior() }
                        Botao { visible: pp.p.espera === "area"; texto: "Saltar este passo"; onClicado: { pp.passo += 1; pp.seguinte() } }
                        Botao { visible: pp.p.espera !== "area"; principal: true
                                texto: pp.passo === 0 ? "Começar" : pp.passo === pp.passos.length - 1 ? "Terminar" : "Seguinte"
                                onClicado: pp.seguinte() }
                    }
                }
            }
        }
    }
}
