// CarinaeOS - Juntar discos (a janela). Nada é formatado: em cada partição cria-se só a pasta escondida .CarinaeOS-Juntos;
// no disco junto, cada partição aparece inteira numa pasta com o nome dela.
// À esquerda: os discos juntos e os discos do PC (como no "Discos"); à direita: o mapa do escolhido.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: janela
    width: 1040; height: 720
    minimumWidth: 820; minimumHeight: 540
    visible: true
    title: "Juntar discos"
    color: c.cartao

    QtObject {
        id: c
        readonly property color lado: "#f3f1f8"
        readonly property color cartao: "#ffffff"
        readonly property color fundo: "#faf9fd"
        readonly property color linha: "#e6e2f0"
        readonly property color texto: "#1d1b26"
        readonly property color texto2: "#6d6880"
        readonly property color roxo: "#7c4dff"
        readonly property color roxo2: "#b06bff"
        readonly property color roxoEscuro: "#5a2fd8"
        readonly property color roxoClaro: "#f0eaff"
        readonly property color perigo: "#d70015"
        readonly property color aviso: "#b25000"
        readonly property color avisoFundo: "#fff5e8"
        readonly property color verde: "#13804a"
        readonly property color verdeFundo: "#e7f8ee"
        // uma cor para cada partição (no mapa e na bolinha da lista)
        readonly property var cores: ["#7c4dff", "#2fb67c", "#f0a33a", "#3a8dde", "#e0566b", "#14b8c4", "#c064e8", "#8a9a2b"]
    }
    font.family: "Inter"
    font.pixelSize: 14

    // o que está escolhido à esquerda: "junto" (índice em juntar.juntos), "disco" (em juntar.discos) ou "novo"
    property string selTipo: ""
    property int selI: 0
    readonly property var juntoSel: selTipo === "junto" && selI < juntar.juntos.length ? juntar.juntos[selI] : null
    readonly property var discoSel: selTipo === "disco" && selI < juntar.discos.length ? juntar.discos[selI] : null
    function escolherInicio() {
        if (selTipo === "" || (selTipo === "junto" && !juntoSel) || (selTipo === "disco" && !discoSel)) {
            if (juntar.juntos.length) { selTipo = "junto"; selI = 0 }
            else { selTipo = "novo"; selI = 0 }
        }
    }
    Connections {
        target: juntar
        function onMudou() { janela.escolherInicio() }
        function onFeito(o) {
            janela.escolhidas = []; campoNome.text = ""
            if (o === "criado") { janela.selTipo = "junto"; janela.selI = Math.max(0, juntar.juntos.length - 1) }
            else { janela.selTipo = ""; janela.escolherInicio() }
        }
    }
    Component.onCompleted: escolherInicio()

    property var escolhidas: []
    function alternar(n) {
        const l = escolhidas.slice(); const i = l.indexOf(n);
        if (i >= 0) l.splice(i, 1); else l.push(n);
        escolhidas = l;
    }
    function legivel(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; n = n || 0;
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i < 2 ? n.toFixed(0) : n.toFixed(1)) + " " + u[i];
    }
    function cor(i) { return c.cores[i % c.cores.length] }
    readonly property var partesEscolhidas: juntar.partes.filter(p => escolhidas.indexOf(p.nome) >= 0)
    readonly property bool temExternos: partesEscolhidas.some(p => p.externo)
    readonly property real totalEscolhido: partesEscolhidas.reduce((a, p) => a + p.bytes, 0)

    // ---- peças -------------------------------------------------------------------------------------------
    component Botao: Rectangle {
        id: b
        property string texto
        property bool destaque: false
        property bool perigo: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(100, tb.implicitWidth + 34); implicitHeight: 38
        radius: 10
        opacity: ativo ? 1 : 0.45
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: !b.destaque ? (rb.containsMouse ? "#f1eef8" : c.cartao) : b.perigo ? c.perigo : (rb.containsMouse ? c.roxoEscuro : c.roxo) }
            GradientStop { position: 1; color: !b.destaque ? (rb.containsMouse ? "#f1eef8" : c.cartao) : b.perigo ? "#f0384a" : (rb.containsMouse ? c.roxo : c.roxo2) }
        }
        border.width: destaque ? 0 : 1; border.color: c.linha
        Text { id: tb; anchors.centerIn: parent; text: b.texto; color: b.destaque ? "white" : (b.perigo ? c.perigo : c.texto); font.pixelSize: 14; font.weight: Font.DemiBold }
        MouseArea { id: rb; anchors.fill: parent; hoverEnabled: true; enabled: b.ativo && !juntar.ocupado; cursorShape: Qt.PointingHandCursor; onClicked: b.clicado() }
    }

    // um disco desenhado; "junto" mostra três discos empilhados; "externo" leva a etiqueta USB
    component IconeDisco: Rectangle {
        id: ic
        property bool junto: false
        property bool externo: false
        property bool claro: false
        property bool branco: false
        width: 46; height: 46; radius: 12
        color: claro ? Qt.rgba(1, 1, 1, 0.18) : branco ? "white" : (externo && !junto ? "#fff1e0" : c.roxoClaro)
        readonly property color tinta: claro ? "white" : (externo && !junto ? "#e8892c" : c.roxo)
        readonly property real k: width / 46
        Repeater {
            model: ic.junto ? 3 : 1
            Rectangle {
                required property int index
                width: 26 * ic.k; height: (ic.junto ? 8 : 18) * ic.k; radius: 3 * ic.k
                x: (ic.width - width) / 2
                y: ic.junto ? ic.height / 2 - 13.5 * ic.k + index * 9.5 * ic.k : (ic.height - height) / 2
                color: ic.tinta
                Rectangle { width: 4 * ic.k; height: width; radius: width / 2; anchors.right: parent.right; anchors.rightMargin: 4 * ic.k
                            anchors.verticalCenter: parent.verticalCenter; color: ic.claro ? c.roxo : "#7dffb2" }
                Rectangle { visible: !ic.junto; width: 12 * ic.k; height: 2 * ic.k; radius: 1; x: 4 * ic.k; anchors.verticalCenter: parent.verticalCenter
                            color: Qt.rgba(1, 1, 1, 0.6) }
            }
        }
        Rectangle {
            visible: ic.externo && ic.width >= 40
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -4
            width: tu.implicitWidth + 8; height: 15; radius: 7; color: "#e8892c"
            Text { id: tu; anchors.centerIn: parent; text: "USB"; color: "white"; font.pixelSize: 9; font.weight: Font.Bold }
        }
    }

    // barra de ocupação
    component Barra: Rectangle {
        id: br
        property real valor: 0           // 0..1 (ou -1: não se sabe)
        property color tinta: c.roxo
        implicitHeight: 6; radius: 3; color: "#ebe7f3"
        visible: valor >= 0
        Rectangle {
            height: br.height; radius: 3; color: br.valor > 0.9 ? "#e0566b" : br.tinta
            width: Math.max(br.height, br.width * Math.min(1, br.valor))
        }
    }

    // o mapa do espaço: um bocado por partição (do tamanho dela), cheio na parte ocupada
    component Mapa: Item {
        id: mp
        property var partes: []         // [{bytes, uso, cor}]
        property real sobra: 0          // espaço do disco sem partição
        readonly property real total: partes.reduce((a, p) => a + (p.bytes || 0), 0) + sobra
        implicitHeight: 30
        Rectangle {
            anchors.fill: parent; radius: 9; color: "#e2dfe9"; clip: true
            Row {
                anchors.fill: parent; spacing: 2
                Repeater {
                    model: mp.partes
                    Rectangle {
                        required property var modelData
                        height: mp.height
                        width: mp.total > 0 ? Math.max(6, (mp.width - 2 * mp.partes.length) * (modelData.bytes || 0) / mp.total) : 0
                        color: Qt.lighter(modelData.cor, 1.55)
                        Rectangle { height: parent.height; color: modelData.cor
                                    width: modelData.uso >= 0 ? parent.width * Math.min(1, modelData.uso) : parent.width }
                    }
                }
            }
        }
    }

    // um item da coluna da esquerda
    component ItemLado: Rectangle {
        id: il
        property string titulo
        property string sub
        property bool ativo: false
        property bool junto: false
        property bool externo: false
        property bool mais: false
        signal clicado()
        Layout.fillWidth: true; implicitHeight: 58; radius: 10
        color: ativo ? "white" : (ml.containsMouse ? "#ebe7f4" : "transparent")
        border.width: ativo ? 1 : 0; border.color: c.linha
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 10
            IconeDisco { visible: !il.mais; junto: il.junto; externo: il.externo; width: 36; height: 36; radius: 9 }
            Rectangle { visible: il.mais; width: 36; height: 36; radius: 9; color: c.roxo
                        Text { anchors.centerIn: parent; text: "+"; color: "white"; font.pixelSize: 22; font.weight: Font.Bold } }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                Text { Layout.fillWidth: true; text: il.titulo; elide: Text.ElideRight; font.weight: Font.DemiBold; color: il.mais ? c.roxoEscuro : c.texto }
                Text { Layout.fillWidth: true; text: il.sub; elide: Text.ElideRight; font.pixelSize: 12; color: c.texto2; visible: text !== "" }
            }
        }
        MouseArea { id: ml; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: il.clicado() }
    }

    component Etiqueta: Rectangle {
        id: et
        property string texto
        property string tipo: "livre"      // livre | junto | fora | ligado | falta
        implicitWidth: tx.implicitWidth + 16; implicitHeight: 22; radius: 11
        color: tipo === "junto" ? c.roxoClaro : (tipo === "livre" || tipo === "ligado") ? c.verdeFundo : tipo === "falta" ? c.avisoFundo : "#f0eff3"
        Text { id: tx; anchors.centerIn: parent; text: et.texto; font.pixelSize: 11; font.weight: Font.DemiBold
               color: et.tipo === "junto" ? c.roxoEscuro : (et.tipo === "livre" || et.tipo === "ligado") ? c.verde : et.tipo === "falta" ? c.aviso : c.texto2 }
    }

    component Titulo: Text { font.pixelSize: 13; font.weight: Font.Bold; color: c.texto; Layout.topMargin: 4 }

    // ---- a janela: coluna da esquerda + o painel ---------------------------------------------------------
    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.preferredWidth: 270; Layout.fillHeight: true
            color: c.lado
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: c.linha }
            Flickable {
                anchors.fill: parent; anchors.margins: 12
                contentHeight: lado.implicitHeight; clip: true
                ColumnLayout {
                    id: lado
                    width: parent.width; spacing: 4
                    RowLayout {
                        Layout.bottomMargin: 10; Layout.topMargin: 6; Layout.leftMargin: 6; spacing: 10
                        Rectangle {
                            width: 34; height: 34; radius: 9
                            gradient: Gradient { GradientStop { position: 0; color: c.roxo } GradientStop { position: 1; color: c.roxo2 } }
                            IconeDisco { anchors.fill: parent; junto: true; claro: true; color: "transparent" }
                        }
                        Text { text: "Juntar discos"; font.pixelSize: 17; font.weight: Font.Bold; color: c.texto }
                    }
                    Text { text: "DISCOS JUNTOS"; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.1; color: c.texto2; Layout.leftMargin: 8; Layout.topMargin: 4 }
                    Repeater {
                        model: juntar.juntos
                        ItemLado {
                            required property var modelData
                            required property int index
                            titulo: modelData.nome; junto: true
                            sub: (modelData.montado ? modelData.tamanho : "não está montado") + " · " + (modelData.particoes || []).length + " partições"
                            ativo: janela.selTipo === "junto" && janela.selI === index
                            onClicado: { janela.selTipo = "junto"; janela.selI = index }
                        }
                    }
                    ItemLado {
                        mais: true; titulo: "Juntar discos novos"; sub: juntar.partes.length + " partições livres"
                        ativo: janela.selTipo === "novo"
                        onClicado: { janela.selTipo = "novo"; janela.escolhidas = [] }
                    }
                    Text { text: "DISCOS DO PC"; font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.1; color: c.texto2; Layout.leftMargin: 8; Layout.topMargin: 14 }
                    Repeater {
                        model: juntar.discos
                        ItemLado {
                            required property var modelData
                            required property int index
                            titulo: modelData.tamanho + " · " + modelData.modelo; externo: !!modelData.externo
                            sub: modelData.partes.length + (modelData.partes.length === 1 ? " partição" : " partições")
                            ativo: janela.selTipo === "disco" && janela.selI === index
                            onClicado: { janela.selTipo = "disco"; janela.selI = index }
                        }
                    }
                }
            }
        }

        // ---- o painel da direita ---------------------------------------------------------------------
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.margins: 26
            spacing: 16

            // erro (fica à vista até ao próximo passo)
            Rectangle {
                visible: juntar.erro !== ""
                Layout.fillWidth: true; implicitHeight: txErro.implicitHeight + 24
                radius: 12; color: "#fff0f1"; border.width: 1; border.color: "#ffcdd2"
                RowLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                    Rectangle { width: 22; height: 22; radius: 11; color: c.perigo
                                Text { anchors.centerIn: parent; text: "!"; color: "white"; font.weight: Font.Bold } }
                    Text { id: txErro; Layout.fillWidth: true; text: juntar.erro; color: c.perigo; wrapMode: Text.WordWrap }
                }
            }

            // ======= um disco junto, ou um disco do PC: cabeçalho, mapa e lista ===========================
            ColumnLayout {
                id: vista
                visible: janela.juntoSel !== null || janela.discoSel !== null
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 16
                readonly property var j: janela.juntoSel
                readonly property var d: janela.discoSel
                readonly property var partes: j ? (j.particoes || []) : d ? d.partes : []

                RowLayout {
                    Layout.fillWidth: true; spacing: 18
                    IconeDisco { junto: !!vista.j; externo: !!(vista.d && vista.d.externo); width: 76; height: 76; radius: 20 }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        RowLayout {
                            spacing: 10
                            Text { text: vista.j ? vista.j.nome : vista.d ? vista.d.tamanho + " · " + vista.d.modelo : ""
                                   font.pixelSize: 24; font.weight: Font.Bold; color: c.texto }
                            Etiqueta { visible: !!vista.j; tipo: vista.j && vista.j.montado ? "ligado" : "falta"
                                       texto: vista.j && vista.j.montado ? "Ligado" : "Não está montado" }
                        }
                        Text { color: c.texto2
                               text: vista.j ? (vista.j.montado ? vista.j.livreTexto + " livres de " + vista.j.tamanho + "  ·  " + vista.j.ponto : vista.j.ponto)
                                     : vista.d ? vista.d.dev + (vista.d.externo ? "  ·  disco externo (USB)" : "") : "" }
                    }
                    Botao { visible: !!vista.j; texto: "Abrir"; destaque: true; ativo: !!(vista.j && vista.j.montado); onClicado: juntar.abrir(vista.j.ponto) }
                    Botao { visible: !!vista.j; texto: "Desfazer…"; perigo: true; onClicado: { confirmarDesfazer.nome = vista.j.nome; confirmarDesfazer.open() } }
                }

                Titulo { text: "Espaço" }
                Mapa {
                    Layout.fillWidth: true
                    partes: vista.partes.map((p, i) => ({ bytes: p.bytes, uso: p.uso, cor: janela.cor(i) }))
                    sobra: vista.d ? vista.d.sobra : 0
                }
                // legenda curta
                Flow {
                    Layout.fillWidth: true; spacing: 14
                    Repeater {
                        model: vista.partes
                        Row {
                            required property var modelData
                            required property int index
                            spacing: 6
                            Rectangle { width: 10; height: 10; radius: 5; color: janela.cor(index); anchors.verticalCenter: parent.verticalCenter }
                            Text { text: vista.j ? (modelData.pasta || modelData.etiqueta || modelData.nome) : (modelData.etiqueta || modelData.nome); font.pixelSize: 12; color: c.texto2 }
                        }
                    }
                    Row {
                        visible: !!vista.d && vista.d.sobra > 1024 * 1024 * 16
                        spacing: 6
                        Rectangle { width: 10; height: 10; radius: 5; color: "#d6d2df"; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: "Sem partição (" + (vista.d ? vista.d.sobraTexto : "") + ")"; font.pixelSize: 12; color: c.texto2 }
                    }
                }

                Titulo { text: vista.j ? "Partições (cada uma aparece inteira na sua pasta)" : "Partições" }
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    radius: 12; color: c.cartao; border.width: 1; border.color: c.linha; clip: true
                    ListView {
                        anchors.fill: parent; anchors.margins: 1
                        model: vista.partes
                        clip: true
                        delegate: Rectangle {
                            id: linhaP
                            required property var modelData
                            required property int index
                            width: ListView.view.width; height: 66
                            color: lr.containsMouse ? c.fundo : "transparent"
                            Rectangle { visible: linhaP.index > 0; width: parent.width - 32; x: 16; height: 1; color: c.linha }
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 18; anchors.rightMargin: 18; spacing: 14
                                Rectangle { width: 14; height: 14; radius: 7; color: janela.cor(linhaP.index) }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight; font.weight: Font.DemiBold; color: c.texto
                                        text: linhaP.modelData.tamanho + "  " + (linhaP.modelData.fs || "").toUpperCase() + "  —  "
                                              + (vista.j ? "pasta «" + (linhaP.modelData.pasta || linhaP.modelData.etiqueta || linhaP.modelData.nome) + "»"
                                                         : (linhaP.modelData.etiqueta || linhaP.modelData.nome))
                                    }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 12; color: c.texto2
                                        text: "/dev/" + linhaP.modelData.nome
                                              + (vista.j ? (linhaP.modelData.etiqueta ? "  ·  " + linhaP.modelData.etiqueta : "")
                                                         : (linhaP.modelData.montada ? "  ·  " + linhaP.modelData.montada : ""))
                                              + (linhaP.modelData.livreTexto ? "  ·  " + linhaP.modelData.livreTexto : "")
                                    }
                                }
                                Etiqueta {
                                    visible: !vista.j || !linhaP.modelData.ligada
                                    tipo: vista.j ? "falta" : linhaP.modelData.tipo
                                    texto: vista.j ? "Desligada" : linhaP.modelData.tipo === "junto" ? "No disco «" + linhaP.modelData.junto + "»"
                                                                 : linhaP.modelData.tipo === "livre" ? "Pode juntar-se" : "Fica de fora"
                                    ToolTip.visible: !vista.j && lr.containsMouse && linhaP.modelData.tipo === "fora"
                                    ToolTip.text: linhaP.modelData.estado || ""
                                }
                                Barra { Layout.preferredWidth: 160; valor: linhaP.modelData.uso; tinta: janela.cor(linhaP.index) }
                            }
                            MouseArea { id: lr; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                        }
                    }
                }
                Text {
                    visible: !!vista.j && (vista.j.faltam || []).length > 0; color: c.aviso; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    text: "Falta ligar: " + (vista.j ? (vista.j.faltam || []).join(", ") : "") + " — os ficheiros desses discos não aparecem até voltarem."
                }
                Text {
                    visible: !!vista.j; color: c.texto2; wrapMode: Text.WordWrap; Layout.fillWidth: true; font.pixelSize: 12
                    text: "O que guardar dentro da pasta de uma partição fica nessa partição. O que guardar fora delas vai para a que tiver mais espaço."
                }
            }

            // ======= juntar discos novos: escolher as partições =========================================
            ColumnLayout {
                visible: janela.selTipo === "novo"
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 14

                ColumnLayout {
                    spacing: 4
                    Text { text: "Juntar discos novos"; font.pixelSize: 24; font.weight: Font.Bold; color: c.texto }
                    Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; color: c.texto2
                           text: "Escolha duas ou mais. Só aparecem as partições que se podem juntar — as que têm sistemas (CarinaeOS, Windows, Linux, macOS) ficam de fora. Nada é formatado e o que já lá está não é tocado." }
                }

                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 8
                    model: juntar.partes
                    section.property: "disco"
                    section.delegate: Item {
                        required property string section
                        width: ListView.view.width; height: 30
                        Text { anchors.left: parent.left; anchors.leftMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                               text: (section || "Disco").toUpperCase(); font.pixelSize: 11; font.weight: Font.Bold; font.letterSpacing: 1.2; color: c.texto2 }
                    }
                    delegate: Rectangle {
                        id: cartao
                        required property var modelData
                        readonly property bool marcada: janela.escolhidas.indexOf(modelData.nome) >= 0
                        width: ListView.view.width; height: 74
                        radius: 14
                        color: marcada ? c.roxoClaro : (rato.containsMouse ? c.fundo : c.cartao)
                        border.width: marcada ? 2 : 1; border.color: marcada ? c.roxo : (rato.containsMouse ? "#d5cdf0" : c.linha)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 16; spacing: 14
                            IconeDisco { externo: cartao.modelData.externo; branco: cartao.marcada }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Text { text: cartao.modelData.etiqueta || ("Disco " + cartao.modelData.nome); font.pixelSize: 15; font.weight: Font.DemiBold; color: c.texto }
                                    Text { text: cartao.modelData.tamanho; color: c.texto2 }
                                    Item { Layout.fillWidth: true }
                                    Text { text: cartao.modelData.livreTexto; color: c.texto2; font.pixelSize: 12 }
                                }
                                Barra { Layout.fillWidth: true; valor: cartao.modelData.uso }
                                Text {
                                    Layout.fillWidth: true; elide: Text.ElideRight; color: c.texto2; font.pixelSize: 12
                                    text: cartao.modelData.nome + " · " + cartao.modelData.fs.toUpperCase() + (cartao.modelData.externo ? " · disco externo (USB)" : "")
                                }
                            }
                            Rectangle {
                                width: 26; height: 26; radius: 13
                                color: cartao.marcada ? c.roxo : "transparent"
                                border.width: cartao.marcada ? 0 : 2; border.color: "#c4bcdb"
                                Text { anchors.centerIn: parent; text: "✓"; color: "white"; font.pixelSize: 14; font.weight: Font.Bold; visible: cartao.marcada }
                            }
                        }
                        MouseArea { id: rato; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    enabled: !juntar.ocupado; onClicked: janela.alternar(cartao.modelData.nome) }
                    }
                    ColumnLayout {
                        anchors.centerIn: parent; width: Math.min(parent.width - 60, 460)
                        visible: !juntar.ocupado && juntar.partes.length === 0
                        spacing: 10
                        IconeDisco { Layout.alignment: Qt.AlignHCenter; width: 64; height: 64; radius: 18 }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: c.texto2
                               text: "Não há partições livres para juntar.\nAs que têm sistemas ou já estão num disco junto ficam de fora." }
                    }
                }

                // o que vai ser criado
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: resumo.implicitHeight + 28
                    radius: 14; color: c.fundo; border.width: 1; border.color: c.linha
                    ColumnLayout {
                        id: resumo
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14
                        spacing: 10
                        Mapa {
                            visible: janela.escolhidas.length > 0
                            Layout.fillWidth: true; implicitHeight: 18
                            partes: janela.partesEscolhidas.map((p, i) => ({ bytes: p.bytes, uso: p.uso, cor: janela.cor(i) }))
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 12
                            Text { text: "Nome do disco junto"; color: c.texto; font.weight: Font.Medium }
                            TextField {
                                id: campoNome
                                Layout.preferredWidth: 230; Layout.preferredHeight: 38
                                placeholderText: "ex.: Arquivo"
                                font.pixelSize: 14; color: c.texto
                                background: Rectangle { radius: 10; color: "white"; border.width: campoNome.activeFocus ? 2 : 1; border.color: campoNome.activeFocus ? c.roxo : c.linha }
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                color: janela.escolhidas.length ? c.roxoEscuro : c.texto2; font.weight: Font.DemiBold
                                text: janela.escolhidas.length === 0 ? "Escolha duas ou mais"
                                      : janela.escolhidas.length + (janela.escolhidas.length === 1 ? " partição" : " partições") + " · " + janela.legivel(janela.totalEscolhido)
                            }
                            Botao { texto: "Juntar"; destaque: true
                                    ativo: janela.escolhidas.length >= 2 && campoNome.text.trim() !== ""
                                    onClicado: confirmarJuntar.open() }
                        }
                        Text {
                            visible: janela.escolhidas.length > 0; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: c.texto2; font.pixelSize: 12
                            text: "Lá dentro vai haver uma pasta para cada uma, com tudo o que ela já tem: " + janela.partesEscolhidas.map(p => "«" + (p.etiqueta || "Disco " + p.nome) + "»").join(", ")
                                  + ". O que guardar numa dessas pastas fica nessa partição; o que guardar fora delas vai para a que tiver mais espaço."
                        }
                        Text {
                            visible: janela.temExternos; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: c.aviso; font.pixelSize: 12
                            text: "Escolheu um disco externo (USB): quando não estiver ligado, o disco junto mostra só os ficheiros dos outros."
                        }
                    }
                }
            }
        }
    }

    // a trabalhar: um véu por cima, com o passo em que vai
    Rectangle {
        anchors.fill: parent; visible: juntar.ocupado; color: Qt.rgba(0.96, 0.95, 0.98, 0.82)
        MouseArea { anchors.fill: parent; hoverEnabled: true }
        Rectangle {
            anchors.centerIn: parent; width: 320; height: 130; radius: 16; color: c.cartao; border.width: 1; border.color: c.linha
            ColumnLayout {
                anchors.centerIn: parent; spacing: 12
                BusyIndicator { Layout.alignment: Qt.AlignHCenter; running: juntar.ocupado; implicitWidth: 44; implicitHeight: 44 }
                Text { Layout.alignment: Qt.AlignHCenter; text: juntar.passo || "A trabalhar…"; color: c.roxoEscuro; font.weight: Font.DemiBold }
            }
        }
    }

    // ---- confirmações ---------------------------------------------------------------------------------
    component Caixa: Dialog {
        id: cx
        anchors.centerIn: parent; modal: true; padding: 22; topPadding: 18
        background: Rectangle { radius: 16; color: c.cartao; border.width: 1; border.color: c.linha }
        Overlay.modal: Rectangle { color: Qt.rgba(0.1, 0.06, 0.2, 0.35) }
        header: Text { text: cx.title; padding: 22; bottomPadding: 0; font.pixelSize: 18; font.weight: Font.Bold; color: c.texto }
    }
    Caixa {
        id: confirmarJuntar
        width: 540
        title: "Juntar estas partições?"
        contentItem: Text {
            wrapMode: Text.WordWrap; color: c.texto; lineHeight: 1.15
            text: "Vai ser criado o disco «" + campoNome.text.trim() + "» com:\n\n"
                  + janela.partesEscolhidas.map(p => "   •  " + (p.etiqueta || "Disco " + p.nome) + "  (" + p.nome + ", " + p.tamanho + ")").join("\n")
                  + "\n\nNo disco junto, cada partição aparece inteira (com o que já lá tem) numa pasta com o nome dela. Em cada partição é criada só uma pasta escondida, «.CarinaeOS-Juntos», para o que guardar na raiz do disco junto. "
                  + "O ficheiro dos discos do arranque (/etc/fstab) ganha as linhas para montar tudo sozinho (fica guardada uma cópia). "
                  + "Nada é formatado nem apagado."
        }
        footer: RowLayout {
            spacing: 10
            Item { Layout.fillWidth: true }
            Botao { texto: "Cancelar"; onClicado: confirmarJuntar.close() }
            Botao { texto: "Juntar"; destaque: true; onClicado: { confirmarJuntar.close(); juntar.criar(campoNome.text.trim(), janela.escolhidas) } }
            Item { width: 12; height: 64 }
        }
    }
    Caixa {
        id: confirmarDesfazer
        property string nome: ""
        width: 480
        title: "Desfazer «" + nome + "»?"
        contentItem: Text {
            wrapMode: Text.WordWrap; color: c.texto
            text: "O disco junto deixa de aparecer. Nenhum ficheiro é apagado: o que estava em cada partição continua lá, e o que foi guardado na raiz do disco junto fica na pasta escondida «.CarinaeOS-Juntos» dessa partição."
        }
        footer: RowLayout {
            spacing: 10
            Item { Layout.fillWidth: true }
            Botao { texto: "Cancelar"; onClicado: confirmarDesfazer.close() }
            Botao { texto: "Desfazer"; destaque: true; perigo: true; onClicado: { confirmarDesfazer.close(); juntar.desfazer(confirmarDesfazer.nome) } }
            Item { width: 12; height: 64 }
        }
    }
}
