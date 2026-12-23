// CarinaeOS — o instalador: ecrã inteiro, sobre o papel de parede principal (o Lago), com o lótus.
// O trabalho nos discos é do /usr/lib/carinaeos/instalador (root).
// Passos como no Calamares: boas-vindas (língua e requisitos), localização (mapa, fuso, formatos), teclado,
// disco (antes/depois), conta, resumo, instalar (apresentação) e pronto. As janelas em 8 línguas (traducoes.js).
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window
import "traducoes.js" as Tr

ApplicationWindow {
    id: janela
    visible: true
    visibility: ecraInteiro ? Window.FullScreen : Window.Windowed
    width: 1280; height: 800
    title: t("Instalar o CarinaeOS")
    color: "#2a0f2a"
    font.family: "Inter"
    font.pixelSize: 15
    // a meio de mexer nos discos a janela não fecha (fechar mataria o ajudante e deixava o disco a meio)
    onClosing: (fecho) => { if (inst.ocupado && janela.passoAtual === 6) fecho.accepted = false }

    // ---- a língua das janelas ------------------------------------------------------------------------------
    property string ui: "pt_PT"
    function t(s) { return Tr.tr(s, ui) }

    // ---- cores -----------------------------------------------------------------------------------------------
    readonly property color texto: "#f6eefa"
    readonly property color suave: Qt.rgba(1, 1, 1, 0.66)
    readonly property color fraco: Qt.rgba(1, 1, 1, 0.42)
    readonly property color destaque: "#b9a0ff"
    readonly property color destaqueForte: "#8b5cf6"
    readonly property color perigo: "#ff7684"
    readonly property color aviso: "#ffc46b"
    readonly property color bom: "#7ee0a6"
    readonly property color borda: Qt.rgba(1, 1, 1, 0.16)

    // ---- as escolhas -----------------------------------------------------------------------------------------
    property int passoAtual: 0
    readonly property var nomesPassos: [t("Boas-vindas"), t("Localização"), t("Teclado"), t("Disco"), t("A sua conta"),
                                        t("Resumo"), t("Instalar"), t("Pronto")]

    property var idioma: linguaPorId("pt_PT.UTF-8")
    property var formatos: idioma
    property bool formatosMexidos: false
    property string fuso: "Europe/Lisbon"
    property bool fusoMexido: false
    property bool fusoDoIp: false

    property string modelo: "pc105"
    property string teclado: "pt"
    property string variante: ""
    property bool tecladoMexido: false

    property string disco: ""
    property string modo: ""                // disco | lado | particao
    property string particao: ""            // a escolhida (particao)
    property string casa: ""                // a partição da pasta pessoal (/home), no modo particao
    property bool casaFormatar: false
    property real linuxBytes: 0

    property string nome: ""
    property string utilizador: ""
    property bool utilizadorMexido: false
    property string senha: ""
    property string senha2: ""
    property bool senhaRoot: false
    property string computador: ""
    property bool computadorMexido: false
    property bool entrarSemSenha: false

    function linguaPorId(id) { for (let l of inst.linguas) if (l.id === id) return l; return inst.linguas.length ? inst.linguas[0] : {id: id, nome: id, pais: ""} }
    function fusoInfo(id) { for (let f of inst.listaFusos) if (f.id === id) return f; return null }
    function nomeDisposicao(id) { for (let d of inst.disposicoes) if (d.id === id) return d.nome; return id }
    function nomeVariante(l, v) { for (let x of (inst.variantes[l] || [])) if (x.id === v) return x.nome; return v }
    function nomeModelo(id) { for (let m of inst.modelos) if (m.id === id) return m.nome; return id }
    function fusoDoPais(pais) { return pais ? inst.fusoDoPais(pais) : "" }

    function escolherLingua(l) {
        idioma = l
        ui = inst.janelaDe(l.id)
        inst.mudarJanela(ui)
        if (!formatosMexidos) formatos = l
        if (!tecladoMexido) { teclado = inst.tecladoDe(l.id); variante = ""; inst.aplicarTeclado(teclado, variante, modelo) }
        if (!fusoMexido && !fusoDoIp) { const z = fusoDoPais(l.pais); if (z) fuso = z }
    }
    function escolherTeclado(l, v, m) {
        teclado = l; variante = v; modelo = m; tecladoMexido = true
        inst.aplicarTeclado(l, v, m)          // já: para a senha ser escrita com as teclas certas
    }

    readonly property var discoEscolhido: { for (let d of inst.discos) if (d.nome === disco) return d; return null }
    function particaoPorNome(n) { if (!discoEscolhido) return null; for (let p of discoEscolhido.particoes) if (p.nome === n) return p; return null }
    readonly property var particaoEscolhida: particaoPorNome(particao)
    readonly property var particaoCasa: particaoPorNome(casa)
    readonly property var particaoWindows: {
        if (!discoEscolhido) return null;
        let m = null;
        for (let p of discoEscolhido.particoes) if (p.windows === true && (!m || p.bytes > m.bytes)) m = p;
        return m;
    }
    readonly property real maiorDisco: { let m = 0; for (let d of inst.discos) m = Math.max(m, d.bytes); return m }

    readonly property real winAtual: inst.windows.atual || 0
    readonly property real winMinimo: (inst.windows.minimo || 0) + 2 * 1024 * 1024 * 1024
    readonly property real linuxMax: Math.max(0, winAtual - winMinimo)
    readonly property bool cabeAoLado: linuxMax >= inst.minimoLinux

    readonly property bool senhaBoa: senha.length >= 4 && senha === senha2
    readonly property bool utilizadorBom: /^[a-z][a-z0-9_-]{0,31}$/.test(utilizador)
        && ["root", "daemon", "bin", "sys", "sync", "games", "man", "lp", "mail", "news", "uucp", "proxy",
            "www-data", "backup", "list", "irc", "nobody", "sddm", "messagebus", "carinae"].indexOf(utilizador) < 0
    readonly property bool computadorBom: /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(computador)
    readonly property bool casaPodeManter: particaoCasa !== null && ["ext4", "ext3", "btrfs", "xfs"].indexOf(particaoCasa.fs) >= 0

    function podeSeguir() {
        switch (passoAtual) {
        case 0: case 2: return true;
        case 1: return fuso !== "";
        case 3:
            if (!discoEscolhido || inst.ocupado) return false;
            if (modo === "disco") return discoEscolhido.bytes >= inst.minimoLinux;
            if (modo === "lado") return particaoWindows !== null && cabeAoLado && linuxBytes >= inst.minimoLinux;
            if (modo === "particao") return particaoEscolhida !== null && particaoEscolhida.bytes >= inst.minimoLinux
                                            && (casa === "" || casaFormatar || casaPodeManter);
            return false;
        case 4: return nome.trim() !== "" && utilizadorBom && senhaBoa && computadorBom;
        case 5: return true;
        }
        return false;
    }

    function pedido() {
        const r = {
            modo: modo, disco: disco,
            particao: modo === "lado" ? particaoWindows.nome : (modo === "particao" ? particao : ""),
            linux_bytes: modo === "lado" ? Math.round(linuxBytes) : 0,
            nome: nome.trim(), utilizador: utilizador, senha: senha, senha_root: senhaRoot,
            computador: computador, entrar_sem_senha: entrarSemSenha,
            idioma: idioma.id, formatos: formatos.id, modelo: modelo, teclado: teclado, variante: variante, fuso: fuso
        };
        if (modo === "particao" && casa !== "") r.home = { particao: casa, formatar: casaFormatar || !casaPodeManter };
        return JSON.stringify(r);
    }

    function seguir() {
        if (!podeSeguir()) return;
        if (passoAtual === 2) inst.aplicarTeclado(teclado, variante, modelo);
        if (passoAtual === 5) { passoAtual = 6; inst.instalar(pedido()); return; }
        passoAtual += 1;
    }

    // as descrições dos discos e das partições (na língua das janelas)
    function descDisco(d) {
        const tipo = d.removivel || d.ligacao === "usb" ? t("Pen ou disco externo") : t("Disco interno");
        const n = d.particoes.length;
        return tipo + "  ·  " + d.nome + (d.windows ? "  ·  " + t("tem Windows") : "")
             + "  ·  " + (n === 0 ? t("vazio") : n === 1 ? t("1 partição") : t("%1 partições").arg(n));
    }
    function descParticao(p) {
        return (p.windows === true ? "Windows" : p.windows === "cifrado" ? t("Windows cifrado (BitLocker)")
                : p.esp ? t("Partição EFI") : (p.fs || t("sem formato"))) + (p.rotulo ? "  ·  «" + p.rotulo + "»" : "");
    }

    Connections {
        target: inst
        function onMudou() {
            if (janela.passoAtual === 6 && !inst.ocupado && (inst.feito || inst.erro !== "")) janela.passoAtual = 7;
            // a primeira vez que o Windows fica medido: metade do espaço livre para cada lado
            if (janela.modo === "lado" && janela.winAtual > 0 && (janela.linuxBytes < inst.minimoLinux || janela.linuxBytes > janela.linuxMax))
                janela.linuxBytes = Math.max(inst.minimoLinux, Math.min(janela.linuxMax, janela.linuxMax / 2));
        }
        function onFusoDetetado(z) { if (!janela.fusoMexido) { janela.fuso = z; janela.fusoDoIp = true } }
    }
    Component.onCompleted: escolherLingua(idioma)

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
        radius: height / 2
        opacity: ativo ? 1 : 0.4
        color: principal ? (perigoso ? janela.perigo : (ra.pressed ? "#7a4fe6" : janela.destaqueForte))
                         : (ra.containsMouse && ativo ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.09))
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

    // uma linha que se escolhe
    component Linha: Rectangle {
        id: l
        property string titulo: ""
        property string detalhe: ""
        property string direita: ""
        property bool escolhida: false
        property bool desativada: false
        property bool vermelha: false
        property bool compacta: false
        signal clicada()
        width: ListView.view ? ListView.view.width : parent.width
        implicitHeight: compacta ? 40 : (detalhe !== "" ? 60 : 46)
        radius: 10
        opacity: desativada ? 0.42 : 1
        color: escolhida ? Qt.rgba(0.66, 0.55, 1, 0.24) : (ma.containsMouse && !desativada ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
        border.width: escolhida ? 1 : 0
        border.color: Qt.rgba(0.75, 0.65, 1, 0.7)
        Rectangle {
            id: bola
            width: 16; height: 16; radius: 8
            anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
            color: "transparent"
            border.width: 2; border.color: l.escolhida ? (l.vermelha ? janela.perigo : janela.destaque) : Qt.rgba(1, 1, 1, 0.38)
            Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 4; visible: l.escolhida
                        color: l.vermelha ? janela.perigo : janela.destaque }
        }
        Column {
            anchors.left: bola.right; anchors.leftMargin: 12
            anchors.right: dir.left; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text { text: l.titulo; color: janela.texto; font.pixelSize: l.compacta ? 14 : 15; elide: Text.ElideRight; width: parent.width }
            Text { text: l.detalhe; visible: l.detalhe !== ""; color: l.vermelha && l.escolhida ? janela.perigo : janela.suave
                   font.pixelSize: 12; elide: Text.ElideRight; width: parent.width }
        }
        Text { id: dir; text: l.direita; color: janela.suave; font.pixelSize: 13
               anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter }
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
        property alias entrada: entrada
        signal mexido()
        spacing: 6
        Layout.alignment: Qt.AlignTop
        Text { text: c.rotulo; color: janela.suave; font.pixelSize: 13; visible: c.rotulo !== "" }
        TextField {
            id: entrada
            width: c.width
            height: 44
            color: janela.texto
            font.pixelSize: 15
            leftPadding: 14; rightPadding: 14
            selectByMouse: true
            selectionColor: janela.destaqueForte
            placeholderTextColor: janela.fraco
            onTextEdited: c.mexido()
            background: Rectangle {
                radius: 12
                color: Qt.rgba(0, 0, 0, 0.28)
                border.width: entrada.activeFocus ? 2 : 1
                border.color: c.mau ? janela.perigo : (entrada.activeFocus ? janela.destaque : janela.borda)
            }
        }
        Text { text: c.ajuda; visible: c.ajuda !== ""; color: c.mau ? janela.perigo : janela.fraco; font.pixelSize: 12
               width: c.width; wrapMode: Text.WordWrap }
    }

    // um botão que abre uma lista para escolher (com procura): formatos, modelo do teclado
    component Escolha: Column {
        id: e
        property string rotulo: ""
        property string valor: ""
        property var modelo: []
        property string atual: ""
        signal escolhido(var item)
        spacing: 6
        Text { text: e.rotulo; color: janela.suave; font.pixelSize: 13 }
        Rectangle {
            width: e.width; height: 44; radius: 12
            color: mae.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.28)
            border.width: 1; border.color: janela.borda
            Text { anchors.left: parent.left; anchors.leftMargin: 14; anchors.right: seta.left; anchors.rightMargin: 8
                   anchors.verticalCenter: parent.verticalCenter; text: e.valor; color: janela.texto; elide: Text.ElideRight }
            Text { id: seta; text: "⌄"; color: janela.suave; font.pixelSize: 18
                   anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter }
            MouseArea { id: mae; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { procuraE.texto = ""; lista.open(); procuraE.entrada.forceActiveFocus() } }
        }
        Popup {
            id: lista
            parent: Overlay.overlay
            modal: true
            x: (janela.width - width) / 2; y: (janela.height - height) / 2
            width: Math.min(560, janela.width - 80); height: Math.min(560, janela.height - 80)
            padding: 18
            background: Rectangle { radius: 18; color: "#3a1638"; border.width: 1; border.color: janela.borda }
            Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.45) }
            ColumnLayout {
                anchors.fill: parent
                spacing: 10
                Text { text: e.rotulo; color: janela.texto; font.pixelSize: 18; font.weight: Font.DemiBold }
                Campo { id: procuraE; Layout.fillWidth: true; dica: janela.t("Procurar…") }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 2
                    model: { const q = inst.procuraDe(procuraE.texto); return q === "" ? e.modelo : e.modelo.filter(x => (x.procura || x.nome.toLowerCase()).indexOf(q) >= 0) }
                    delegate: Linha { required property var modelData; compacta: true; titulo: modelData.nome
                                      escolhida: modelData.id === e.atual
                                      onClicada: { e.escolhido(modelData); lista.close() } }
                    ScrollBar.vertical: ScrollBar {}
                }
            }
        }
    }

    component Barra: Item {
        id: br
        property real valor: -1
        implicitHeight: 8
        clip: true
        Rectangle { anchors.fill: parent; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.14) }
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

    // o disco como uma barra de partições (antes / depois)
    component BarraDisco: Column {
        id: bd
        property string rotulo: ""
        property var partes: []       // [{nome, bytes, tipo: carinae|windows|efi|casa|outra}]
        spacing: 5
        readonly property real total: { let s = 0; for (let p of partes) s += Math.max(0, p.bytes); return s || 1 }
        function cor(tipo) {
            return tipo === "carinae" ? janela.destaqueForte : tipo === "windows" ? "#4f8cf0" : tipo === "efi" ? "#8a8296"
                 : tipo === "casa" ? "#36b39a" : Qt.rgba(1, 1, 1, 0.30)
        }
        Text { text: bd.rotulo; color: janela.suave; font.pixelSize: 12 }
        Row {
            width: bd.width; height: 30; spacing: 2
            Repeater {
                model: bd.partes
                delegate: Rectangle {
                    required property var modelData
                    width: Math.max(6, (bd.width - 2 * (bd.partes.length - 1)) * Math.max(0, modelData.bytes) / bd.total)
                    height: 30; radius: 6
                    color: bd.cor(modelData.tipo)
                    Text { anchors.centerIn: parent; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter
                           elide: Text.ElideRight; color: "white"; font.pixelSize: 11; visible: parent.width > 46
                           text: modelData.nome }
                }
            }
        }
    }

    // o desenho do teclado (três camadas por tecla: normal, Shift e AltGr)
    component DesenhoTeclado: Item {
        id: dt
        property var linhas: []
        readonly property real u: Math.min(44, width / 15.4)
        implicitHeight: u * 5 + 18
        readonly property var recuo: [0, 1.5, 1.8, 1.25]
        readonly property var antes: ["", "⇥", "⇪", "⇧"]
        readonly property var depois: ["⌫", "⏎", "", "⇧"]
        Rectangle { anchors.fill: parent; radius: 14; color: Qt.rgba(0, 0, 0, 0.26); border.width: 1; border.color: janela.borda }
        Column {
            anchors.centerIn: parent
            spacing: dt.u * 0.12
            Repeater {
                model: dt.linhas
                delegate: Row {
                    id: fila
                    required property var modelData
                    required property int index
                    spacing: dt.u * 0.12
                    Rectangle {   // Tab, Caps, Shift
                        visible: fila.index > 0
                        width: dt.u * dt.recuo[fila.index] - dt.u * 0.12; height: dt.u; radius: 7
                        color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                        Text { anchors.centerIn: parent; text: dt.antes[fila.index]; color: janela.fraco; font.pixelSize: dt.u * 0.36 }
                    }
                    Repeater {
                        model: fila.modelData
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool letra: modelData.n !== "" && modelData.s === modelData.n.toUpperCase() && modelData.n !== modelData.s
                            width: dt.u; height: dt.u; radius: 7
                            color: Qt.rgba(1, 1, 1, 0.11); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.17)
                            Text { anchors.centerIn: parent; text: parent.letra ? modelData.s : modelData.n
                                   color: janela.texto; font.pixelSize: dt.u * 0.40 }
                            Text { visible: !parent.letra && modelData.s !== "" && modelData.s !== modelData.n
                                   anchors.left: parent.left; anchors.top: parent.top; anchors.margins: dt.u * 0.08
                                   text: modelData.s; color: janela.suave; font.pixelSize: dt.u * 0.26 }
                            Text { visible: modelData.a !== "" && modelData.a !== modelData.n && modelData.a !== modelData.s
                                   anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: dt.u * 0.08
                                   text: modelData.a; color: janela.destaque; font.pixelSize: dt.u * 0.26 }
                        }
                    }
                    Rectangle {   // Backspace, Enter, Shift
                        visible: dt.depois[fila.index] !== ""
                        width: dt.u * 1.6; height: dt.u; radius: 7
                        color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                        Text { anchors.centerIn: parent; text: dt.depois[fila.index]; color: janela.fraco; font.pixelSize: dt.u * 0.36 }
                    }
                }
            }
            Rectangle {   // a barra de espaço
                anchors.horizontalCenter: parent.horizontalCenter
                width: dt.u * 6.2; height: dt.u * 0.8; radius: 7
                color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
            }
        }
    }

    component Titulo: Column {
        property string texto: ""
        property string sub: ""
        spacing: 6
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        Text { text: parent.texto; color: janela.texto; font.pixelSize: 28; font.weight: Font.DemiBold
               width: parent.width; wrapMode: Text.WordWrap }
        Text { text: parent.sub; visible: parent.sub !== ""; color: janela.suave; font.pixelSize: 14
               width: parent.width; wrapMode: Text.WordWrap }
    }

    // ---- o fundo: o papel de parede principal do CarinaeOS (o Lago), com um véu para o texto se ler -------------
    Rectangle {
        anchors.fill: parent
        gradient: Gradient { GradientStop { position: 0; color: "#4b1a46" } GradientStop { position: 1; color: "#2a0f2a" } }
    }
    Image {
        anchors.fill: parent
        source: papel
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(2560, 1440)
        asynchronous: true
        visible: papel !== ""
    }
    Rectangle {   // o véu: mais escuro à esquerda (os passos) e atrás do cartão
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(0.10, 0.03, 0.10, 0.78) }
            GradientStop { position: 0.35; color: Qt.rgba(0.10, 0.03, 0.10, 0.52) }
            GradientStop { position: 1; color: Qt.rgba(0.10, 0.03, 0.10, 0.40) }
        }
    }

    // ---- à esquerda: a marca e os passos --------------------------------------------------------------------
    Column {
        id: lado
        anchors.left: parent.left; anchors.leftMargin: Math.max(36, janela.width * 0.04)
        anchors.verticalCenter: parent.verticalCenter
        width: 220
        spacing: 34
        Row {
            spacing: 14
            Image { source: marca + "/logo.svg"; sourceSize: Qt.size(96, 96); width: 46; height: 46 }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "CarinaeOS"; color: janela.texto; font.pixelSize: 22; font.weight: Font.DemiBold }
                Text { text: janela.t("Instalação"); color: janela.suave; font.pixelSize: 13 }
            }
        }
        Column {
            spacing: 4
            Repeater {
                model: janela.nomesPassos
                delegate: Item {
                    required property string modelData
                    required property int index
                    width: 220; height: 36
                    readonly property bool feito: index < janela.passoAtual
                    readonly property bool agora: index === janela.passoAtual
                    Rectangle {
                        id: ponto
                        width: 24; height: 24; radius: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: parent.agora ? janela.destaqueForte : (parent.feito ? Qt.rgba(0.66, 0.55, 1, 0.32) : "transparent")
                        border.width: parent.agora || parent.feito ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.32)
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
        x: Math.max(lado.x + lado.width + 40, (janela.width - width) / 2 + 70)
        width: Math.min(960, janela.width - (lado.x + lado.width + 40) - 40)
        height: Math.min(800, janela.height - 56)
        radius: 20
        color: Qt.rgba(0.17, 0.06, 0.17, 0.80)
        border.width: 1; border.color: janela.borda

        StackLayout {
            id: paginas
            anchors.fill: parent
            anchors.margins: 36
            anchors.bottomMargin: 36 + 46 + 24
            currentIndex: janela.passoAtual

            // 0 — boas-vindas: a língua e os requisitos ------------------------------------------------------
            ColumnLayout {
                spacing: 0
                Titulo { texto: janela.t("Bem-vindo ao CarinaeOS"); sub: janela.t("Escolha a língua. O teclado, o fuso e os formatos acompanham-na; pode mudá-los a seguir.") }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 24
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        spacing: 8
                        Campo { id: procuraLingua; Layout.fillWidth: true; dica: janela.t("Procurar uma língua…") }
                        ListView {
                            id: listaLinguas
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 2
                            model: { const q = inst.procuraDe(procuraLingua.texto); return q === "" ? inst.linguas : inst.linguas.filter(x => x.procura.indexOf(q) >= 0) }
                            delegate: Linha { required property var modelData; compacta: true
                                              titulo: modelData.nome; escolhida: janela.idioma.id === modelData.id
                                              onClicada: janela.escolherLingua(modelData) }
                            ScrollBar.vertical: ScrollBar {}
                            Component.onCompleted: { for (let i = 0; i < inst.linguas.length; i++) if (inst.linguas[i].id === janela.idioma.id) { positionViewAtIndex(i, ListView.Center); break } }
                        }
                    }
                    // requisitos (como o Calamares): o que é preciso e o que convém
                    Rectangle {
                        Layout.preferredWidth: 300; Layout.fillHeight: true
                        radius: 14; color: Qt.rgba(0, 0, 0, 0.22); border.width: 1; border.color: janela.borda
                        Column {
                            anchors.fill: parent; anchors.margins: 18
                            spacing: 14
                            Text { text: janela.t("Este computador"); color: janela.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Repeater {
                                model: [
                                    { estado: inst.memoria >= 4e9 ? 2 : inst.memoria >= 1.9e9 ? 1 : 0,
                                      titulo: janela.t("Memória: %1").arg(inst.legivel(inst.memoria)),
                                      nota: inst.memoria >= 4e9 ? "" : janela.t("Recomendado: 4 GB ou mais.") },
                                    { estado: inst.discos.length === 0 ? (inst.ocupado ? -1 : 0) : (janela.maiorDisco >= inst.minimoLinux ? 2 : 0),
                                      titulo: janela.t("Espaço: pelo menos %1").arg(inst.legivel(inst.minimoLinux)),
                                      nota: inst.discos.length === 0 && !inst.ocupado ? janela.t("Nenhum disco encontrado.") : "" },
                                    { estado: inst.corrente === 0 ? 1 : 2,
                                      titulo: inst.corrente === 0 ? janela.t("Só com a bateria") : janela.t("Ligado à corrente"),
                                      nota: inst.corrente === 0 ? janela.t("Ligue o carregador antes de instalar.") : "" },
                                    { estado: !inst.internetVerificada ? -1 : inst.internet ? 2 : 1,
                                      titulo: inst.internet ? janela.t("Ligado à internet") : janela.t("Sem internet"),
                                      nota: inst.internetVerificada && !inst.internet ? janela.t("Não faz falta: o CarinaeOS instala-se sem internet.") : "" },
                                    { estado: 2, titulo: inst.uefi ? janela.t("Arranque UEFI") : janela.t("Arranque BIOS (Legacy)"), nota: "" }
                                ]
                                delegate: Row {
                                    required property var modelData
                                    spacing: 10
                                    width: parent.width
                                    Text { text: modelData.estado === 2 ? "✓" : modelData.estado === 1 ? "!" : modelData.estado === 0 ? "✕" : "…"
                                           color: modelData.estado === 2 ? janela.bom : modelData.estado === 1 ? janela.aviso : modelData.estado === 0 ? janela.perigo : janela.suave
                                           font.pixelSize: 15; font.weight: Font.Bold; width: 16 }
                                    Column {
                                        width: parent.width - 26
                                        spacing: 2
                                        Text { text: modelData.titulo; color: janela.texto; font.pixelSize: 14; width: parent.width; wrapMode: Text.WordWrap }
                                        Text { text: modelData.nota; visible: modelData.nota !== ""; color: janela.suave; font.pixelSize: 12
                                               width: parent.width; wrapMode: Text.WordWrap }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 1 — localização: o mapa, o fuso e os formatos --------------------------------------------------
            ColumnLayout {
                spacing: 10
                Titulo {
                    property var f: janela.fusoInfo(janela.fuso)
                    texto: janela.t("Onde está?")
                    sub: f ? janela.t("%1, %2 — agora são %3 (%4)").arg(f.cidade).arg(f.pais).arg(relogio.hora).arg(f.utc)
                             + (janela.fusoDoIp && !janela.fusoMexido ? "  ·  " + janela.t("detetado pela internet") : "")
                           : janela.t("Clique no mapa ou procure a sua cidade.")
                    Timer { id: relogio; property string hora: inst.horaEm(janela.fuso); interval: 10000; running: true; repeat: true
                            onTriggered: hora = inst.horaEm(janela.fuso) }
                    Connections { target: janela; function onFusoChanged() { relogio.hora = inst.horaEm(janela.fuso) } }
                }
                Item {
                    id: mapaCaixa
                    Layout.fillWidth: true
                    Layout.preferredHeight: width * 710 / 1800
                    readonly property real latMax: 84
                    readonly property real latMin: -58
                    function px(lon) { return (lon + 180) / 360 * width }
                    function py(lat) { return (latMax - lat) / (latMax - latMin) * height }
                    Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(0, 0, 0, 0.22) }
                    Image { anchors.fill: parent; source: "mapa.svg"; sourceSize: Qt.size(1800, 710); smooth: true }
                    Repeater {   // todas as cidades com fuso, discretas
                        model: inst.listaFusos
                        delegate: Rectangle { required property var modelData; width: 3; height: 3; radius: 1.5
                                              x: mapaCaixa.px(modelData.lon) - 1.5; y: mapaCaixa.py(modelData.lat) - 1.5
                                              color: Qt.rgba(1, 1, 1, 0.38) }
                    }
                    Item {   // a escolhida
                        id: pino
                        property var f: janela.fusoInfo(janela.fuso)
                        visible: f !== null
                        x: f ? mapaCaixa.px(f.lon) : 0; y: f ? mapaCaixa.py(f.lat) : 0
                        Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: janela.destaqueForte; opacity: 0.35
                            SequentialAnimation on scale { loops: Animation.Infinite
                                NumberAnimation { from: 0.6; to: 1.4; duration: 1200; easing.type: Easing.OutQuad }
                                NumberAnimation { from: 1.4; to: 0.6; duration: 0 } } }
                        Rectangle { anchors.centerIn: parent; width: 11; height: 11; radius: 6; color: "white"; border.width: 3; border.color: janela.destaqueForte }
                        Rectangle {
                            x: pino.x > mapaCaixa.width - 160 ? -width - 12 : 12; y: -30
                            width: etiqueta.implicitWidth + 16; height: 24; radius: 8; color: "#2a0f2a"; opacity: 0.92
                            Text { id: etiqueta; anchors.centerIn: parent; text: pino.f ? pino.f.cidade : ""; color: "white"; font.pixelSize: 12 }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (r) => {
                            const lon = r.x / width * 360 - 180
                            const lat = mapaCaixa.latMax - r.y / height * (mapaCaixa.latMax - mapaCaixa.latMin)
                            const z = inst.fusoPerto(lon, lat)
                            if (z) { janela.fuso = z; janela.fusoMexido = true }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 20
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        spacing: 6
                        Campo { id: procuraFuso; Layout.fillWidth: true; rotulo: janela.t("Fuso horário"); dica: janela.t("Procurar uma cidade ou país…") }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 60
                            clip: true; spacing: 2
                            model: { const q = inst.procuraDe(procuraFuso.texto); return q === "" ? [] : inst.listaFusos.filter(x => x.procura.indexOf(q) >= 0) }
                            delegate: Linha { required property var modelData; compacta: true
                                              titulo: modelData.cidade + "  ·  " + modelData.pais; direita: modelData.utc
                                              escolhida: janela.fuso === modelData.id
                                              onClicada: { janela.fuso = modelData.id; janela.fusoMexido = true; procuraFuso.texto = "" } }
                            ScrollBar.vertical: ScrollBar {}
                        }
                    }
                    Column {
                        Layout.preferredWidth: 330; Layout.alignment: Qt.AlignTop
                        spacing: 8
                        Escolha {
                            width: parent.width
                            rotulo: janela.t("Números, datas e moeda")
                            valor: janela.formatos.nome
                            modelo: inst.linguas
                            atual: janela.formatos.id
                            onEscolhido: (x) => { janela.formatos = x; janela.formatosMexidos = true }
                        }
                        Text { property string ex: inst.exemploFormatos(janela.formatos.id)
                               text: ex !== "" ? janela.t("Exemplo: %1").arg(ex) : ""
                               color: janela.fraco; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                    }
                }
            }

            // 2 — teclado ---------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 10
                Titulo { texto: janela.t("O teclado"); sub: janela.t("Muda já neste ecrã: experimente na caixa de baixo antes de escrever a senha.") }
                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 18
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
                        spacing: 6
                        Campo { id: procuraTeclado; Layout.fillWidth: true; rotulo: janela.t("Disposição"); dica: janela.t("Procurar…") }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 2
                            model: { const q = inst.procuraDe(procuraTeclado.texto); return q === "" ? inst.disposicoes : inst.disposicoes.filter(x => x.procura.indexOf(q) >= 0) }
                            delegate: Linha { required property var modelData; compacta: true; titulo: modelData.nome; direita: modelData.id
                                              escolhida: janela.teclado === modelData.id
                                              onClicada: janela.escolherTeclado(modelData.id, "", janela.modelo) }
                            ScrollBar.vertical: ScrollBar {}
                            onVisibleChanged: if (visible) { for (let i = 0; i < count; i++) if (model[i].id === janela.teclado) { positionViewAtIndex(i, ListView.Beginning); break } }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
                        spacing: 6
                        Text { text: janela.t("Variante"); color: janela.suave; font.pixelSize: 13 }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            clip: true; spacing: 2
                            model: [{ id: "", nome: janela.t("Normal") }].concat(inst.variantes[janela.teclado] || [])
                            delegate: Linha { required property var modelData; compacta: true; titulo: modelData.nome
                                              escolhida: janela.variante === modelData.id
                                              onClicada: janela.escolherTeclado(janela.teclado, modelData.id, janela.modelo) }
                            ScrollBar.vertical: ScrollBar {}
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18
                    Escolha {
                        Layout.preferredWidth: 300
                        rotulo: janela.t("Modelo")
                        valor: janela.nomeModelo(janela.modelo)
                        modelo: inst.modelos
                        atual: janela.modelo
                        onEscolhido: (x) => janela.escolherTeclado(janela.teclado, janela.variante, x.id)
                    }
                    Campo { Layout.fillWidth: true; rotulo: janela.t("Experimentar"); dica: janela.t("Escreva aqui para experimentar o teclado") }
                }
                DesenhoTeclado {
                    Layout.fillWidth: true
                    linhas: inst.desenhoTeclado(janela.teclado, janela.variante, janela.modelo)
                }
            }

            // 3 — disco -----------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Titulo { texto: janela.t("Onde instalar"); Layout.fillWidth: true
                             sub: inst.ocupado && inst.discos.length === 0 ? janela.t("A procurar os discos…")
                                : inst.discos.length === 0 ? janela.t("Não encontrei nenhum disco com pelo menos 8 GB. Ligue um e carregue em Atualizar.")
                                : janela.t("Escolha o disco e como o CarinaeOS fica nele.") }
                    Botao { texto: janela.t("Atualizar"); implicitHeight: 38; Layout.alignment: Qt.AlignTop; ativo: !inst.ocupado
                            onClicado: { janela.disco = ""; janela.modo = ""; inst.listarDiscos() } }
                }
                Barra { Layout.fillWidth: true; visible: inst.ocupado && inst.discos.length === 0; valor: -1 }

                Flickable {
                    id: rolarDisco
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    contentHeight: colDisco.implicitHeight
                    ScrollBar.vertical: ScrollBar {}
                    function aoFundo() { contentY = Math.max(0, contentHeight - height) }
                    onContentHeightChanged: if (janela.modo === "lado" || janela.modo === "particao") aoFundo()
                    Connections { target: janela; function onModoChanged() { Qt.callLater(rolarDisco.aoFundo) } }
                    Behavior on contentY { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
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
                                detalhe: janela.descDisco(modelData)
                                direita: modelData.tamanhoTexto
                                escolhida: janela.disco === modelData.nome
                                onClicada: {
                                    janela.disco = modelData.nome
                                    janela.particao = ""; janela.casa = ""
                                    janela.modo = modelData.windows ? "lado" : "disco"
                                    if (modelData.windows) janela.medirWindowsAgora()
                                }
                            }
                        }

                        Item { width: 1; height: 14; visible: janela.discoEscolhido !== null }
                        Text { visible: janela.discoEscolhido !== null; text: janela.t("Como?"); color: janela.suave; font.pixelSize: 13; bottomPadding: 4 }

                        Linha {
                            visible: janela.discoEscolhido !== null && janela.particaoWindows !== null
                            width: colDisco.width
                            titulo: janela.t("Ao lado do Windows")
                            detalhe: janela.t("O Windows fica, mais pequeno. Ao ligar o computador escolhe qual quer usar.")
                            escolhida: janela.modo === "lado"
                            onClicada: { janela.modo = "lado"; janela.medirWindowsAgora() }
                        }
                        Linha {
                            visible: janela.discoEscolhido !== null
                            width: colDisco.width
                            titulo: janela.t("Apagar o disco inteiro")
                            detalhe: janela.modo === "disco" ? janela.t("Tudo o que está neste disco é apagado.") : janela.t("Só o CarinaeOS fica neste disco.")
                            vermelha: true
                            desativada: janela.discoEscolhido !== null && janela.discoEscolhido.bytes < inst.minimoLinux
                            escolhida: janela.modo === "disco"
                            onClicada: janela.modo = "disco"
                        }
                        Linha {
                            visible: janela.discoEscolhido !== null && janela.discoEscolhido.particoes.length > 0
                            width: colDisco.width
                            titulo: janela.t("Numa partição que eu escolho")
                            detalhe: janela.t("Só a partição escolhida é apagada; pode pôr a pasta pessoal noutra.")
                            escolhida: janela.modo === "particao"
                            onClicada: janela.modo = "particao"
                        }

                        // ao lado do Windows: a régua
                        Column {
                            visible: janela.modo === "lado"
                            width: colDisco.width
                            topPadding: 16
                            spacing: 10
                            Text {
                                visible: inst.ocupado || !inst.windows.atual
                                text: inst.erro !== "" ? inst.erro : janela.t("A medir o Windows…")
                                color: inst.erro !== "" ? janela.perigo : janela.suave
                                width: parent.width; wrapMode: Text.WordWrap
                            }
                            Text {
                                visible: !inst.ocupado && inst.windows.atual > 0 && !janela.cabeAoLado
                                text: janela.t("O Windows não tem espaço livre que chegue: o CarinaeOS precisa de pelo menos %1. Liberte espaço no Windows ou escolha outro modo.").arg(inst.legivel(inst.minimoLinux))
                                color: janela.perigo; width: parent.width; wrapMode: Text.WordWrap
                            }
                            Slider {
                                id: regua
                                visible: !inst.ocupado && inst.windows.atual > 0 && janela.cabeAoLado
                                width: parent.width
                                from: inst.minimoLinux; to: Math.max(inst.minimoLinux, janela.linuxMax)
                                value: janela.linuxBytes
                                onMoved: janela.linuxBytes = value
                                background: Rectangle { x: regua.leftPadding; y: regua.topPadding + regua.availableHeight / 2 - 2
                                    width: regua.availableWidth; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.18) }
                                handle: Rectangle { x: regua.leftPadding + regua.visualPosition * (regua.availableWidth - width)
                                    y: regua.topPadding + regua.availableHeight / 2 - height / 2
                                    width: 22; height: 22; radius: 11; color: "white"; border.width: 4; border.color: janela.destaqueForte }
                            }
                            Text {
                                visible: regua.visible
                                text: janela.t("Arraste para dividir: o Windows fica com %1 e o CarinaeOS com %2. O Windows não perde nenhum ficheiro.")
                                      .arg(inst.legivel(janela.winAtual - janela.linuxBytes)).arg(inst.legivel(janela.linuxBytes))
                                color: janela.suave; font.pixelSize: 13; width: parent.width; wrapMode: Text.WordWrap
                            }
                        }

                        // numa partição: qual, e a pasta pessoal
                        Column {
                            visible: janela.modo === "particao" && janela.discoEscolhido !== null
                            width: colDisco.width
                            topPadding: 16
                            spacing: 4
                            Text { text: janela.t("A partição do sistema (fica só com o CarinaeOS):"); color: janela.suave; font.pixelSize: 13; bottomPadding: 4 }
                            Repeater {
                                model: janela.discoEscolhido ? janela.discoEscolhido.particoes : []
                                delegate: Linha {
                                    required property var modelData
                                    width: colDisco.width
                                    compacta: true
                                    titulo: modelData.nome + "  ·  " + janela.descParticao(modelData) + (modelData.bytes < inst.minimoLinux ? "  ·  " + janela.t("pequena demais") : "")
                                    direita: modelData.tamanhoTexto
                                    vermelha: true
                                    desativada: modelData.esp || modelData.bytes < inst.minimoLinux
                                    escolhida: janela.particao === modelData.nome
                                    onClicada: { janela.particao = modelData.nome; if (janela.casa === modelData.nome) janela.casa = "" }
                                }
                            }
                            Text { visible: janela.particao !== ""; text: janela.t("A pasta pessoal (/home):"); color: janela.suave; font.pixelSize: 13; topPadding: 12; bottomPadding: 4 }
                            Linha {
                                visible: janela.particao !== ""
                                width: colDisco.width; compacta: true
                                titulo: janela.t("Na mesma partição do sistema")
                                escolhida: janela.casa === ""
                                onClicada: janela.casa = ""
                            }
                            Repeater {
                                model: janela.particao !== "" && janela.discoEscolhido ? janela.discoEscolhido.particoes.filter(p => p.nome !== janela.particao && !p.esp && p.windows !== true && p.windows !== "cifrado" && p.bytes >= 1e9) : []
                                delegate: Linha {
                                    required property var modelData
                                    width: colDisco.width; compacta: true
                                    titulo: modelData.nome + "  ·  " + janela.descParticao(modelData)
                                    direita: modelData.tamanhoTexto
                                    escolhida: janela.casa === modelData.nome
                                    onClicada: { janela.casa = modelData.nome; janela.casaFormatar = !(["ext4", "ext3", "btrfs", "xfs"].indexOf(modelData.fs) >= 0) }
                                }
                            }
                            Row {
                                visible: janela.casa !== ""
                                spacing: 10; topPadding: 8
                                CheckBox {
                                    id: formatarCasa
                                    checked: janela.casaFormatar || !janela.casaPodeManter
                                    enabled: janela.casaPodeManter
                                    onToggled: janela.casaFormatar = checked
                                    indicator: Rectangle {
                                        implicitWidth: 22; implicitHeight: 22; radius: 6
                                        x: formatarCasa.leftPadding; y: (formatarCasa.height - height) / 2
                                        color: formatarCasa.checked ? janela.perigo : "transparent"
                                        border.width: 2; border.color: formatarCasa.checked ? janela.perigo : Qt.rgba(1, 1, 1, 0.45)
                                        opacity: formatarCasa.enabled ? 1 : 0.6
                                        Text { anchors.centerIn: parent; text: "✓"; visible: formatarCasa.checked; color: "#2a0f2a"; font.pixelSize: 14; font.weight: Font.Bold }
                                    }
                                }
                                Text { anchors.verticalCenter: parent.verticalCenter; width: colDisco.width - 60; wrapMode: Text.WordWrap
                                       color: formatarCasa.checked ? janela.perigo : janela.suave; font.pixelSize: 13
                                       text: formatarCasa.checked ? janela.t("Formatar a pasta pessoal (apaga o que lá está)")
                                                                  : janela.t("Manter o que lá está (os ficheiros de uma instalação anterior ficam)") }
                            }
                        }

                        // o antes e o depois
                        Column {
                            visible: janela.podeAntesDepois
                            width: colDisco.width
                            topPadding: 18
                            spacing: 10
                            BarraDisco { width: parent.width; rotulo: janela.t("Agora"); partes: janela.partesAgora() }
                            BarraDisco { width: parent.width; rotulo: janela.t("Depois de instalar"); partes: janela.partesDepois() }
                            Flow {
                                width: parent.width; spacing: 14
                                Repeater {
                                    model: [["carinae", "CarinaeOS"], ["windows", "Windows"], ["casa", janela.t("Pasta pessoal")], ["efi", "EFI"], ["outra", janela.t("Outras")]]
                                    delegate: Row { required property var modelData; spacing: 6
                                        Rectangle { width: 10; height: 10; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                                    color: modelData[0] === "carinae" ? janela.destaqueForte : modelData[0] === "windows" ? "#4f8cf0"
                                                         : modelData[0] === "efi" ? "#8a8296" : modelData[0] === "casa" ? "#36b39a" : Qt.rgba(1, 1, 1, 0.30) }
                                        Text { text: modelData[1]; color: janela.fraco; font.pixelSize: 12 } }
                                }
                            }
                        }
                    }
                }
            }

            // 4 — a conta ---------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Titulo { texto: janela.t("A sua conta"); sub: janela.t("É com ela que entra no CarinaeOS. A senha também serve para instalar programas.") }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2; columnSpacing: 20; rowSpacing: 12
                    Campo {
                        objectName: "campoNome"
                        Layout.fillWidth: true; Layout.columnSpan: 2
                        rotulo: janela.t("O seu nome")
                        onTextoChanged: {
                            janela.nome = texto;
                            if (!janela.utilizadorMexido) campoUtil.texto = inst.utilizadorDe(texto);
                        }
                    }
                    Campo {
                        id: campoUtil
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        rotulo: janela.t("Nome de utilizador")
                        mau: texto !== "" && !janela.utilizadorBom
                        ajuda: mau ? janela.t("Só minúsculas, números, - e _, a começar por uma letra.") : ""
                        onMexido: janela.utilizadorMexido = true
                        onTextoChanged: {
                            janela.utilizador = texto;
                            if (!janela.computadorMexido) campoComp.texto = texto ? texto + "-carinaeos" : "";
                        }
                    }
                    Campo {
                        id: campoComp
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        rotulo: janela.t("Nome do computador")
                        mau: texto !== "" && !janela.computadorBom
                        ajuda: mau ? janela.t("Letras, números e -, sem espaços.") : janela.t("Como aparece na rede.")
                        onMexido: janela.computadorMexido = true
                        onTextoChanged: janela.computador = texto
                    }
                    Campo {
                        objectName: "campoSenha"
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        rotulo: janela.t("Senha")
                        eco: TextInput.Password
                        mau: texto !== "" && texto.length < 4
                        ajuda: mau ? janela.t("Pelo menos 4 caracteres.") : ""
                        onTextoChanged: janela.senha = texto
                    }
                    Campo {
                        objectName: "campoSenha2"
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        rotulo: janela.t("Repita a senha")
                        eco: TextInput.Password
                        mau: texto !== "" && texto !== janela.senha
                        ajuda: mau ? janela.t("As senhas não são iguais.") : ""
                        onTextoChanged: janela.senha2 = texto
                    }
                }
                // a força da senha (como o Calamares)
                Row {
                    id: forca
                    visible: janela.senha.length > 0
                    spacing: 6
                    readonly property int f: inst.forcaSenha(janela.senha)
                    Repeater { model: 4
                        delegate: Rectangle { required property int index; width: 44; height: 5; radius: 3; anchors.verticalCenter: parent.verticalCenter
                            color: index <= forca.f ? [janela.perigo, janela.aviso, janela.bom, janela.bom][forca.f] : Qt.rgba(1, 1, 1, 0.15) } }
                    Text { text: [janela.t("Senha fraca"), janela.t("Senha razoável"), janela.t("Senha boa"), janela.t("Senha forte")][forca.f]
                           color: janela.suave; font.pixelSize: 12; leftPadding: 6 }
                }
                Repeater {
                    model: [
                        { chave: "auto", titulo: janela.t("Entrar sem senha"),
                          nota: janela.t("Ao ligar, entra logo na sua conta. A senha continua a ser pedida para instalar e mudar o sistema.") },
                        { chave: "root", titulo: janela.t("Usar a mesma senha para o administrador (root)"),
                          nota: janela.t("Sem isto, a conta root fica fechada e administra-se com a sua senha (sudo), como no CarinaeOS.") }
                    ]
                    delegate: Rectangle {
                        id: opcao
                        required property var modelData
                        readonly property bool ligado: modelData.chave === "auto" ? janela.entrarSemSenha : janela.senhaRoot
                        Layout.fillWidth: true; Layout.topMargin: 6
                        implicitHeight: notaT.implicitHeight + 40; radius: 12
                        color: Qt.rgba(1, 1, 1, 0.06)
                        Column {
                            anchors.left: parent.left; anchors.leftMargin: 16; anchors.right: interruptor.left; anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3
                            Text { text: opcao.modelData.titulo; color: janela.texto; font.pixelSize: 15 }
                            Text { id: notaT; text: opcao.modelData.nota; color: janela.suave; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                        }
                        Rectangle {
                            id: interruptor
                            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 48; height: 28; radius: 14
                            color: opcao.ligado ? janela.destaqueForte : Qt.rgba(1, 1, 1, 0.2)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Rectangle { width: 22; height: 22; radius: 11; color: "white"; y: 3
                                        x: opcao.ligado ? interruptor.width - width - 3 : 3
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (opcao.modelData.chave === "auto") janela.entrarSemSenha = !janela.entrarSemSenha; else janela.senhaRoot = !janela.senhaRoot } }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // 5 — resumo ----------------------------------------------------------------------------------------
            ColumnLayout {
                spacing: 6
                Titulo { texto: janela.t("Tudo pronto para instalar"); sub: janela.t("Confira. Até carregar em «Instalar agora» nada é mudado no computador.") }
                Repeater {
                    model: [
                        [janela.t("Língua"), janela.idioma.nome],
                        [janela.t("Formatos"), janela.formatos.nome],
                        [janela.t("Fuso horário"), (janela.fusoInfo(janela.fuso) || {cidade: janela.fuso}).cidade + "  (" + janela.fuso + ")"],
                        [janela.t("Teclado"), janela.nomeDisposicao(janela.teclado) + (janela.variante ? " — " + janela.nomeVariante(janela.teclado, janela.variante) : "") + "  ·  " + janela.nomeModelo(janela.modelo)],
                        [janela.t("Conta"), janela.nome.trim() + "  (" + janela.utilizador + ")" + (janela.entrarSemSenha ? "  ·  " + janela.t("entra sem senha") : "") + (janela.senhaRoot ? "  ·  " + janela.t("root com a mesma senha") : "")],
                        [janela.t("Computador"), janela.computador],
                        [janela.t("Disco"), janela.discoEscolhido ? janela.discoEscolhido.titulo + "  ·  " + janela.discoEscolhido.tamanhoTexto : ""],
                        [janela.t("Como"), janela.modo === "disco" ? janela.t("Apagar o disco inteiro")
                               : janela.modo === "lado" ? janela.t("Ao lado do Windows: o Windows fica com %1 e o CarinaeOS com %2").arg(inst.legivel(janela.winAtual - janela.linuxBytes)).arg(inst.legivel(janela.linuxBytes))
                               : janela.t("Na partição %1").arg(janela.particao) + (janela.casa ? "  ·  " + janela.t("pasta pessoal em %1").arg(janela.casa) + ((janela.casaFormatar || !janela.casaPodeManter) ? " (" + janela.t("formatada") + ")" : " (" + janela.t("mantida") + ")") : "")]
                    ]
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 20
                        Text { text: modelData[0]; color: janela.fraco; font.pixelSize: 13; Layout.preferredWidth: 140 }
                        Text { text: modelData[1]; color: janela.texto; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    }
                }
                Column {
                    Layout.fillWidth: true; Layout.topMargin: 12
                    visible: janela.podeAntesDepois
                    spacing: 8
                    BarraDisco { width: parent.width; rotulo: janela.t("Agora"); partes: janela.partesAgora() }
                    BarraDisco { width: parent.width; rotulo: janela.t("Depois de instalar"); partes: janela.partesDepois() }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.topMargin: 12
                    visible: janela.modo !== "lado"
                    implicitHeight: aviso.implicitHeight + 26; radius: 12
                    color: Qt.rgba(1, 0.42, 0.48, 0.14); border.width: 1; border.color: Qt.rgba(1, 0.42, 0.48, 0.5)
                    Text {
                        id: aviso
                        anchors.fill: parent; anchors.margins: 13
                        wrapMode: Text.WordWrap; color: "#ffd5da"; font.pixelSize: 14
                        text: janela.modo === "disco"
                              ? janela.t("Tudo o que está em «%1» vai ser apagado: ficheiros, fotos e outros sistemas.").arg(janela.discoEscolhido ? janela.discoEscolhido.titulo : "")
                              : janela.t("Tudo o que está na partição %1 vai ser apagado. As outras partições ficam como estão.").arg(janela.particao)
                                + ((janela.casa && (janela.casaFormatar || !janela.casaPodeManter)) ? " " + janela.t("A partição %1 (pasta pessoal) também é formatada.").arg(janela.casa) : "")
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // 6 — a instalar: a percentagem e uma apresentação do CarinaeOS ----------------------------------------
            ColumnLayout {
                spacing: 10
                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Repeater {
                        id: slides
                        model: [
                            { icone: marca + "/logo.svg", titulo: janela.t("O lançador"), texto: janela.t("O lótus da Dock abre todos os aplicativos. Também abre ao encostar o rato ao lado direito do ecrã.") },
                            { icone: inst.icone("carinaeos-comando"), titulo: janela.t("Ctrl+Espaço"), texto: janela.t("O Comando procura aplicativos, ficheiros e definições, faz contas e guarda o que copiou.") },
                            { icone: inst.icone("carinaeos-arquivos"), titulo: janela.t("Documentos"), texto: janela.t("Os seus ficheiros, discos e pastas da rede, com pastas trancadas por senha.") },
                            { icone: inst.icone("carinaeos-configuracoes"), titulo: janela.t("Configurações"), texto: janela.t("Wi-Fi, som, ecrãs, aparência, teclado e tudo o resto, num só sítio.") },
                            { icone: inst.icone("carinaeos-atualizacoes"), titulo: janela.t("Atualizações e cópias"), texto: janela.t("Antes de cada atualização fica um ponto de restauro. As cópias guardam o computador inteiro.") },
                            { icone: inst.icone("carinaeos-orbita"), titulo: janela.t("Órbita"), texto: janela.t("Navegadores, LibreOffice, jogos e muito mais, com um clique.") },
                            { icone: inst.icone("carinaeos-escudo"), titulo: janela.t("Escudo"), texto: janela.t("Bloqueia anúncios e rastreadores em todo o computador.") }
                        ]
                        delegate: Column {
                            required property var modelData
                            required property int index
                            anchors.centerIn: parent
                            width: Math.min(parent.width, 560)
                            spacing: 14
                            opacity: index === slideAtual.n ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: 600 } }
                            Image { anchors.horizontalCenter: parent.horizontalCenter; source: modelData.icone
                                    sourceSize: Qt.size(192, 192); width: 112; height: 112 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.titulo; color: janela.texto
                                   font.pixelSize: 26; font.weight: Font.DemiBold }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                   text: modelData.texto; color: janela.suave; font.pixelSize: 15 }
                        }
                    }
                    QtObject { id: slideAtual; property int n: 0 }
                    Timer { interval: 8000; running: janela.passoAtual === 6; repeat: true; onTriggered: slideAtual.n = (slideAtual.n + 1) % slides.count }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: Math.round(Math.max(0, inst.progresso) * 100) + " %"; color: janela.texto; font.pixelSize: 30; font.weight: Font.Light }
                    Text { Layout.fillWidth: true; Layout.leftMargin: 14; text: Tr.passo(inst.passo, janela.ui)
                           color: janela.suave; font.pixelSize: 14; elide: Text.ElideRight }
                }
                Barra { Layout.fillWidth: true; implicitHeight: 10; valor: inst.progresso }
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
                    text: inst.feito ? janela.t("O CarinaeOS está instalado") : janela.t("A instalação parou")
                    color: inst.feito ? janela.texto : janela.perigo; font.pixelSize: 30; font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true; Layout.leftMargin: 40; Layout.rightMargin: 40
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    color: janela.suave; font.pixelSize: 15
                    text: inst.feito
                          ? janela.t("Reinicie e tire a pen quando o ecrã ficar preto.") + ((inst.resultado.outros || []).length
                              ? " " + janela.t("No arranque pode escolher entre o CarinaeOS e %1.").arg(inst.resultado.outros.join(", ")) : "")
                          : inst.erro + "\n\n" + janela.t("O registo completo está em /var/log/carinaeos-instalador.log.")
                }
                Item { Layout.fillHeight: true }
            }
        }

        // os botões de baixo
        RowLayout {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: 36
            spacing: 12
            visible: janela.passoAtual !== 6
            Botao {
                visible: janela.passoAtual > 0 && janela.passoAtual < 6
                texto: janela.t("Voltar")
                onClicado: janela.passoAtual -= 1
            }
            Botao {
                visible: janela.passoAtual === 7 && !inst.feito
                texto: janela.t("Voltar ao resumo")
                onClicado: janela.passoAtual = 5
            }
            Botao {
                visible: janela.passoAtual === 0 || janela.passoAtual === 7
                texto: janela.passoAtual === 7 && inst.feito ? janela.t("Continuar a experimentar") : janela.t("Sair")
                onClicado: inst.sair()
            }
            Item { Layout.fillWidth: true }
            Botao {
                visible: janela.passoAtual < 7
                principal: true
                perigoso: janela.passoAtual === 5 && janela.modo !== "lado"
                texto: janela.passoAtual === 5 ? janela.t("Instalar agora") : janela.t("Continuar")
                ativo: janela.podeSeguir()
                onClicado: janela.seguir()
            }
            Botao {
                visible: janela.passoAtual === 7 && inst.feito
                principal: true
                texto: janela.t("Reiniciar agora")
                onClicado: inst.reiniciar()
            }
        }
    }

    // ---- o antes e o depois do disco ---------------------------------------------------------------------------
    readonly property bool podeAntesDepois: discoEscolhido !== null && (modo === "disco" || (modo === "lado" && winAtual > 0 && cabeAoLado) || (modo === "particao" && particao !== ""))
    function tipoDe(p) { return p.windows === true || p.windows === "cifrado" ? "windows" : p.esp ? "efi" : "outra" }
    function partesAgora() {
        if (!discoEscolhido) return [];
        if (discoEscolhido.particoes.length === 0) return [{ nome: t("vazio"), bytes: discoEscolhido.bytes, tipo: "outra" }];
        return discoEscolhido.particoes.map(p => ({ nome: p.nome + " " + p.tamanhoTexto, bytes: p.bytes, tipo: tipoDe(p) }));
    }
    function partesDepois() {
        if (!discoEscolhido) return [];
        const total = discoEscolhido.bytes;
        if (modo === "disco") {
            const efi = inst.uefi ? 512 * 1024 * 1024 : 1024 * 1024;
            return [{ nome: inst.uefi ? "EFI" : "BIOS", bytes: efi, tipo: "efi" },
                    { nome: "CarinaeOS " + inst.legivel(total - efi), bytes: total - efi, tipo: "carinae" }];
        }
        const r = [];
        for (let p of discoEscolhido.particoes) {
            if (modo === "lado" && particaoWindows && p.nome === particaoWindows.nome) {
                r.push({ nome: "Windows " + inst.legivel(p.bytes - linuxBytes), bytes: p.bytes - linuxBytes, tipo: "windows" });
                r.push({ nome: "CarinaeOS " + inst.legivel(linuxBytes), bytes: linuxBytes, tipo: "carinae" });
            } else if (modo === "particao" && p.nome === particao) {
                r.push({ nome: "CarinaeOS " + p.tamanhoTexto, bytes: p.bytes, tipo: "carinae" });
            } else if (modo === "particao" && p.nome === casa) {
                r.push({ nome: t("Pasta pessoal") + " " + p.tamanhoTexto, bytes: p.bytes, tipo: "casa" });
            } else {
                r.push({ nome: p.nome + " " + p.tamanhoTexto, bytes: p.bytes, tipo: tipoDe(p) });
            }
        }
        return r;
    }

    function medirWindowsAgora() {
        const w = particaoWindows;
        if (!w) return;
        if (inst.windows.particao !== w.nome) inst.medirWindows(w.nome);
    }

    Shortcut { sequences: ["Return", "Enter"]; enabled: janela.passoAtual < 5 && janela.passoAtual !== 2 && janela.passoAtual !== 4; onActivated: janela.seguir() }
}
