// CarinaeOS - ecra de entrada (SDDM, Qt 6), ao estilo do macOS:
//   em cima o lótus e o nome CarinaeOS, a data e as horas; em baixo o(s) utilizador(es)
//   com a foto redonda, o nome e o campo da senha; no fundo os
//   botoes Suspender / Reiniciar / Desligar. Fundo de Eta Carinae desfocado.
// Tudo e medido a partir do tamanho do ecra (fica nitido ate em 4K).
import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Rectangle {
    id: raiz
    width: 1920
    height: 1080
    color: "black"

    // escala: 1.0 num ecra de 1440x900 (pontos de referencia do macOS)
    readonly property real s: Math.max(0.6, Math.min(width / 1440, height / 900))
    readonly property string letra: config.font ? config.font : "Inter"
    property int indiceUtilizador: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int indiceSessao: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property var nomes: []        // nomes de login, por indice do userModel
    property var sessoes: []      // nomes das sessoes, por indice
    // com dois ou mais ecrãs, a entrada aparece só no principal (nos outros fica o céu e as horas)
    readonly property bool principal: typeof primaryScreen === "undefined" ? true : primaryScreen
    // o nome de cada sessão tal como ela se chama (só ficam as do CarinaeOS: a X11 e a Wayland);
    // só os nomes técnicos do Plasma, se voltarem a aparecer, ganham um nome mais claro
    function nomeSessao(n) {
        if (/^plasma/i.test(n) && /wayland/i.test(n)) return "Plasma (Wayland)"
        if (/^plasma/i.test(n)) return "Plasma (X11)"
        return n
    }
    property date agora: new Date()
    property bool aEntrar: false

    function entrar() {
        if (raiz.aEntrar || raiz.nomes[raiz.indiceUtilizador] === undefined) return
        raiz.aEntrar = true
        aviso.text = ""
        sddm.login(raiz.nomes[raiz.indiceUtilizador], senha.text, raiz.indiceSessao)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            raiz.aEntrar = false
            senha.text = ""
            aviso.text = "Senha incorreta"
            abanar.restart()
            senha.forceActiveFocus()
        }
        function onLoginSucceeded() { aviso.text = "" }
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: raiz.agora = new Date() }

    // ---- fundo -------------------------------------------------------------
    Image {
        id: fundo
        anchors.fill: parent
        source: config.background ? config.background : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: raiz.width
        sourceSize.height: raiz.height
        // fica visivel por baixo: se o desfoque nao funcionar, ve-se o fundo
    }
    MultiEffect {
        anchors.fill: parent
        source: fundo
        autoPaddingEnabled: false
        blurEnabled: false
        blurMax: 64
        blur: 0.55
        brightness: -0.12
        saturation: 0.15
    }

    // ---- topo: o lótus e o nome do sistema, a data e as horas -------------
    // um véu escuro e suave por trás: o branco lê-se bem também por cima de papéis claros
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height * 0.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#59000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }
    }
    Column {
        id: topo
        anchors.horizontalCenter: parent.horizontalCenter
        y: 44 * raiz.s
        spacing: 2 * raiz.s

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: config.logo ? config.logo : ""
            width: 74 * raiz.s; height: width
            sourceSize.width: width * 2; sourceSize.height: height * 2
            smooth: true
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "CarinaeOS"
            color: "#f6f2ff"
            font.family: raiz.letra
            font.pixelSize: 34 * raiz.s
            font.weight: Font.Light
            font.letterSpacing: 2 * raiz.s
            topPadding: 4 * raiz.s
        }
        Item { width: 1; height: 16 * raiz.s }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            property string d: (Qt.locale().name.indexOf("pt") === 0 ? Qt.locale() : Qt.locale("pt_BR")).toString(raiz.agora, "dddd, d 'de' MMMM")
            text: d.charAt(0).toUpperCase() + d.slice(1)
            color: "#f2ffffff"
            font.family: raiz.letra
            font.pixelSize: 19 * raiz.s
            font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(raiz.agora, "HH:mm")
            color: "#ecffffff"
            font.family: raiz.letra
            font.pixelSize: 92 * raiz.s
            font.weight: Font.Bold
            font.letterSpacing: -2 * raiz.s
        }
    }

    // nomes das sessoes (Plasma Wayland, Plasma X11...), sem mostrar nada
    Repeater {
        model: sessionModel
        delegate: Item {
            Component.onCompleted: { var a = raiz.sessoes.slice(); a[index] = raiz.nomeSessao(model.name); raiz.sessoes = a }
        }
    }

    // ---- baixo: o utilizador e a senha ----------------------------------------
    // 23/12: o campo de entrada num cartão de vidro (como pediu o Leo): a foto redonda com um aro na cor do lótus
    // meio por cima do cartão, o nome por baixo e a senha numa pílula escura com o botão redondo de entrar.
    // O resto do ecrã (lótus, data, horas, sessão, teclado, energia) fica como estava.
    // 24/12: a cor é a do lótus (o lilás do lotus.svg: #efe6ff → #a98bff), não verde-água
    readonly property color acento: "#a98bff"
    readonly property color acentoClaro: "#c9b6ff"
    property var nomesReais: []
    property var fotos: []
    // os dados de cada utilizador (nome de login, nome a mostrar, foto), sem desenhar nada
    Repeater {
        model: userModel
        delegate: Item {
            Component.onCompleted: {
                var a = raiz.nomes.slice(); a[index] = model.name; raiz.nomes = a
                var b = raiz.nomesReais.slice(); b[index] = model.realName ? model.realName : model.name; raiz.nomesReais = b
                var c = raiz.fotos.slice(); c[index] = model.icon ? String(model.icon) : ""; raiz.fotos = c
            }
        }
    }

    // a foto redonda (com a máscara); serve para o utilizador escolhido e para os outros
    component Foto: Item {
        id: f
        property string fonte: ""
        property real aro: 0
        property color corAro: raiz.acento
        Image {
            id: img
            anchors.fill: parent
            anchors.margins: f.aro
            source: f.fonte
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 256; sourceSize.height: 256
            visible: false
            layer.enabled: true
        }
        Rectangle {
            id: mascaraFoto
            anchors.fill: img
            radius: width / 2
            visible: false
            layer.enabled: true
        }
        Rectangle {      // o fundo e o aro
            anchors.fill: parent
            radius: width / 2
            color: "#33101a1d"
            border.color: f.corAro
            border.width: f.aro
        }
        MultiEffect {
            anchors.fill: img
            source: img
            maskEnabled: true
            maskSource: mascaraFoto
            visible: img.status === Image.Ready
        }
        Image {
            anchors.fill: img
            source: "icones/utilizador.svg"
            sourceSize.width: 256; sourceSize.height: 256
            visible: img.status !== Image.Ready
        }
    }

    Column {
        id: blocoEntrada
        visible: raiz.principal
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: barraEnergia.top
        anchors.bottomMargin: 56 * raiz.s
        spacing: 12 * raiz.s

        Item {
            id: cartaoTodo
            readonly property real d: 82 * raiz.s       // a foto
            anchors.horizontalCenter: parent.horizontalCenter
            width: 292 * raiz.s
            height: d / 2 + cartao.height

            // vidro fosco: o fundo por trás do cartão, desfocado (se o desfoque falhar, fica só o cartão translúcido)
            ShaderEffectSource {
                id: vidroFonte
                visible: false
                sourceItem: fundo
                sourceRect: Qt.rect(blocoEntrada.x + cartaoTodo.x, blocoEntrada.y + cartaoTodo.y + cartao.y, cartao.width, cartao.height)
                width: cartao.width; height: cartao.height
            }
            Rectangle {
                id: mascaraVidro
                width: cartao.width; height: cartao.height
                radius: cartao.radius
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                x: cartao.x; y: cartao.y
                width: cartao.width; height: cartao.height
                source: vidroFonte
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1.0
                blurMax: 48
                saturation: 0.2
                maskEnabled: true
                maskSource: mascaraVidro
            }
            // o cartão de vidro
            Rectangle {
                id: cartao
                y: cartaoTodo.d / 2
                width: parent.width
                height: cartaoTodo.d / 2 + 8 * raiz.s + nome.height + 12 * raiz.s + caixaSenha.height + 16 * raiz.s
                radius: 12 * raiz.s
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#4d8a9aa0" }
                    GradientStop { position: 1.0; color: "#3346565c" }
                }
                border.color: "#38ffffff"
                border.width: Math.max(1, raiz.s * 0.8)
            }
            Foto {
                id: fotoEscolhida
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: cartaoTodo.d; height: width
                fonte: raiz.fotos[raiz.indiceUtilizador] || ""
                aro: Math.max(2, 2.5 * raiz.s)
            }
            Text {
                id: nome
                anchors.horizontalCenter: parent.horizontalCenter
                y: cartaoTodo.d + 8 * raiz.s
                text: raiz.nomesReais[raiz.indiceUtilizador] || raiz.nomes[raiz.indiceUtilizador] || ""
                color: "white"
                font.family: raiz.letra
                font.pixelSize: 15 * raiz.s
                font.weight: Font.Medium
                style: Text.Raised; styleColor: "#30000000"
            }

            // a senha: uma pílula escura, com o aro lilás (do lótus) quando se escreve
            Item {
                id: caixaSenha
                anchors.horizontalCenter: parent.horizontalCenter
                y: nome.y + nome.height + 12 * raiz.s
                width: parent.width - 28 * raiz.s
                height: 38 * raiz.s

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: "#d9142024"
                    border.color: senha.activeFocus ? raiz.acento : "#4dffffff"
                    border.width: Math.max(1.5, 2 * raiz.s)
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                }
                TextField {
                    id: senha
                    anchors.fill: parent
                    anchors.leftMargin: 15 * raiz.s
                    anchors.rightMargin: 40 * raiz.s
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    color: "white"
                    font.family: raiz.letra
                    font.pixelSize: 13.5 * raiz.s
                    font.letterSpacing: echoMode === TextInput.Password && text.length > 0 ? 2 * raiz.s : 0
                    horizontalAlignment: TextInput.AlignLeft
                    verticalAlignment: TextInput.AlignVCenter
                    leftPadding: 0
                    background: Item {}
                    selectByMouse: true
                    enabled: !raiz.aEntrar
                    focus: true
                    onAccepted: raiz.entrar()
                    Keys.onEscapePressed: { text = ""; aviso.text = "" }
                    Component.onCompleted: forceActiveFocus()
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 15 * raiz.s
                    anchors.verticalCenter: parent.verticalCenter
                    visible: senha.text.length === 0
                    text: "Senha"
                    color: "#a8ffffff"
                    font.family: raiz.letra
                    font.pixelSize: 13.5 * raiz.s
                }
                // o botão de entrar: redondo, no lilás do lótus (de cima para baixo, como a flor), sempre à vista
                Rectangle {
                    width: 28 * raiz.s; height: width
                    radius: width / 2
                    anchors.right: parent.right
                    anchors.rightMargin: 5 * raiz.s
                    anchors.verticalCenter: parent.verticalCenter
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: botaoEntrar.containsMouse ? Qt.lighter(raiz.acentoClaro, 1.08) : raiz.acentoClaro }
                        GradientStop { position: 1.0; color: botaoEntrar.containsMouse ? Qt.lighter(raiz.acento, 1.08) : raiz.acento }
                    }
                    opacity: senha.text.length > 0 ? 1 : 0.75
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Image {
                        anchors.centerIn: parent
                        source: "icones/seta.svg"
                        width: parent.width * 0.56; height: width
                        sourceSize.width: 64; sourceSize.height: 64
                    }
                    MouseArea { id: botaoEntrar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: raiz.entrar() }
                }
                // abanar quando a senha esta errada (como no Mac)
                SequentialAnimation {
                    id: abanar
                    property real a: 14 * raiz.s
                    NumberAnimation { target: cartaoTodo; property: "anchors.horizontalCenterOffset"; to: -abanar.a; duration: 50 }
                    NumberAnimation { target: cartaoTodo; property: "anchors.horizontalCenterOffset"; to: abanar.a; duration: 70 }
                    NumberAnimation { target: cartaoTodo; property: "anchors.horizontalCenterOffset"; to: -abanar.a * 0.7; duration: 70 }
                    NumberAnimation { target: cartaoTodo; property: "anchors.horizontalCenterOffset"; to: abanar.a * 0.5; duration: 70 }
                    NumberAnimation { target: cartaoTodo; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
                }
            }
        }

        Text {
            id: aviso
            anchors.horizontalCenter: parent.horizontalCenter
            text: ""
            color: "#ffffffff"
            font.family: raiz.letra
            font.pixelSize: 12.5 * raiz.s
            height: 16 * raiz.s
            opacity: text.length > 0 ? 0.9 : 0
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: keyboard.capsLock
            text: "Caps Lock ativado"
            color: "#d8ffffff"
            font.family: raiz.letra
            font.pixelSize: 12 * raiz.s
        }
        // com mais do que um utilizador: os outros em pequeno, por baixo (clicar escolhe)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: raiz.nomes.length > 1
            spacing: 18 * raiz.s
            Repeater {
                model: raiz.nomes.length
                delegate: Column {
                    required property int index
                    visible: index !== raiz.indiceUtilizador
                    spacing: 4 * raiz.s
                    Foto {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40 * raiz.s; height: width
                        fonte: raiz.fotos[index] || ""
                        aro: Math.max(1, raiz.s)
                        corAro: "#59ffffff"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { raiz.indiceUtilizador = index; senha.text = ""; aviso.text = ""; senha.forceActiveFocus() }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: raiz.nomesReais[index] || raiz.nomes[index] || ""
                        color: "#d8ffffff"
                        font.family: raiz.letra
                        font.pixelSize: 11.5 * raiz.s
                    }
                }
            }
        }
    }

    // ---- fundo do ecra: Suspender / Reiniciar / Desligar --------------------
    Row {
        id: barraEnergia
        visible: raiz.principal
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * raiz.s
        spacing: 46 * raiz.s

        Repeater {
            model: [
                { nome: "Suspender", icone: "icones/suspender.svg", acao: "suspender" },
                { nome: "Reiniciar", icone: "icones/reiniciar.svg", acao: "reiniciar" },
                { nome: "Desligar",  icone: "icones/desligar.svg",  acao: "desligar" }
            ]
            delegate: Column {
                visible: modelData.acao === "suspender" ? sddm.canSuspend : modelData.acao === "reiniciar" ? sddm.canReboot : sddm.canPowerOff
                spacing: 7 * raiz.s
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40 * raiz.s; height: width; radius: width / 2
                    color: botao.containsMouse ? "#40ffffff" : "#24ffffff"
                    border.color: "#30ffffff"
                    border.width: Math.max(1, raiz.s * 0.8)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Image {
                        anchors.centerIn: parent
                        source: modelData.icone
                        width: parent.width * 0.5; height: width
                        sourceSize.width: 96; sourceSize.height: 96
                    }
                    MouseArea {
                        id: botao
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (modelData.acao === "suspender") sddm.suspend(); else if (modelData.acao === "reiniciar") sddm.reboot(); else sddm.powerOff() }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.nome
                    color: "#e6ffffff"
                    font.family: raiz.letra
                    font.pixelSize: 12 * raiz.s
                }
            }
        }
    }

    // ---- canto inferior direito: o teclado no ecrã (acessibilidade) -------------------------
    property bool tecladoAberto: false
    Text {
        id: botaoTeclado
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 22 * raiz.s
        visible: raiz.principal
        text: "⌨  Teclado"
        color: raiz.tecladoAberto ? "#ffb347" : "#d0ffffff"
        font.family: raiz.letra
        font.pixelSize: 14 * raiz.s
        MouseArea {
            anchors.fill: parent
            anchors.margins: -10
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                raiz.tecladoAberto = !raiz.tecladoAberto;
                senha.forceActiveFocus();
            }
        }
    }
    // o teclado do Qt (qt6-virtualkeyboard); se não estiver instalado, o ecrã de entrada funciona na mesma
    Loader {
        id: tecladoVirtual
        active: raiz.tecladoAberto
        source: "TecladoSddm.qml"
        width: Math.min(parent.width, 1100 * raiz.s)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: botaoTeclado.top
        anchors.bottomMargin: 8 * raiz.s
        onStatusChanged: if (status === Loader.Error) raiz.tecladoAberto = false
    }

    // ---- canto inferior esquerdo: sessao (clicar troca) --------------------
    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 22 * raiz.s
        visible: raiz.principal && raiz.sessoes.length > 1
        text: "Sessão: " + (raiz.sessoes[raiz.indiceSessao] || "") + "  ▾"
        color: "#d0ffffff"
        font.family: raiz.letra
        font.pixelSize: 14 * raiz.s
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: raiz.indiceSessao = (raiz.indiceSessao + 1) % raiz.sessoes.length
        }
    }
}
