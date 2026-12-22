// CarinaeOS — o instalador: ecrã inteiro, com o lótus. O trabalho é do /usr/lib/carinaeos/instalador (root).
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: janela
    visible: true
    visibility: ecraInteiro ? Window.FullScreen : Window.Windowed
    width: 1280; height: 800
    title: "Instalar o CarinaeOS"
    color: "#2a0f2a"
    font.family: "Inter"
    font.pixelSize: 15
    // a meio de mexer nos discos a janela não fecha (fechar mataria o ajudante e deixava o disco a meio)
    onClosing: (fecho) => { if (inst.ocupado && janela.passoAtual === 6) fecho.accepted = false }

    // ---- cores -----------------------------------------------------------------------------------------------
    readonly property color texto: "#f6eefa"
    readonly property color suave: Qt.rgba(1, 1, 1, 0.62)
    readonly property color fraco: Qt.rgba(1, 1, 1, 0.38)
    readonly property color destaque: "#a98bff"
    readonly property color destaqueForte: "#8b5cf6"
    readonly property color perigo: "#ff6b7a"
    readonly property color vidro: Qt.rgba(1, 1, 1, 0.07)
    readonly property color borda: Qt.rgba(1, 1, 1, 0.13)

    // ---- as escolhas -----------------------------------------------------------------------------------------
    property int passoAtual: 0
    readonly property var nomesPassos: ["Idioma", "Teclado", "Fuso horário", "Disco", "A sua conta", "Resumo", "Instalar", "Pronto"]

    property var idioma: inst.idiomas[0]
    property string teclado: idioma.teclado
    property string variante: idioma.variante
    property string fuso: idioma.fuso
    property string procuraFuso: ""

    property string disco: ""               // "sda"
    property string modo: ""                // disco | lado | particao
    property string particao: ""            // a do Windows (lado) ou a escolhida (particao)
    property real linuxBytes: 0

    property string nome: ""
    property string utilizador: ""
    property bool utilizadorMexido: false
    property string senha: ""
    property string senha2: ""
    property string computador: ""
    property bool computadorMexido: false
    property bool entrarSemSenha: false

    readonly property var discoEscolhido: {
        for (let d of inst.discos) if (d.nome === disco) return d;
        return null;
    }
    readonly property var particaoEscolhida: {
        if (!discoEscolhido) return null;
        for (let p of discoEscolhido.particoes) if (p.nome === particao) return p;
        return null;
    }
    readonly property var particaoWindows: {
        if (!discoEscolhido) return null;
        let m = null;
        for (let p of discoEscolhido.particoes) if (p.windows === true && (!m || p.bytes > m.bytes)) m = p;
        return m;
    }

    // ---- o lado do Windows: quanto fica para cada um ---------------------------------------------------------
    readonly property real winAtual: inst.windows.atual || 0
    readonly property real winMinimo: (inst.windows.minimo || 0) + 2 * 1024 * 1024 * 1024
    readonly property real linuxMax: Math.max(0, winAtual - winMinimo)
    readonly property bool cabeAoLado: linuxMax >= inst.minimoLinux

    function idiomaPorId(id) { for (let i of inst.idiomas) if (i.id === id) return i; return inst.idiomas[0]; }
    function nomeTeclado() {
        for (let t of inst.teclados) if (t.id === teclado && t.variante === variante) return t.nome;
        return teclado;
    }
    function fusoInfo(id) { for (let f of inst.listaFusos) if (f.id === id) return f; return null; }

    readonly property bool senhaBoa: senha.length >= 4 && senha === senha2
    readonly property bool utilizadorBom: /^[a-z][a-z0-9_-]{0,31}$/.test(utilizador)
        && ["root", "daemon", "bin", "sys", "sync", "games", "man", "lp", "mail", "news", "uucp", "proxy",
            "www-data", "backup", "list", "irc", "nobody", "sddm", "user", "live"].indexOf(utilizador) < 0
    readonly property bool computadorBom: /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(computador)

    function podeSeguir() {
        switch (passoAtual) {
        case 0: case 1: return true;
        case 2: return fuso !== "";
        case 3:
            if (!discoEscolhido || inst.ocupado) return false;
            if (modo === "disco") return discoEscolhido.bytes >= inst.minimoLinux;
            if (modo === "lado") return particaoWindows !== null && cabeAoLado && linuxBytes >= inst.minimoLinux;
            if (modo === "particao") return particaoEscolhida !== null && particaoEscolhida.bytes >= inst.minimoLinux;
            return false;
        case 4: return nome.trim() !== "" && utilizadorBom && senhaBoa && computadorBom;
        case 5: return true;
        }
        return false;
    }

    function pedido() {
        return JSON.stringify({
            modo: modo, disco: disco,
            particao: modo === "lado" ? particaoWindows.nome : (modo === "particao" ? particao : ""),
            linux_bytes: modo === "lado" ? Math.round(linuxBytes) : 0,
            nome: nome.trim(), utilizador: utilizador, senha: senha, computador: computador,
            entrar_sem_senha: entrarSemSenha,
            idioma: idioma.id, teclado: teclado, variante: variante, fuso: fuso
        });
    }

    function seguir() {
        if (!podeSeguir()) return;
        if (passoAtual === 5) { passoAtual = 6; inst.instalar(pedido()); return; }
        passoAtual += 1;
    }

    Connections {
        target: inst
        function onMudou() {
            if (janela.passoAtual === 6 && !inst.ocupado && (inst.feito || inst.erro !== "")) janela.passoAtual = 7;
        }
    }

    // ---- peças ------------------------------------------------------------------------------------------------
    component Botao: Rectangle {
        id: b
        property string texto: ""
        property bool principal: false
        property bool perigoso: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(132, rotulo.implicitWidth + 44)
        implicitHeight: 46
        radius: 23
        opacity: ativo ? 1 : 0.4
        color: principal ? (perigoso ? janela.perigo : (ra.pressed ? "#7a4fe6" : janela.destaqueForte))
                         : (ra.containsMouse && ativo ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
        border.width: principal ? 0 : 1
        border.color: janela.borda
        Behavior on color { ColorAnimation { duration: 120 } }
        activeFocusOnTab: true
        Keys.onReturnPressed: if (ativo) clicado()
        Text {
            id: rotulo
            anchors.centerIn: parent
            text: b.texto
            color: b.principal && b.perigoso ? "#2a0f2a" : "white"
            font.pixelSize: 15; font.weight: Font.DemiBold
        }
        Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"
                    border.width: b.activeFocus ? 2 : 0; border.color: janela.destaque }
        MouseArea { id: ra; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: if (b.ativo) b.clicado() }
    }

    // uma linha que se escolhe (idioma, teclado, fuso, disco, modo)
    component Linha: Rectangle {
        id: l
        property string titulo: ""
        property string detalhe: ""
        property string direita: ""
        property bool escolhida: false
        property bool desativada: false
        property bool vermelha: false
        signal clicada()
        width: ListView.view ? ListView.view.width : parent.width
        implicitHeight: detalhe !== "" ? 64 : 50
        radius: 12
        opacity: desativada ? 0.42 : 1
        color: escolhida ? Qt.rgba(0.66, 0.55, 1, 0.20) : (ma.containsMouse && !desativada ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
        border.width: escolhida ? 1 : 0
        border.color: Qt.rgba(0.75, 0.65, 1, 0.65)
        Rectangle {
            id: bola
            width: 18; height: 18; radius: 9
            anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
            color: "transparent"
            border.width: 2; border.color: l.escolhida ? (l.vermelha ? janela.perigo : janela.destaque) : Qt.rgba(1, 1, 1, 0.35)
            Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; visible: l.escolhida
                        color: l.vermelha ? janela.perigo : janela.destaque }
        }
        Column {
            anchors.left: bola.right; anchors.leftMargin: 14
            anchors.right: dir.left; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text { text: l.titulo; color: janela.texto; font.pixelSize: 16; elide: Text.ElideRight; width: parent.width }
            Text { text: l.detalhe; visible: l.detalhe !== ""; color: l.vermelha && l.escolhida ? janela.perigo : janela.suave
                   font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
        }
        Text { id: dir; text: l.direita; color: janela.suave; font.pixelSize: 14
               anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: l.desativada ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: if (!l.desativada) l.clicada() }
    }

    component Campo: Column {
        id: c
        property string rotulo: ""
        property string ajuda: ""
        property bool mau: false
        property alias texto: entrada.text
        property alias eco: entrada.echoMode
        property alias dica: entrada.placeholderText
        signal mexido()
        spacing: 6
        Layout.alignment: Qt.AlignTop
        Text { text: c.rotulo; color: janela.suave; font.pixelSize: 13 }
        TextField {
            id: entrada
            width: c.width
            height: 46
            color: janela.texto
            font.pixelSize: 16
            leftPadding: 14; rightPadding: 14
            selectByMouse: true
            selectionColor: janela.destaqueForte
            placeholderTextColor: janela.fraco
            onTextEdited: c.mexido()
            background: Rectangle {
                radius: 12
                color: Qt.rgba(0, 0, 0, 0.22)
                border.width: entrada.activeFocus ? 2 : 1
                border.color: c.mau ? janela.perigo : (entrada.activeFocus ? janela.destaque : janela.borda)
            }
        }
        Text { text: c.ajuda; visible: c.ajuda !== ""; color: c.mau ? janela.perigo : janela.fraco; font.pixelSize: 12
               width: c.width; wrapMode: Text.WordWrap }
    }

    component Barra: Item {
        id: br
        property real valor: -1
        implicitHeight: 8
        clip: true
        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.12) }
        Rectangle {
            visible: br.valor >= 0
            height: parent.height; radius: height / 2
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, br.valor)))
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#c4b0ff" } GradientStop { position: 1; color: janela.destaqueForte } }
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: br.valor < 0
            height: parent.height; radius: height / 2; width: parent.width * 0.3
            color: janela.destaque
            SequentialAnimation on x {
                running: br.visible && br.valor < 0; loops: Animation.Infinite
                NumberAnimation { from: -br.width * 0.3; to: br.width; duration: 1300; easing.type: Easing.InOutQuad }
            }
        }
    }

    // ---- o fundo: ameixa, com o lótus grande e esbatido ---------------------------------------------------
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#4b1a46" }
            GradientStop { position: 1; color: "#2a0f2a" }
        }
    }
    Image {
        source: marca + "/logo.svg"
        sourceSize: Qt.size(1100, 1100)
        width: Math.min(janela.width, janela.height) * 1.05; height: width
        anchors.right: parent.right; anchors.rightMargin: -width * 0.22
        anchors.bottom: parent.bottom; anchors.bottomMargin: -height * 0.18
        opacity: 0.07
    }

    // ---- à esquerda: a marca e os passos --------------------------------------------------------------------
    Column {
        id: lado
        anchors.left: parent.left; anchors.leftMargin: Math.max(40, janela.width * 0.05)
        anchors.verticalCenter: parent.verticalCenter
        width: 240
        spacing: 34
        Row {
            spacing: 14
            Image { source: marca + "/logo.svg"; sourceSize: Qt.size(96, 96); width: 48; height: 48 }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "CarinaeOS"; color: janela.texto; font.pixelSize: 22; font.weight: Font.DemiBold }
                Text { text: "Instalação"; color: janela.suave; font.pixelSize: 13 }
            }
        }
        Column {
            spacing: 4
            Repeater {
                model: janela.nomesPassos
                delegate: Item {
                    required property string modelData
                    required property int index
                    width: 240; height: 38
                    readonly property bool feito: index < janela.passoAtual
                    readonly property bool agora: index === janela.passoAtual
                    Rectangle {
                        id: ponto
                        width: 24; height: 24; radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: parent.agora ? janela.destaqueForte : (parent.feito ? Qt.rgba(0.66, 0.55, 1, 0.28) : "transparent")
                        border.width: parent.agora || parent.feito ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.28)
                        Text {
                            anchors.centerIn: parent
                            text: parent.parent.feito ? "✓" : (parent.parent.index + 1)
                            color: parent.parent.agora || parent.parent.feito ? "white" : janela.fraco
                            font.pixelSize: 12; font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        anchors.left: ponto.right; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData
                        color: parent.agora ? janela.texto : (parent.feito ? janela.suave : janela.fraco)
                        font.pixelSize: 15; font.weight: parent.agora ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }

    // ---- o cartão de vidro com o passo atual ----------------------------------------------------------------
    Rectangle {
        id: cartao
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(lado.x + lado.width + 48, (janela.width - width) / 2 + 80)
        width: Math.min(880, janela.width - x - 48)
        height: Math.min(780, janela.height - 64)
        radius: 20
        color: janela.vidro
        border.width: 1; border.color: janela.borda

        StackLayout {
            id: paginas
            anchors.fill: parent
            anchors.margins: 40
            anchors.bottomMargin: 40 + 46 + 28
            currentIndex: janela.passoAtual

            // 0 — idioma ----------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Text { text: "Bem-vindo ao CarinaeOS"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold }
                Text { text: "Escolha a língua do sistema. Pode mudar o teclado e a hora a seguir."
                       color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 18 }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 4
                    model: inst.idiomas
                    delegate: Linha {
                        required property var modelData
                        titulo: modelData.nome
                        escolhida: janela.idioma.id === modelData.id
                        onClicada: {
                            janela.idioma = modelData;
                            janela.teclado = modelData.teclado; janela.variante = modelData.variante;
                            janela.fuso = modelData.fuso;
                        }
                    }
                }
            }

            // 1 — teclado ---------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Text { text: "O teclado"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold }
                Text { text: "Escolha a disposição das teclas do seu teclado."
                       color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 18 }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 4
                    model: inst.teclados
                    delegate: Linha {
                        required property var modelData
                        titulo: modelData.nome
                        direita: modelData.id + (modelData.variante ? " · " + modelData.variante : "")
                        escolhida: janela.teclado === modelData.id && janela.variante === modelData.variante
                        onClicada: { janela.teclado = modelData.id; janela.variante = modelData.variante }
                    }
                }
            }

            // 2 — fuso horário ----------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Text { text: "Fuso horário"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold }
                Text {
                    property var f: janela.fusoInfo(janela.fuso)
                    text: f ? "Agora em " + f.cidade + " são " + relogio.hora + "  ·  " + f.utc : "Procure a sua cidade."
                    color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 14
                    Timer { id: relogio; property string hora: inst.horaEm(janela.fuso); interval: 10000; running: true; repeat: true
                            triggeredOnStart: true; onTriggered: hora = inst.horaEm(janela.fuso) }
                    Connections { target: janela; function onFusoChanged() { relogio.hora = inst.horaEm(janela.fuso) } }
                }
                Campo {
                    Layout.fillWidth: true
                    rotulo: "Procurar uma cidade"
                    dica: "Lisboa, São Paulo, Luanda…"
                    onTextoChanged: janela.procuraFuso = inst.procuraDe(texto)
                    Layout.bottomMargin: 8
                }
                ListView {
                    id: listaFusos
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 2
                    model: {
                        const q = janela.procuraFuso;
                        const r = [];
                        // sem procura: a cidade escolhida e as do mesmo continente
                        const cont = janela.fuso.split("/")[0];
                        for (let f of inst.listaFusos) if (q === "" ? f.continente === cont : f.procura.indexOf(q) >= 0) r.push(f);
                        return q === "" ? r.sort((a, b) => (b.id === janela.fuso) - (a.id === janela.fuso) || a.cidade.localeCompare(b.cidade)) : r;
                    }
                    delegate: Linha {
                        required property var modelData
                        titulo: modelData.cidade
                        detalhe: modelData.regiao
                        direita: modelData.utc
                        escolhida: janela.fuso === modelData.id
                        onClicada: janela.fuso = modelData.id
                    }
                    ScrollBar.vertical: ScrollBar {}
                }
            }

            // 3 — disco -----------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Onde instalar"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Botao { texto: "Atualizar"; implicitHeight: 38; ativo: !inst.ocupado; onClicado: { janela.disco = ""; janela.modo = ""; inst.listarDiscos() } }
                }
                Text {
                    text: inst.ocupado && inst.discos.length === 0 ? "A procurar os discos…"
                        : inst.discos.length === 0 ? "Não encontrei nenhum disco com pelo menos 8 GB. Ligue um e carregue em Atualizar."
                        : "Escolha o disco e como o CarinaeOS fica nele."
                    color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 10
                }
                Barra { Layout.fillWidth: true; visible: inst.ocupado && inst.discos.length === 0; valor: -1 }

                Flickable {
                    id: rolarDisco
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    contentHeight: colDisco.implicitHeight
                    // ao escolher «ao lado» ou «numa partição», desce até à régua / à lista das partições
                    function aoFundo() { contentY = Math.max(0, contentHeight - height) }
                    onContentHeightChanged: if (janela.modo === "lado" || janela.modo === "particao") aoFundo()
                    Connections { target: janela; function onModoChanged() { Qt.callLater(rolarDisco.aoFundo) } }
                    Behavior on contentY { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    ScrollBar.vertical: ScrollBar {}
                    Column {
                        id: colDisco
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: inst.discos
                            delegate: Linha {
                                required property var modelData
                                width: colDisco.width
                                titulo: modelData.titulo
                                detalhe: modelData.tipo + "  ·  " + modelData.nome + (modelData.windows ? "  ·  tem Windows" : "")
                                         + (modelData.particoes.length === 1 ? "  ·  1 partição" : modelData.particoes.length ? "  ·  " + modelData.particoes.length + " partições" : "  ·  vazio")
                                direita: modelData.tamanhoTexto
                                escolhida: janela.disco === modelData.nome
                                onClicada: {
                                    janela.disco = modelData.nome;
                                    janela.particao = "";
                                    janela.modo = modelData.windows ? "lado" : "disco";
                                    if (modelData.windows) janela.medirWindowsAgora();
                                }
                            }
                        }

                        Item { width: 1; height: 18; visible: janela.discoEscolhido !== null }
                        Text { visible: janela.discoEscolhido !== null; text: "Como?"; color: janela.suave; font.pixelSize: 13
                               bottomPadding: 6 }

                        Linha {
                            visible: janela.discoEscolhido !== null && janela.particaoWindows !== null
                            width: colDisco.width
                            titulo: "Ao lado do Windows"
                            detalhe: "O Windows fica, mais pequeno. Ao ligar o computador escolhe qual quer usar."
                            escolhida: janela.modo === "lado"
                            onClicada: { janela.modo = "lado"; janela.medirWindowsAgora() }
                        }
                        Linha {
                            visible: janela.discoEscolhido !== null
                            width: colDisco.width
                            titulo: "Apagar o disco inteiro"
                            detalhe: janela.modo === "disco" ? "Tudo o que está neste disco é apagado." : "Só o CarinaeOS fica neste disco."
                            vermelha: true
                            desativada: janela.discoEscolhido !== null && janela.discoEscolhido.bytes < inst.minimoLinux
                            escolhida: janela.modo === "disco"
                            onClicada: janela.modo = "disco"
                        }
                        Linha {
                            visible: janela.discoEscolhido !== null && janela.discoEscolhido.particoes.length > 0
                            width: colDisco.width
                            titulo: "Numa partição que eu escolho"
                            detalhe: "Só a partição escolhida é apagada; as outras ficam como estão."
                            escolhida: janela.modo === "particao"
                            onClicada: janela.modo = "particao"
                        }

                        // ao lado do Windows: a régua
                        Column {
                            visible: janela.modo === "lado"
                            width: colDisco.width
                            topPadding: 18
                            spacing: 12
                            Text {
                                visible: inst.ocupado || !inst.windows.atual
                                text: inst.erro !== "" ? inst.erro : "A medir o Windows…"
                                color: inst.erro !== "" ? janela.perigo : janela.suave
                                width: parent.width; wrapMode: Text.WordWrap
                            }
                            Text {
                                visible: !inst.ocupado && inst.windows.atual > 0 && !janela.cabeAoLado
                                text: "O Windows não tem espaço livre que chegue: o CarinaeOS precisa de pelo menos "
                                      + inst.legivel(inst.minimoLinux) + ". Liberte espaço no Windows ou escolha outro modo."
                                color: janela.perigo; width: parent.width; wrapMode: Text.WordWrap
                            }
                            Item {
                                visible: !inst.ocupado && inst.windows.atual > 0 && janela.cabeAoLado
                                width: parent.width; height: 92
                                readonly property real fracao: janela.winAtual > 0 ? (janela.winAtual - janela.linuxBytes) / janela.winAtual : 0.5
                                Rectangle {
                                    id: parteWin
                                    width: (parent.width - 6) * parent.fracao; height: 54; radius: 12
                                    color: Qt.rgba(0.35, 0.62, 1, 0.30); border.width: 1; border.color: Qt.rgba(0.55, 0.75, 1, 0.6)
                                    Column { anchors.centerIn: parent
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Windows"; color: janela.texto; font.weight: Font.DemiBold }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: inst.legivel(janela.winAtual - janela.linuxBytes); color: janela.suave; font.pixelSize: 13 } }
                                }
                                Rectangle {
                                    x: parteWin.width + 6
                                    width: parent.width - x; height: 54; radius: 12
                                    color: Qt.rgba(0.55, 0.36, 0.96, 0.38); border.width: 1; border.color: Qt.rgba(0.75, 0.65, 1, 0.7)
                                    Column { anchors.centerIn: parent
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CarinaeOS"; color: janela.texto; font.weight: Font.DemiBold }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: inst.legivel(janela.linuxBytes); color: janela.suave; font.pixelSize: 13 } }
                                }
                                Slider {
                                    id: regua
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                    from: inst.minimoLinux; to: Math.max(inst.minimoLinux, janela.linuxMax)
                                    value: janela.linuxBytes
                                    onMoved: janela.linuxBytes = value
                                    background: Rectangle { x: regua.leftPadding; y: regua.topPadding + regua.availableHeight / 2 - 2
                                        width: regua.availableWidth; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.15) }
                                    handle: Rectangle { x: regua.leftPadding + regua.visualPosition * (regua.availableWidth - width)
                                        y: regua.topPadding + regua.availableHeight / 2 - height / 2
                                        width: 22; height: 22; radius: 11; color: "white"; border.width: 4; border.color: janela.destaqueForte }
                                }
                            }
                            Text {
                                visible: !inst.ocupado && inst.windows.atual > 0 && janela.cabeAoLado
                                text: "Arraste para dividir o espaço. O Windows não perde nenhum ficheiro."
                                color: janela.fraco; font.pixelSize: 13
                            }
                        }

                        // numa partição: qual
                        Column {
                            visible: janela.modo === "particao" && janela.discoEscolhido !== null
                            width: colDisco.width
                            topPadding: 18
                            spacing: 4
                            Text { text: "Que partição? Fica só com o CarinaeOS."; color: janela.suave; font.pixelSize: 13; bottomPadding: 6 }
                            Repeater {
                                model: janela.discoEscolhido ? janela.discoEscolhido.particoes : []
                                delegate: Linha {
                                    required property var modelData
                                    width: colDisco.width
                                    titulo: modelData.nome
                                    detalhe: modelData.descricao + (modelData.bytes < inst.minimoLinux ? "  ·  pequena demais" : "")
                                    direita: modelData.tamanhoTexto
                                    vermelha: true
                                    desativada: modelData.esp || modelData.bytes < inst.minimoLinux
                                    escolhida: janela.particao === modelData.nome
                                    onClicada: janela.particao = modelData.nome
                                }
                            }
                        }
                    }
                }
            }

            // 4 — a conta ---------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Text { text: "A sua conta"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold }
                Text { text: "É com ela que entra no CarinaeOS. A senha também serve para instalar programas."
                       color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 18 }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2; columnSpacing: 20; rowSpacing: 14
                    Campo {
                        id: campoNome
                        objectName: "campoNome"
                        Layout.fillWidth: true; Layout.columnSpan: 2
                        rotulo: "O seu nome"
                        dica: "Ana Silva"
                        onTextoChanged: {
                            janela.nome = texto;
                            if (!janela.utilizadorMexido) campoUtil.texto = inst.utilizadorDe(texto);
                        }
                    }
                    Campo {
                        id: campoUtil
                        Layout.preferredWidth: 1
                        Layout.fillWidth: true
                        rotulo: "Nome de utilizador"
                        mau: texto !== "" && !janela.utilizadorBom
                        ajuda: mau ? "Só minúsculas, números, - e _, a começar por uma letra." : ""
                        onMexido: janela.utilizadorMexido = true
                        onTextoChanged: {
                            janela.utilizador = texto;
                            if (!janela.computadorMexido) campoComp.texto = texto ? texto + "-carinaeos" : "";
                        }
                    }
                    Campo {
                        id: campoComp
                        Layout.preferredWidth: 1
                        Layout.fillWidth: true
                        rotulo: "Nome do computador"
                        mau: texto !== "" && !janela.computadorBom
                        ajuda: mau ? "Letras, números e -, sem espaços." : "Como aparece na rede."
                        onMexido: janela.computadorMexido = true
                        onTextoChanged: janela.computador = texto
                    }
                    Campo {
                        Layout.fillWidth: true
                        objectName: "campoSenha"
                        Layout.preferredWidth: 1
                        rotulo: "Senha"
                        eco: TextInput.Password
                        mau: texto !== "" && texto.length < 4
                        ajuda: mau ? "Pelo menos 4 caracteres." : ""
                        onTextoChanged: janela.senha = texto
                    }
                    Campo {
                        Layout.fillWidth: true
                        objectName: "campoSenha2"
                        Layout.preferredWidth: 1
                        rotulo: "Repita a senha"
                        eco: TextInput.Password
                        mau: texto !== "" && texto !== janela.senha
                        ajuda: mau ? "As senhas não são iguais." : ""
                        onTextoChanged: janela.senha2 = texto
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.topMargin: 12
                    implicitHeight: 64; radius: 12
                    color: Qt.rgba(1, 1, 1, 0.05)
                    Column {
                        anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Text { text: "Entrar sem senha"; color: janela.texto; font.pixelSize: 16 }
                        Text { text: "Ao ligar, entra logo na sua conta. A senha continua a ser pedida para instalar e mudar o sistema."
                               color: janela.suave; font.pixelSize: 13 }
                    }
                    Rectangle {
                        id: interruptor
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        width: 48; height: 28; radius: 14
                        color: janela.entrarSemSenha ? janela.destaqueForte : Qt.rgba(1, 1, 1, 0.18)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Rectangle { width: 22; height: 22; radius: 11; color: "white"; y: 3
                                    x: janela.entrarSemSenha ? parent.width - width - 3 : 3
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: janela.entrarSemSenha = !janela.entrarSemSenha }
                }
                Item { Layout.fillHeight: true }
            }

            // 5 — resumo ----------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Text { text: "Tudo pronto para instalar"; color: janela.texto; font.pixelSize: 30; font.weight: Font.DemiBold }
                Text { text: "Confira. Até carregar em «Instalar agora» nada é mudado no computador."
                       color: janela.suave; font.pixelSize: 15; Layout.bottomMargin: 18 }
                Repeater {
                    model: [
                        ["Língua", janela.idioma.nome],
                        ["Teclado", janela.nomeTeclado()],
                        ["Fuso horário", (janela.fusoInfo(janela.fuso) || {cidade: janela.fuso}).cidade],
                        ["Conta", janela.nome.trim() + "  (" + janela.utilizador + ")" + (janela.entrarSemSenha ? "  ·  entra sem senha" : "")],
                        ["Computador", janela.computador],
                        ["Disco", janela.discoEscolhido ? janela.discoEscolhido.titulo + "  ·  " + janela.discoEscolhido.tamanhoTexto : ""],
                        ["Como", janela.modo === "disco" ? "Apagar o disco inteiro"
                               : janela.modo === "lado" ? "Ao lado do Windows: o Windows fica com " + inst.legivel(janela.winAtual - janela.linuxBytes)
                                                          + " e o CarinaeOS com " + inst.legivel(janela.linuxBytes)
                               : "Na partição " + janela.particao + (janela.particaoEscolhida ? " (" + janela.particaoEscolhida.tamanhoTexto + ")" : "")]
                    ]
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 20
                        Text { text: modelData[0]; color: janela.fraco; font.pixelSize: 14; Layout.preferredWidth: 130 }
                        Text { text: modelData[1]; color: janela.texto; font.pixelSize: 16; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.topMargin: 18
                    visible: janela.modo !== "lado"
                    implicitHeight: aviso.implicitHeight + 28; radius: 12
                    color: Qt.rgba(1, 0.42, 0.48, 0.12); border.width: 1; border.color: Qt.rgba(1, 0.42, 0.48, 0.45)
                    Text {
                        id: aviso
                        anchors.fill: parent; anchors.margins: 14
                        wrapMode: Text.WordWrap; color: "#ffd5da"; font.pixelSize: 14
                        text: janela.modo === "disco"
                              ? "Tudo o que está em «" + (janela.discoEscolhido ? janela.discoEscolhido.titulo : "") + "» vai ser apagado: ficheiros, fotos e outros sistemas."
                              : "Tudo o que está na partição " + janela.particao + " vai ser apagado. As outras partições ficam como estão."
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // 6 — a instalar ------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 10
                Item { Layout.fillHeight: true }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Math.round(Math.max(0, inst.progresso) * 100) + " %"
                    color: janela.texto; font.pixelSize: 72; font.weight: Font.Light
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: inst.passo.replace(/ \d+% /, " ")
                    color: janela.suave; font.pixelSize: 15
                }
                Barra { Layout.fillWidth: true; Layout.topMargin: 14; Layout.leftMargin: 40; Layout.rightMargin: 40
                        implicitHeight: 10; valor: inst.progresso }
                Item { Layout.fillHeight: true }
                Text {
                    id: dica
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: janela.fraco; font.pixelSize: 14
                    property int n: 0
                    readonly property var dicas: [
                        "Ctrl+Espaço abre o Comando: programas, ficheiros, contas e contas de cabeça.",
                        "O botão direito na área de trabalho muda o papel de parede e acrescenta widgets.",
                        "Nas Configurações › Cópias de segurança guarda o sistema e restaura-o mais tarde.",
                        "O Documentos do CarinaeOS abre as partilhas da rede: Rede › Mapear unidade de rede.",
                        "A Planilha e o Dossiê já vêm instalados."
                    ]
                    text: dicas[n]
                    Timer { interval: 7000; running: janela.passoAtual === 6; repeat: true; onTriggered: dica.n = (dica.n + 1) % dica.dicas.length }
                }
            }

            // 7 — pronto (ou o erro) ----------------------------------------------------------------------------
            ColumnLayout {
                spacing: 10
                Item { Layout.fillHeight: true }
                Image {
                    Layout.alignment: Qt.AlignHCenter
                    visible: inst.feito
                    source: marca + "/logo.svg"; sourceSize: Qt.size(192, 192); Layout.preferredWidth: 96; Layout.preferredHeight: 96
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: inst.feito ? "O CarinaeOS está instalado" : "A instalação parou"
                    color: inst.feito ? janela.texto : janela.perigo; font.pixelSize: 30; font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true; Layout.leftMargin: 40; Layout.rightMargin: 40
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: janela.suave; font.pixelSize: 15
                    text: inst.feito
                          ? "Reinicie e tire a pen quando o ecrã ficar preto." + ((inst.resultado.outros || []).length
                              ? " No arranque pode escolher entre o CarinaeOS e " + inst.resultado.outros.join(", ") + "." : "")
                          : inst.erro + "\n\nO registo completo está em /var/log/carinaeos-instalador.log."
                }
                Item { Layout.fillHeight: true }
            }
        }

        // os botões de baixo
        RowLayout {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 12
            visible: janela.passoAtual !== 6
            Botao {
                visible: janela.passoAtual > 0 && janela.passoAtual < 6
                texto: "Voltar"
                onClicado: janela.passoAtual -= 1
            }
            Botao {
                visible: janela.passoAtual === 7 && !inst.feito
                texto: "Voltar ao resumo"
                onClicado: janela.passoAtual = 5
            }
            Botao {
                visible: janela.passoAtual === 0 || janela.passoAtual === 7
                texto: janela.passoAtual === 7 && inst.feito ? "Continuar a experimentar" : "Sair"
                onClicado: inst.sair()
            }
            Item { Layout.fillWidth: true }
            Botao {
                visible: janela.passoAtual < 7
                principal: true
                perigoso: janela.passoAtual === 5 && janela.modo !== "lado"
                texto: janela.passoAtual === 5 ? "Instalar agora" : "Continuar"
                ativo: janela.podeSeguir()
                onClicado: janela.seguir()
            }
            Botao {
                visible: janela.passoAtual === 7 && inst.feito
                principal: true
                texto: "Reiniciar agora"
                onClicado: inst.reiniciar()
            }
        }
    }

    function medirWindowsAgora() {
        const w = particaoWindows;
        if (!w) return;
        if (inst.windows.particao !== w.nome) inst.medirWindows(w.nome);
    }
    Connections {
        target: inst
        function onMudou() {
            // a primeira vez que o Windows fica medido: metade do espaço livre para cada lado
            if (janela.modo === "lado" && janela.winAtual > 0 && (janela.linuxBytes < inst.minimoLinux || janela.linuxBytes > janela.linuxMax)) {
                const livre = janela.linuxMax;
                janela.linuxBytes = Math.max(inst.minimoLinux, Math.min(livre, Math.max(inst.minimoLinux, livre / 2)));
            }
        }
    }

    Shortcut { sequences: ["Return", "Enter"]; enabled: janela.passoAtual < 5; onActivated: janela.seguir() }
}
