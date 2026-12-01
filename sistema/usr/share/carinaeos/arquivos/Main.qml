// CarinaeOS - Carinae Arquivos: a janela.
// Visual do Explorador do Windows: barra de endereço em cima, barra lateral à
// esquerda, lista com colunas ao centro. O motor está no arquivos.py.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1120
    height: 700
    minimumWidth: 820
    minimumHeight: 480
    visible: true
    title: "Meus documentos"
    color: janela.fundo
    font.family: "Inter"
    font.pixelSize: 13

    // ---- paleta (Windows claro) ---------------------------------------------
    readonly property bool escuro: arquivos.escuro
    readonly property color fundo: escuro ? Tema.c("#1b1b22") : Tema.c("#ffffff")
    readonly property color barra: escuro ? Tema.c("#14141c") : Tema.c("#e9e9ec")
    readonly property color linha: escuro ? Tema.c("#2d2d3a") : Tema.c("#dcdce0")
    readonly property color cabecalho: escuro ? Tema.c("#232331") : Tema.c("#f7f7f8")
    readonly property color texto: escuro ? Tema.c("#eeeef2") : Tema.c("#1a1a1a")
    readonly property color suave: escuro ? Tema.c("#9a9aac") : Tema.c("#6b6b6b")
    readonly property color acento: escuro ? Tema.c("#5b9cff") : Tema.c("#0078d4")
    readonly property color selecao: escuro ? Tema.c("#2b3a55") : Tema.c("#cfe4fb")
    readonly property color hover: escuro ? Tema.c("#26263a") : Tema.c("#eef4fb")
    // muda a cada troca para os ícones serem recarregados
    readonly property string cache: "?v=" + arquivos.versaoTema

    property int selecionado: -1
    property bool editandoCaminho: false

    // clique num item de qualquer vista (detalhes, lista ou ícones)
    function clicarItem(indice, mouse) {
        if (mouse.button === Qt.RightButton) {
            if (arquivos.selecao.indexOf(indice) === -1) {
                arquivos.selecionar(indice, false)
            }
            janela.selecionado = indice
            menu.contexto = indice
            menu.popup()
            return
        }
        if (mouse.modifiers & Qt.ControlModifier) {
            arquivos.selecionar(indice, true)
        } else if (mouse.modifiers & Qt.ShiftModifier) {
            arquivos.selecionarIntervalo(janela.selecionado, indice)
        } else {
            arquivos.selecionar(indice, false)
        }
        janela.selecionado = indice
    }

    // linha da barra lateral (usada nas duas secções)
    component LinhaLateral: Rectangle {
        id: linhaLat
        property string texto: ""
        property string icone: ""
        property string caminho: ""
        property bool ligado: false
        property bool rede: false
        property int redeIndice: -1
        property bool etiqueta: false
        property int etqIndice: -1
        property bool cofre: false
        height: 32
        width: ListView.view ? ListView.view.width : 0
        color: ratoLat.containsMouse ? janela.hover
             : ((linhaLat.caminho !== "" && arquivos.caminho === linhaLat.caminho) ? janela.selecao : "transparent")
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 12
            spacing: 9
            Image {
                source: "image://icones/" + linhaLat.icone + janela.cache
                width: 18; height: 18
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: linhaLat.texto
                color: janela.texto
                font.pixelSize: 12
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        // sinal verde: dispositivo ligado
        Rectangle {
            visible: linhaLat.ligado && linhaLat.rede
            width: 8; height: 8; radius: 4
            color: Tema.c("#2ecc71")
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 12
        }
        MouseArea {
            id: ratoLat
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton && linhaLat.rede && linhaLat.redeIndice >= 0) {
                    menuRede.redeIndice = linhaLat.redeIndice
                    menuRede.popup()
                    return
                }
                if (mouse.button === Qt.RightButton && linhaLat.etiqueta) {
                    menuEtiqueta.etqIndice = linhaLat.etqIndice
                    menuEtiqueta.popup()
                    return
                }
                if (linhaLat.cofre) {
                    arquivos.abrirCofre()
                    return
                }
                if (linhaLat.rede && linhaLat.redeIndice >= 0) {
                    arquivos.ligarRede(linhaLat.redeIndice)
                } else if (linhaLat.caminho !== "") {
                    arquivos.entrar(linhaLat.caminho)
                }
            }
        }
    }

    // botão da barra de comandos
    component BotaoBarra: Rectangle {
        id: botaoBarra
        property string texto: ""
        property string icone: ""
        property bool ativo: true
        signal acao()
        height: 30
        width: rotulo.implicitWidth + (rotulo.text === "" ? 18 : 36)
        radius: 4
        color: (ratoBarra.containsMouse && ativo) ? janela.hover : "transparent"
        opacity: ativo ? 1 : 0.5
        Row {
            anchors.centerIn: parent
            spacing: 6
            Image {
                source: "image://icones/" + botaoBarra.icone + janela.cache
                width: 15; height: 15
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                id: rotulo
                text: botaoBarra.texto
                color: janela.texto
                font.pixelSize: 12
                anchors.verticalCenter: parent.verticalCenter
                visible: botaoBarra.texto !== ""
            }
        }
        MouseArea {
            id: ratoBarra
            anchors.fill: parent
            hoverEnabled: true
            onClicked: if (botaoBarra.ativo) botaoBarra.acao()
        }
    }

    // ---- barra de endereço ---------------------------------------------------
    header: Rectangle {
        height: 84
        color: janela.fundo

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            spacing: 6

            // voltar / avançar / subir
            Repeater {
                model: [
                    { i: "go-previous", ok: arquivos.podeVoltar, dica: "Voltar (Alt+Esquerda)" },
                    { i: "go-next", ok: arquivos.podeAvancar, dica: "Avançar (Alt+Direita)" },
                    { i: "go-up", ok: true, dica: "Subir (Backspace)" }
                ]
                delegate: Rectangle {
                    width: 30; height: 30; radius: 4
                    color: rato.containsMouse && modelData.ok ? janela.hover : "transparent"
                    opacity: modelData.ok ? 1 : 0.35
                    Image {
                        anchors.centerIn: parent
                        source: "image://icones/" + modelData.i + janela.cache
                        width: 16; height: 16
                    }
                    MouseArea {
                        id: rato
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (modelData.i === "go-previous") arquivos.voltar()
                            else if (modelData.i === "go-next") arquivos.avancar()
                            else arquivos.subir()
                        }
                    }
                    ToolTip.visible: rato.containsMouse
                    ToolTip.text: modelData.dica
                }
            }

            // caminho (clicável por partes)
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: 4
                color: janela.fundo
                border.color: janela.linha

                // duplo clique em qualquer ponto (ou Ctrl+L) escreve o caminho à mão
                MouseArea {
                    anchors.fill: parent
                    onDoubleClicked: {
                        janela.editandoCaminho = true
                        campoCaminho.text = arquivos.caminho
                        campoCaminho.forceActiveFocus()
                        campoCaminho.selectAll()
                    }
                }

                TextField {
                    id: campoCaminho
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    visible: janela.editandoCaminho
                    text: arquivos.caminho
                    color: janela.texto
                    placeholderTextColor: janela.suave
                    font.pixelSize: 12
                    background: null
                    padding: 0
                    onAccepted: {
                        janela.editandoCaminho = false
                        const destino = text.trim()
                        arquivos.entrar(destino !== "" ? destino : arquivos.caminho)
                        campoCaminho.text = arquivos.caminho
                    }
                    Keys.onEscapePressed: janela.editandoCaminho = false
                    onActiveFocusChanged: if (!activeFocus) janela.editandoCaminho = false
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2
                    clip: true
                    visible: !janela.editandoCaminho

                    Repeater {
                        model: {
                            const casa = arquivos.casa
                            const lista = []
                            if (arquivos.caminho === casa || arquivos.caminho.startsWith(casa + "/")) {
                                lista.push({ nome: "Início", caminho: casa })
                                let acum = casa
                                const resto = arquivos.caminho.slice(casa.length).split('/').filter(p => p.length > 0)
                                for (const p of resto) { acum += "/" + p; lista.push({ nome: p, caminho: acum }) }
                            } else {
                                let acum = ""
                                for (const p of arquivos.caminho.split('/').filter(x => x.length > 0)) {
                                    acum += "/" + p; lista.push({ nome: p, caminho: acum })
                                }
                            }
                            lista.forEach((e, i) => e.ultimo = (i === lista.length - 1))
                            return lista
                        }
                        delegate: Row {
                            height: parent.height
                            Rectangle {
                                width: txt.implicitWidth + 10
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 3
                                color: seta.containsMouse ? janela.hover : "transparent"
                                Text {
                                    id: txt
                                    anchors.centerIn: parent
                                    text: modelData.nome
                                    color: janela.texto
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: seta
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: arquivos.entrar(modelData.caminho)
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "›"
                                color: janela.suave
                                font.pixelSize: 13
                                visible: !modelData.ultimo
                            }
                        }
                    }
                }
            }

            // pesquisa
            Rectangle {
                width: 220
                height: 30
                radius: 4
                color: janela.fundo
                border.color: campoPesquisa.activeFocus ? janela.acento : janela.linha

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 4
                    Image {
                        source: "image://icones/search" + janela.cache
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 14
                        sourceSize.width: 14
                        sourceSize.height: 14
                        fillMode: Image.PreserveAspectFit
                    }
                    TextField {
                        id: campoPesquisa
                        Layout.fillWidth: true
                        placeholderText: "Pesquisar"
                        placeholderTextColor: janela.suave
                        color: janela.texto
                        font.pixelSize: 12
                        background: null
                        padding: 0
                        onTextChanged: arquivos.filtrar(text)
                        onAccepted: arquivos.filtrar(text)
                    }
                }
            }
        }

        // barra de comandos, como no Explorador
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            color: janela.fundo

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 2

                BotaoBarra { texto: "Nova pasta"; icone: "folder-new"; onAcao: arquivos.novaPasta() }
                Item { width: 10; height: 1 }
                BotaoBarra {
                    texto: "Cortar"; icone: "edit-cut"
                    ativo: janela.selecionado >= 0
                    onAcao: arquivos.cortar(janela.selecionado)
                }
                BotaoBarra {
                    texto: "Copiar"; icone: "edit-copy"
                    ativo: janela.selecionado >= 0
                    onAcao: arquivos.copiar(janela.selecionado)
                }
                BotaoBarra { texto: "Colar"; icone: "edit-paste"; onAcao: arquivos.colar() }
                BotaoBarra {
                    texto: "Renomear"; icone: "edit-rename"
                    ativo: janela.selecionado >= 0
                    onAcao: dialogoRenomear.abrir(janela.selecionado)
                }
                BotaoBarra {
                    texto: "Eliminar"; icone: "user-trash"
                    ativo: janela.selecionado >= 0
                    onAcao: arquivos.lixeira(janela.selecionado)
                }
                Item { Layout.fillWidth: true }
                BotaoBarra {
                    texto: "Rede"
                    icone: "network-server"
                    onAcao: dialogoRede.abrir()
                }
                BotaoBarra {
                    texto: "Ver"
                    icone: "view-list-details"
                    onAcao: menuVer.popup()
                }
                Rectangle {
                    width: pilulaTema.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: janela.acento
                    Row {
                        id: pilulaTema
                        anchors.centerIn: parent
                        spacing: 7
                        Image {
                            source: "image://icones/" + (janela.escuro ? "weather-clear" : "weather-clear-night") + janela.cache
                            width: 15; height: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: janela.escuro ? "Modo claro" : "Modo escuro"
                            color: Tema.c("#ffffff")
                            font.pixelSize: 12
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: arquivos.alternarTema()
                    }
                }
                BotaoBarra { texto: ""; icone: "view-refresh"; onAcao: arquivos.recarregar() }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: janela.linha
        }
        }
    }

    // ---- corpo ---------------------------------------------------------------
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // barra lateral
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 210
            color: janela.barra

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                ListView {
                    id: listaLateral
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: arquivos.lateral

                    delegate: Loader {
                        width: listaLateral.width
                        sourceComponent: modelData.titulo !== undefined ? cabecalho
                                       : modelData.acao !== undefined ? acaoRede
                                       : linha

                        Component {
                            id: cabecalho
                            Text {
                                x: 14
                                topPadding: 12
                                bottomPadding: 4
                                text: modelData.titulo
                                color: janela.suave
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        Component {
                            id: acaoRede
                            Rectangle {
                                width: listaLateral.width
                                height: 32
                                color: ratoAcao.containsMouse ? janela.hover : "transparent"
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    spacing: 9
                                    Image {
                                        source: "image://icones/list-add" + janela.cache
                                        width: 18; height: 18
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: modelData.nome
                                        color: janela.acento
                                        font.pixelSize: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    id: ratoAcao
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: modelData.acao === "novaEtiqueta"
                                             ? dialogoEtiqueta.nova() : dialogoRede.abrir()
                                }
                            }
                        }

                        Component {
                            id: linha
                            LinhaLateral {
                                texto: modelData.nome
                                icone: modelData.icone
                                caminho: modelData.caminho || ""
                                ligado: modelData.ligado === true
                                rede: modelData.rede === true
                                redeIndice: modelData.redeIndice !== undefined ? modelData.redeIndice : -1
                                etiqueta: modelData.etiqueta === true
                                etqIndice: modelData.etqIndice !== undefined ? modelData.etqIndice : -1
                                cofre: modelData.cofre === true
                            }
                        }
                    }
                }
            }
        }

        // lista de itens
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // cabeçalho das colunas
            Rectangle {
                Layout.fillWidth: true
                height: 30
                visible: arquivos.modo === "detalhes"
                color: janela.cabecalho

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 0

                    Item {
                        Layout.preferredWidth: 380
                        height: 20
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: undefined
                            spacing: 4
                            Text {
                                text: "Nome"
                                color: janela.texto
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            Text {
                                visible: arquivos.ordem === "nome"
                                text: arquivos.crescente ? "▲" : "▼"
                                color: janela.acento
                                font.pixelSize: 8
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: arquivos.ordenar("nome")
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        height: 20
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: undefined
                            spacing: 4
                            Text {
                                text: "Tipo"
                                color: janela.texto
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            Text {
                                visible: arquivos.ordem === "tipo"
                                text: arquivos.crescente ? "▲" : "▼"
                                color: janela.acento
                                font.pixelSize: 8
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: arquivos.ordenar("tipo")
                        }
                    }
                    Item {
                        Layout.preferredWidth: 90
                        height: 20
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            spacing: 4
                            Text {
                                text: "Tamanho"
                                color: janela.texto
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            Text {
                                visible: arquivos.ordem === "tamanho"
                                text: arquivos.crescente ? "▲" : "▼"
                                color: janela.acento
                                font.pixelSize: 8
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: arquivos.ordenar("tamanho")
                        }
                    }
                    Item {
                        Layout.preferredWidth: 130
                        height: 20
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            spacing: 4
                            Text {
                                text: "Modificado"
                                color: janela.texto
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            Text {
                                visible: arquivos.ordem === "data"
                                text: arquivos.crescente ? "▲" : "▼"
                                color: janela.acento
                                font.pixelSize: 8
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: arquivos.ordenar("data")
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: janela.linha
                }
            }

            // itens
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

            ListView {
                id: lista
                anchors.fill: parent
                visible: arquivos.modo === "detalhes"
                clip: true
                model: arquivos.itens
                currentIndex: janela.selecionado

                delegate: Rectangle {
                    id: linha
                    width: lista.width
                    height: 32
                    color: (arquivos.selecao.indexOf(index) !== -1) ? janela.selecao
                         : ratoI.containsMouse ? janela.hover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 0

                        Row {
                            Layout.preferredWidth: 380
                            spacing: 9
                            Image {
                                source: "image://icones/" + modelData.i + janela.cachecone
                                width: 18; height: 18
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: modelData.nome
                                color: janela.texto
                                font.pixelSize: 12
                                elide: Text.ElideMiddle
                                width: Math.min(implicitWidth, 250)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Repeater {
                                    model: modelData.etiquetas || []
                                    delegate: Image {
                                        source: "image://icones/" + modelData.icone + janela.cache
                                        width: 13; height: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                Image {
                                    visible: modelData.trancado === true
                                    source: "image://icones/cadeado" + janela.cache
                                    width: 13; height: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                        Text {
                            text: modelData.tipo
                            Layout.fillWidth: true
                            color: janela.suave
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        Text {
                            text: modelData.tamanho
                            Layout.preferredWidth: 90
                            horizontalAlignment: Text.AlignRight
                            color: janela.suave
                            font.pixelSize: 12
                        }
                        Text {
                            text: modelData.data
                            Layout.preferredWidth: 130
                            horizontalAlignment: Text.AlignRight
                            color: janela.suave
                            font.pixelSize: 12
                        }
                    }

                    MouseArea {
                        id: ratoI
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => janela.clicarItem(index, mouse)
                        onDoubleClicked: arquivos.abrir(index)
                    }
                }

                // estado vazio (dentro da lista, para não ter anchors num layout)
                Text {
                    anchors.centerIn: parent
                    visible: lista.count === 0 && arquivos.modo === "detalhes"
                    text: "Esta pasta está vazia"
                    color: janela.suave
                    font.pixelSize: 13
                }
            }
            // vista de lista simples
            ListView {
                id: listaSimples
                anchors.fill: parent
                visible: arquivos.modo === "lista"
                clip: true
                model: arquivos.itens

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    acceptedButtons: Qt.RightButton
                    onClicked: {
                        arquivos.limparSelecao()
                        janela.selecionado = -1
                        menuFundo.popup()
                    }
                }

                delegate: Rectangle {
                    width: listaSimples.width
                    height: 28
                    color: (arquivos.selecao.indexOf(index) !== -1) ? janela.selecao
                         : ratoSimples.containsMouse ? janela.hover : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        spacing: 8
                        Image {
                            source: modelData.miniatura
                                  ? "image://miniaturas/" + encodeURIComponent(modelData.caminho)
                                  : "image://icones/" + modelData.icone + janela.cache
                            width: 16; height: 16
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: modelData.nome
                            color: janela.texto
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3
                            Repeater {
                                model: modelData.etiquetas || []
                                delegate: Image {
                                    source: "image://icones/" + modelData.icone + janela.cache
                                    width: 12; height: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Image {
                                visible: modelData.trancado === true
                                source: "image://icones/cadeado" + janela.cache
                                width: 12; height: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    MouseArea {
                        id: ratoSimples
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => janela.clicarItem(index, mouse)
                        onDoubleClicked: arquivos.abrir(index)
                    }
                }
            }

            // vista de ícones (grelha), com miniaturas de fotos e de vídeos
            GridView {
                id: grelha
                anchors.fill: parent
                visible: arquivos.modo === "icones" || arquivos.modo === "medios"
                clip: true
                model: arquivos.itens
                cellWidth: arquivos.modo === "icones" ? 118 : 86
                cellHeight: arquivos.modo === "icones" ? 118 : 88

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    acceptedButtons: Qt.RightButton
                    onClicked: {
                        arquivos.limparSelecao()
                        janela.selecionado = -1
                        menuFundo.popup()
                    }
                }

                delegate: Item {
                    width: grelha.cellWidth
                    height: grelha.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 6
                        color: (arquivos.selecao.indexOf(index) !== -1) ? janela.selecao
                             : ratoG.containsMouse ? janela.hover : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 5
                        Image {
                            anchors.horizontalCenter: parent.horizontalCenter
                            source: modelData.miniatura
                                  ? "image://miniaturas/" + encodeURIComponent(modelData.caminho)
                                  : "image://icones/" + modelData.icone + janela.cache
                            width: arquivos.modo === "icones" ? 76 : 50
                            height: width
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            width: grelha.cellWidth - 12
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.nome
                            color: janela.texto
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }
                    }

                    // selos com posição fixa (sem Row/Repeater: evita o laço de layout)
                    Image {
                        readonly property var lista: modelData.etiquetas || []
                        visible: lista.length > 0
                        source: lista.length > 0 ? "image://icones/" + lista[0].icone + janela.cache : ""
                        width: 14; height: 14
                        x: parent.width - 22
                        y: 8
                    }
                    Image {
                        readonly property bool trancado: modelData.trancado === true
                        readonly property bool temEtq: (modelData.etiquetas || []).length > 0
                        visible: trancado
                        source: trancado ? "image://icones/cadeado" + janela.cache : ""
                        width: 14; height: 14
                        x: parent.width - (temEtq ? 40 : 22)
                        y: 8
                    }

                    MouseArea {
                        id: ratoG
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (mouse) => janela.clicarItem(index, mouse)
                        onDoubleClicked: arquivos.abrir(index)
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: arquivos.itens.length === 0 && arquivos.modo !== "detalhes"
                text: "Esta pasta está vazia"
                color: janela.suave
                font.pixelSize: 13
            }
            }

        }
    }

    // ---- barra de estado + bandeja do sistema --------------------------------
    footer: Rectangle {
        height: 52
        color: janela.barra

        Rectangle {
            anchors.top: parent.top
            width: parent.width
            height: 1
            color: janela.linha
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 10

            Text {
                text: arquivos.resumo
                color: janela.suave
                font.pixelSize: 11
            }

            Item { Layout.fillWidth: true }

            // som
            Image {
                source: "image://icones/" + (arquivos.sistema.mudo ? "audio-volume-muted" : "audio-volume-medium") + janela.cache
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                sourceSize.width: 16
                sourceSize.height: 16
                fillMode: Image.PreserveAspectFit
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: arquivos.alternarMudo()
                }
            }
            Slider {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 26
                from: 0
                to: 1
                value: arquivos.sistema.volume
                onMoved: arquivos.definirVolume(value)
            }

            // rede
            Image {
                source: "image://icones/" + (arquivos.sistema.redeTipo === "wifi" ? "network-wireless" : "network-wired") + janela.cache
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                sourceSize.width: 16
                sourceSize.height: 16
                fillMode: Image.PreserveAspectFit
            }
            Text {
                text: arquivos.sistema.redeTexto
                color: janela.suave
                font.pixelSize: 11
            }

            // wi-fi
            Image {
                source: "image://icones/" + (arquivos.sistema.wifi
                        ? "network-wireless-signal-excellent" : "network-wireless-offline") + janela.cache
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                sourceSize.width: 16
                sourceSize.height: 16
                fillMode: Image.PreserveAspectFit
                opacity: arquivos.sistema.wifi ? 1 : 0.4
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: arquivos.alternarWifi()
                }
            }

            // teste de velocidade
            Rectangle {
                height: 26
                radius: 13
                width: textoVel.implicitWidth + 26
                color: ratoVel.containsMouse ? janela.hover : "transparent"
                border.color: janela.linha
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Image {
                        source: "image://icones/speedometer" + janela.cache
                        width: 14; height: 14
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        id: textoVel
                        text: arquivos.sistema.velocidade !== "" ? arquivos.sistema.velocidade : "Velocidade"
                        color: janela.texto
                        font.pixelSize: 11
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: ratoVel
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: arquivos.medirVelocidade()
                }
            }

            // papéis de parede
            Row {
                spacing: 4
                Layout.preferredHeight: 28
                Repeater {
                    model: arquivos.papeis().slice(0, 6)
                    delegate: Rectangle {
                        width: 40; height: 26; radius: 4
                        color: janela.linha
                        border.width: ratoPapel.containsMouse ? 2 : 0
                        border.color: janela.acento
                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: "image://miniaturas/" + encodeURIComponent(modelData.imagem)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            clip: true
                        }
                        MouseArea {
                            id: ratoPapel
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: arquivos.aplicarPapel(modelData.imagem)
                        }
                        ToolTip.visible: ratoPapel.containsMouse
                        ToolTip.text: modelData.nome
                    }
                }
            }
        }
    }

    Component.onCompleted: arquivos.atualizarSistema()

    // atualiza som/rede de vez em quando
    Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: arquivos.atualizarSistema()
    }

    // ---- menu de contexto ----------------------------------------------------
    Menu {
        id: menu
        property int contexto: -1
        MenuItem { text: "Abrir"; onTriggered: arquivos.abrir(menu.contexto) }
        MenuItem { text: "Abrir com…"; onTriggered: dialogoAbrirCom.abrir(menu.contexto) }
        MenuSeparator {}
        MenuItem { text: "Copiar        Ctrl+C"; onTriggered: arquivos.copiar(menu.contexto) }
        MenuItem { text: "Cortar        Ctrl+X"; onTriggered: arquivos.cortar(menu.contexto) }
        MenuItem { text: "Criar atalho"; onTriggered: arquivos.criarAtalho(menu.contexto) }
        MenuSeparator {}
        MenuItem { text: "Etiquetar…"; onTriggered: dialogoEtiquetar.abrir(menu.contexto) }
        MenuItem { text: "Remover etiquetas"; onTriggered: arquivos.removerEtiquetasDoItem(menu.contexto) }
        MenuSeparator {}
        MenuItem {
            text: "Tirar do Cofre"
            visible: arquivos.caminho.indexOf("carinaeos/cofre") !== -1
            onTriggered: arquivos.tirarDoCofre(menu.contexto)
        }
        MenuItem { text: "Bloquear (pede senha sempre)"; onTriggered: arquivos.bloquear(menu.contexto, true) }
        MenuItem { text: "Desbloquear permanentemente"; onTriggered: arquivos.bloquear(menu.contexto, false) }
        MenuItem { text: "Colar         Ctrl+V"; onTriggered: arquivos.colar() }
        MenuSeparator {}
        MenuItem { text: "Renomear      F2"; onTriggered: dialogoRenomear.abrir(menu.contexto) }
        MenuItem { text: "Mover para a lixeira   Del"; onTriggered: arquivos.lixeira(menu.contexto) }
        MenuItem { text: "Apagar definitivamente   Shift+Del"; onTriggered: arquivos.apagar(menu.contexto, true) }
        MenuSeparator {}
        MenuItem { text: "Propriedades"; onTriggered: arquivos.propriedades(menu.contexto) }
        MenuSeparator {}
        MenuItem { text: "Nova pasta    Ctrl+Shift+N"; onTriggered: arquivos.novaPasta() }
        MenuSeparator {}
        MenuItem { text: "Atualizar     F5"; onTriggered: arquivos.recarregar() }
    }

    // ---- diálogo: etiquetar um item -------------------------------------------
    Dialog {
        id: dialogoEtiquetar
        title: "Etiquetar"
        modal: true
        anchors.centerIn: parent
        width: 400

        property int alvo: -1
        property int escolhida: -1

        function abrir(i) {
            if (i < 0) return
            alvo = i
            escolhida = -1
            open()
        }

        contentItem: Column {
            spacing: 8
            Text {
                text: dialogoEtiquetar.alvo >= 0 && arquivos.itens[dialogoEtiquetar.alvo]
                      ? arquivos.itens[dialogoEtiquetar.alvo].nome : ""
                color: janela.texto
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideMiddle
            }
            Repeater {
                model: arquivos.etiquetas
                delegate: Rectangle {
                    width: parent.width
                    height: 32
                    radius: 4
                    color: dialogoEtiquetar.escolhida === index ? janela.selecao
                         : ratoEtq.containsMouse ? janela.hover : "transparent"
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        spacing: 9
                        Image {
                            source: "image://icones/" + modelData.icone + janela.cache
                            width: 18; height: 18
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: modelData.nome
                            color: janela.texto
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        id: ratoEtq
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: dialogoEtiquetar.escolhida = index
                    }
                }
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: if (escolhida >= 0 && alvo >= 0) arquivos.etiquetar(alvo, escolhida)
    }

    // ---- menu do fundo (clique direito na área vazia) -------------------------
    Menu {
        id: menuFundo
        MenuItem { text: "Nova pasta        Ctrl+Shift+N"; onTriggered: arquivos.novaPasta() }
        MenuItem { text: "Colar             Ctrl+V"; onTriggered: arquivos.colar() }
        MenuSeparator {}
        MenuItem { text: "Mostrar ocultos   Ctrl+H"; onTriggered: arquivos.alternarOcultos(); checkable: true; checked: arquivos.ocultos }
        MenuItem { text: "Atualizar         F5"; onTriggered: arquivos.recarregar() }
        MenuSeparator {}
        MenuItem { text: "Propriedades desta pasta"; onTriggered: arquivos.propriedadesPasta() }
    }

    // ---- menu de uma etiqueta -------------------------------------------------
    Menu {
        id: menuEtiqueta
        property int etqIndice: -1
        MenuItem { text: "Renomear etiqueta…"; onTriggered: dialogoEtiqueta.editar(menuEtiqueta.etqIndice) }
        MenuItem { text: "Cor e ícone…"; onTriggered: dialogoEtiqueta.editar(menuEtiqueta.etqIndice) }
        MenuSeparator {}
        MenuItem { text: "Remover da lista"; onTriggered: arquivos.removerEtiqueta(menuEtiqueta.etqIndice) }
    }

    // ---- diálogo de etiqueta (nova / editar) ---------------------------------
    Dialog {
        id: dialogoEtiqueta
        title: indice < 0 ? "Nova etiqueta" : "Editar etiqueta"
        modal: true
        anchors.centerIn: parent
        width: 460

        property int indice: -1
        property string cor: Tema.c("#3498db")
        property string icone: "folder"

        function nova() {
            indice = -1
            campoEtq.text = ""
            cor = Tema.c("#3498db")
            icone = "folder"
            open()
            campoEtq.forceActiveFocus()
        }

        function editar(i) {
            const e = arquivos.etiquetas[i]
            if (!e) return
            indice = i
            campoEtq.text = e.nome
            cor = e.cor
            icone = e.icone
            open()
            campoEtq.forceActiveFocus()
            campoEtq.selectAll()
        }

        function corSemHash() { return cor.replace("#", "") }

        contentItem: Column {
            spacing: 10

            Text { text: "Nome"; color: janela.suave; font.pixelSize: 11 }
            TextField {
                id: campoEtq
                width: parent.width
                placeholderText: "Ex.: Trabalho"
            }

            Text { text: "Cor"; color: janela.suave; font.pixelSize: 11 }
            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [Tema.c("#e74c3c"), Tema.c("#e67e22"), Tema.c("#f1c40f"), Tema.c("#2ecc71"), Tema.c("#3498db"), Tema.c("#9b59b6"),
                            Tema.c("#95a5a6"), Tema.c("#ff6f91"), Tema.c("#00bcd4"), Tema.c("#8bc34a"), Tema.c("#ff9800"), Tema.c("#607d8b")]
                    delegate: Rectangle {
                        width: 26; height: 26; radius: 13
                        color: modelData
                        border.width: dialogoEtiqueta.cor === modelData ? 3 : 0
                        border.color: janela.texto
                        MouseArea { anchors.fill: parent; onClicked: dialogoEtiqueta.cor = modelData }
                    }
                }
            }

            Text { text: "Ícone"; color: janela.suave; font.pixelSize: 11 }
            Row {
                spacing: 8
                Repeater {
                    model: ["folder", "folder-documents", "tag", "starred", "bookmark", "emblem-favorite"]
                    delegate: Rectangle {
                        width: 36; height: 36; radius: 6
                        color: dialogoEtiqueta.icone === modelData ? janela.selecao : "transparent"
                        border.color: janela.linha
                        Image {
                            anchors.centerIn: parent
                            source: "image://icones/etq:" + dialogoEtiqueta.corSemHash() + ":" + modelData
                            width: 20; height: 20
                        }
                        MouseArea { anchors.fill: parent; onClicked: dialogoEtiqueta.icone = modelData }
                    }
                }
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: {
            if (indice < 0) {
                arquivos.criarEtiqueta(campoEtq.text, cor, icone)
            } else {
                arquivos.mudarEtiqueta(indice, campoEtq.text, cor, icone)
            }
        }
    }

    // ---- abrir com… -------------------------------------------------------------
    Dialog {
        id: dialogoAbrirCom
        title: "Abrir com"
        modal: true
        anchors.centerIn: parent
        width: 420

        property int alvo: -1
        property int escolhida: 0
        property var apps: []
        property bool sempre: false

        function abrir(i) {
            if (i < 0) return
            alvo = i
            escolhida = 0
            apps = arquivos.aplicacoesPara(i)
            sempre = false
            open()
        }

        contentItem: Column {
            spacing: 6

            Text {
                text: dialogoAbrirCom.alvo >= 0 && arquivos.itens[dialogoAbrirCom.alvo]
                      ? arquivos.itens[dialogoAbrirCom.alvo].nome : ""
                color: janela.texto
                font.pixelSize: 12
                elide: Text.ElideMiddle
                width: parent.width
            }

            Rectangle {
                width: parent.width
                height: 180
                color: "transparent"

                ListView {
                    anchors.fill: parent
                    model: dialogoAbrirCom.apps
                    clip: true

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 32
                        radius: 4
                        color: dialogoAbrirCom.escolhida === index ? janela.selecao
                             : ratoApp.containsMouse ? janela.hover : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            spacing: 8
                            Image {
                                source: "image://icones/" + (modelData.icone || "application-x-executable") + janela.cache
                                width: 16; height: 16
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: modelData.nome + (modelData.predefinida ? "  (predefinida)" : "")
                                color: janela.texto
                                font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: ratoApp
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: dialogoAbrirCom.escolhida = index
                            onDoubleClicked: {
                                dialogoAbrirCom.escolhida = index
                                arquivos.abrirCom(dialogoAbrirCom.alvo, modelData.id, dialogoAbrirCom.sempre)
                                dialogoAbrirCom.close()
                            }
                        }
                    }
                }
            }

            CheckBox {
                id: abertoSempre
                text: "Usar sempre este programa para este tipo de ficheiro"
                font.pixelSize: 11
                checked: dialogoAbrirCom.sempre
                onToggled: dialogoAbrirCom.sempre = checked
            }

            Text {
                visible: dialogoAbrirCom.apps.length === 0
                text: "Nenhum programa encontrado para este tipo."
                color: janela.suave
                font.pixelSize: 11
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: {
            if (apps.length > 0 && escolhida >= 0) {
                arquivos.abrirCom(alvo, apps[escolhida].id, sempre)
            }
        }
    }

    // ---- senha da rede ---------------------------------------------------------
    Dialog {
        id: dialogoSenhaRede
        title: "Senha da rede"
        modal: true
        anchors.centerIn: parent
        width: 420

        property int indice: -1

        function abrir(i, nome) {
            indice = i
            textoRede.text = "Senha para " + nome
            campoSenhaRede.text = ""
            open()
            campoSenhaRede.forceActiveFocus()
        }

        contentItem: Column {
            spacing: 10
            Text {
                id: textoRede
                color: janela.texto
                font.pixelSize: 12
                width: parent.width
                wrapMode: Text.WordWrap
            }
            TextField {
                id: campoSenhaRede
                width: parent.width
                echoMode: TextInput.Password
                placeholderText: "Senha"
                color: janela.texto
                onAccepted: {
                    arquivos.ligarComSenha(dialogoSenhaRede.indice, text)
                    dialogoSenhaRede.close()
                }
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: arquivos.ligarComSenha(indice, campoSenhaRede.text)
    }

    // ---- menu de vista --------------------------------------------------------
    Menu {
        id: menuVer
        MenuItem { text: "Detalhes"; onTriggered: arquivos.definirModo("detalhes"); checkable: true; checked: arquivos.modo === "detalhes" }
        MenuItem { text: "Ícones grandes"; onTriggered: arquivos.definirModo("icones"); checkable: true; checked: arquivos.modo === "icones" }
        MenuItem { text: "Ícones médios"; onTriggered: arquivos.definirModo("medios"); checkable: true; checked: arquivos.modo === "medios" }
        MenuItem { text: "Lista"; onTriggered: arquivos.definirModo("lista"); checkable: true; checked: arquivos.modo === "lista" }
    }

    // ---- menu dos dispositivos de rede ---------------------------------------
    Menu {
        id: menuRede
        property int redeIndice: -1
        MenuItem { text: "Ligar"; onTriggered: arquivos.ligarRede(menuRede.redeIndice) }
        MenuItem { text: "Desligar"; onTriggered: arquivos.desligarRede(menuRede.redeIndice) }
        MenuSeparator {}
        MenuItem {
            text: "Remover da lista"
            onTriggered: arquivos.removerRede(menuRede.redeIndice)
        }
    }

    // ---- diálogo: adicionar servidor SMB --------------------------------------
    Dialog {
        id: dialogoRede
        title: "Adicionar servidor de rede"
        modal: true
        anchors.centerIn: parent
        width: 460

        function abrir() {
            campoNomeRede.text = ""
            campoUrlRede.text = "smb://"
            open()
            campoNomeRede.forceActiveFocus()
        }

        contentItem: Column {
            spacing: 10
            Text { text: "Nome (como queres que apareça)"; color: janela.suave; font.pixelSize: 11 }
            TextField {
                id: campoNomeRede
                width: parent.width
                placeholderText: "Ex.: Servidor da sala"
            }
            Text { text: "Endereço"; color: janela.suave; font.pixelSize: 11 }
            TextField {
                id: campoUrlRede
                width: parent.width
                placeholderText: "smb://utilizador@192.168.1.14/HD"
            }
            Text {
                text: "A senha é pedida pelo sistema ao ligar (podes guardá-la no gestor de chaves)."
                color: janela.suave
                font.pixelSize: 10
                width: parent.width
                wrapMode: Text.WordWrap
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: arquivos.adicionarRede(campoNomeRede.text, campoUrlRede.text)
    }

    // ---- diálogo de renomear -------------------------------------------------
    Dialog {
        id: dialogoRenomear
        title: "Renomear"
        modal: true
        anchors.centerIn: parent
        width: 380
        property int alvo: -1

        function abrir(i) {
            if (i < 0) return
            alvo = i
            campoNome.text = arquivos.itens[i].nome
            open()
            campoNome.forceActiveFocus()
            campoNome.selectAll()
        }

        contentItem: TextField {
            id: campoNome
            onAccepted: {
                arquivos.renomear(dialogoRenomear.alvo, text)
                dialogoRenomear.close()
            }
        }

        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: arquivos.renomear(alvo, campoNome.text)
    }

    // ---- aviso rápido ---------------------------------------------------------
    Rectangle {
        id: aviso
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
        anchors.horizontalCenter: parent.horizontalCenter
        width: textoAviso.implicitWidth + 28
        height: 36
        radius: 18
        color: Tema.c("#323232")
        opacity: visivel ? 1 : 0
        property bool visivel: false
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Text {
            id: textoAviso
            anchors.centerIn: parent
            color: Tema.c("#ffffff")
            font.pixelSize: 12
        }

        Timer {
            id: esconde
            interval: 2500
            onTriggered: aviso.visivel = false
        }
    }

    Connections {
        target: arquivos
        function onAviso(msg) {
            textoAviso.text = msg
            aviso.visivel = true
            esconde.restart()
        }
        function onMudou() {
            if (arquivos.selecao.length > 0 && janela.selecionado !== arquivos.selecao[0]) {
                janela.selecionado = arquivos.selecao[0]
            }
        }
        function onPedeSenha(indice, nome) {
            dialogoSenhaRede.abrir(indice, nome)
        }
        function onCaminhoMudou() {
            // sair do modo de edição e repor o caminho novo (ficava vazio)
            janela.editandoCaminho = false
            campoCaminho.text = arquivos.caminho
            campoPesquisa.text = ""
            janela.selecionado = -1
            janela.title = arquivos.caminho === "/" ? "Carinae Arquivos" : arquivos.caminho.split("/").pop()
        }
    }

    // ---- atalhos -------------------------------------------------------------
    Shortcut { sequence: "Backspace"; onActivated: arquivos.subir() }
    Shortcut { sequence: "Alt+Left"; onActivated: arquivos.voltar() }
    Shortcut { sequence: "Alt+Right"; onActivated: arquivos.avancar() }
    Shortcut { sequence: "F5"; onActivated: arquivos.recarregar() }
    Shortcut { sequence: "Delete"; onActivated: arquivos.apagarSelecao(false) }
    Shortcut { sequence: "Shift+Delete"; onActivated: arquivos.apagarSelecao(true) }
    Shortcut { sequence: "Ctrl+H"; onActivated: arquivos.alternarOcultos() }
    Shortcut {
        sequence: "Ctrl+L"
        onActivated: {
            janela.editandoCaminho = true
            campoCaminho.text = arquivos.caminho
            campoCaminho.forceActiveFocus()
            campoCaminho.selectAll()
        }
    }
    Shortcut { sequence: "F2"; onActivated: if (janela.selecionado >= 0) dialogoRenomear.abrir(janela.selecionado) }
    Shortcut { sequence: "Ctrl+C"; onActivated: arquivos.copiarSelecao(false) }
    Shortcut { sequence: "Ctrl+X"; onActivated: arquivos.copiarSelecao(true) }
    Shortcut { sequence: "Ctrl+V"; onActivated: arquivos.colar() }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: arquivos.novaPasta() }
    Shortcut { sequence: "Return"; onActivated: if (janela.selecionado >= 0) arquivos.abrir(janela.selecionado) }
}
