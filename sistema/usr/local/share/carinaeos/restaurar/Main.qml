// CarinaeOS - Restaurar uma cópia (a janela). O trabalho é do restaurar.py / /usr/lib/carinaeos/restaurar.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: janela
    width: 760; height: 600
    minimumWidth: 620; minimumHeight: 480
    visible: true
    title: "Restaurar uma cópia"
    color: c.fundo

    QtObject {
        id: c
        readonly property color fundo: "#f6f6f8"
        readonly property color cartao: "#ffffff"
        readonly property color linha: "#e3e3e8"
        readonly property color texto: "#1d1d1f"
        readonly property color texto2: "#6e6e73"
        readonly property color roxo: "#7c4dff"
        readonly property color roxoClaro: "#efe9ff"
        readonly property color perigo: "#d70015"
    }
    font.family: "Inter"
    font.pixelSize: 14

    // a barra de progresso do CarinaeOS: com valor (0 a 1) ou, com valor < 0, uma faixa que corre (a trabalhar)
    component Barra: Rectangle {
        id: br
        property real valor: -1
        implicitHeight: 8
        radius: 4
        color: c.linha
        clip: true
        Rectangle {
            visible: br.valor >= 0
            height: parent.height; radius: 4; color: c.roxo
            width: parent.width * Math.max(0, Math.min(1, br.valor))
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            id: faixa
            visible: br.valor < 0
            height: parent.height; radius: 4; color: c.roxo
            width: parent.width * 0.3
            NumberAnimation on x {
                running: faixa.visible; loops: Animation.Infinite
                from: -faixa.width; to: br.width; duration: 1300; easing.type: Easing.InOutQuad
            }
        }
    }

    component Botao: Rectangle {
        id: b
        property string texto
        property bool destaque: false
        property bool perigo: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(120, tb.implicitWidth + 36); implicitHeight: 38
        radius: 8
        opacity: ativo ? 1 : 0.45
        color: destaque ? (perigo ? c.perigo : c.roxo) : (rb.containsMouse ? "#ececf0" : c.cartao)
        border.width: destaque ? 0 : 1; border.color: c.linha
        Text { id: tb; anchors.centerIn: parent; text: b.texto; color: b.destaque ? "white" : c.texto; font.pixelSize: 14; font.weight: Font.Medium }
        MouseArea { id: rb; anchors.fill: parent; hoverEnabled: true; enabled: b.ativo; cursorShape: Qt.PointingHandCursor; onClicked: b.clicado() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 16

        // cabeçalho
        RowLayout {
            spacing: 14
            Image { source: "file:///usr/share/icons/hicolor/scalable/apps/carinaeos-restaurar.svg"; sourceSize: Qt.size(96, 96)
                    Layout.preferredWidth: 48; Layout.preferredHeight: 48 }
            ColumnLayout {
                spacing: 2
                Text { text: "Restaurar uma cópia"; font.pixelSize: 22; font.weight: Font.DemiBold; color: c.texto }
                Text {
                    color: c.texto2
                    text: ({ procurar: "A procurar as cópias guardadas nos discos e pens…",
                             escolher: "Escolha a cópia que quer pôr de volta, ou indique onde ela está (também num disco na rede).",
                             senha: "Escreva a senha que usou ao guardar a cópia.",
                             disco: "Escolha o disco onde o sistema vai ficar.",
                             aplicar: "A restaurar. Não desligue o computador.",
                             feito: "Pronto." })[restaurar.estado] || ""
                }
            }
        }

        Rectangle {
            visible: restaurar.erro !== ""
            Layout.fillWidth: true
            implicitHeight: txErro.implicitHeight + 20
            radius: 8; color: "#fff0f0"; border.width: 1; border.color: "#ffc9c9"
            Text { id: txErro; anchors.fill: parent; anchors.margins: 10; text: restaurar.erro; color: c.perigo; wrapMode: Text.WordWrap }
        }

        // ---- 1. a procurar / escolher a cópia -------------------------------------------------------------
        Item {
            visible: restaurar.estado === "procurar" || restaurar.estado === "escolher"
            Layout.fillWidth: true; Layout.fillHeight: true
            BusyIndicator { anchors.centerIn: parent; running: restaurar.estado === "procurar"; visible: running }
            Text {
                anchors.centerIn: parent; width: parent.width - 40
                visible: restaurar.estado === "escolher" && restaurar.copias.length === 0
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: c.texto2
                text: "Não encontrei nenhuma cópia nos discos e pens deste computador.\n\nSe a cópia está num disco na rede (ou noutro sítio), carregue em «Escolher o ficheiro…» e indique onde está o ficheiro CarinaeOS-restauro-….carinae (na Rede do Documentos)."
            }
            ListView {
                anchors.fill: parent
                clip: true; spacing: 10
                model: restaurar.estado === "escolher" ? restaurar.copias : []
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width; height: 92
                    radius: 10; color: rc.containsMouse ? c.roxoClaro : c.cartao
                    border.width: 1; border.color: rc.containsMouse ? c.roxo : c.linha
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 14; spacing: 4
                        Text { text: modelData.comentario || "Ponto de restauro"; font.pixelSize: 16; font.weight: Font.DemiBold; color: c.texto; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: "De " + modelData.data + (modelData.computador ? "  ·  computador «" + modelData.computador + "»" : ""); color: c.texto2 }
                        Text {
                            color: c.texto2
                            text: "Sistema: " + modelData.sistemaTexto + (modelData.pastas_pessoais ? "  ·  com as pastas pessoais" : "  ·  sem as pastas pessoais")
                                  + "  ·  ficheiro de " + modelData.tamanhoTexto + " em " + modelData.dispositivo
                        }
                    }
                    MouseArea { id: rc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { campoSenha.text = ""; restaurar.escolher(index) } }
                }
            }
        }

        // ---- 2. a senha -------------------------------------------------------------------------------------
        ColumnLayout {
            visible: restaurar.estado === "senha"
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 12
            Text { text: "Cópia: " + (restaurar.copia.comentario || "") + " — " + (restaurar.copia.data || ""); color: c.texto }
            TextField {
                id: campoSenha
                Layout.fillWidth: true; Layout.preferredHeight: 40
                echoMode: TextInput.Password
                placeholderText: "Senha da cópia"
                font.pixelSize: 15
                onAccepted: if (text.length) restaurar.confirmarSenha(text)
                background: Rectangle { radius: 8; color: c.cartao; border.width: campoSenha.activeFocus ? 2 : 1; border.color: campoSenha.activeFocus ? c.roxo : c.linha }
            }
            Barra { Layout.fillWidth: true; valor: -1; visible: restaurar.ocupado && restaurar.erro === "" }
            Text { text: restaurar.passo; color: c.texto2; visible: restaurar.ocupado && restaurar.passo.indexOf("senha") >= 0 && restaurar.erro === "" }
            Item { Layout.fillHeight: true }
        }

        // ---- 3. o disco -------------------------------------------------------------------------------------
        ColumnLayout {
            id: escolhaDisco
            visible: restaurar.estado === "disco"
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 10
            property string disco: ""
            property bool percebi: false
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; color: c.perigo; font.weight: Font.Medium
                text: "Atenção: o disco escolhido é apagado por inteiro (todas as partições, sistemas e ficheiros que lá estão) e fica só com o CarinaeOS da cópia."
            }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 8
                model: restaurar.discos
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width; height: 64
                    radius: 10
                    readonly property bool sel: escolhaDisco.disco === modelData.nome
                    opacity: modelData.cabe ? 1 : 0.5
                    color: sel ? c.roxoClaro : c.cartao
                    border.width: sel ? 2 : 1; border.color: sel ? c.roxo : c.linha
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12; spacing: 2
                        Text { text: (modelData.modelo || "Disco") + "  —  " + modelData.tamanhoTexto; font.weight: Font.DemiBold; color: c.texto }
                        Text { text: modelData.tipo + "  ·  /dev/" + modelData.nome + (modelData.cabe ? "" : "  ·  pequeno demais para esta cópia"); color: c.texto2 }
                    }
                    MouseArea { anchors.fill: parent; enabled: modelData.cabe; cursorShape: Qt.PointingHandCursor
                                onClicked: { escolhaDisco.disco = modelData.nome; escolhaDisco.percebi = false } }
                }
            }
            Row {
                spacing: 10
                visible: escolhaDisco.disco !== ""
                Rectangle {
                    width: 22; height: 22; radius: 5; anchors.verticalCenter: parent.verticalCenter
                    color: escolhaDisco.percebi ? c.perigo : "transparent"; border.width: escolhaDisco.percebi ? 0 : 2; border.color: c.texto2
                    Text { anchors.centerIn: parent; text: "✓"; color: "white"; visible: escolhaDisco.percebi; font.pixelSize: 14 }
                    MouseArea { anchors.fill: parent; onClicked: escolhaDisco.percebi = !escolhaDisco.percebi }
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Percebo que tudo o que está em /dev/" + escolhaDisco.disco + " vai ser apagado"; color: c.texto
                       MouseArea { anchors.fill: parent; onClicked: escolhaDisco.percebi = !escolhaDisco.percebi } }
            }
        }

        // ---- 4. a restaurar / feito ------------------------------------------------------------------------
        ColumnLayout {
            visible: restaurar.estado === "aplicar" || restaurar.estado === "feito"
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 16
            Item { Layout.fillHeight: true }
            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: restaurar.estado === "aplicar" && restaurar.progresso >= 0
                text: Math.round(restaurar.progresso * 100) + " %"
                font.pixelSize: 34; font.weight: Font.Light; color: c.texto
            }
            Barra {
                Layout.fillWidth: true; Layout.leftMargin: 40; Layout.rightMargin: 40
                visible: restaurar.estado === "aplicar"
                valor: restaurar.progresso
            }
            Text {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                font.pixelSize: restaurar.estado === "feito" ? 18 : 15; color: c.texto
                text: restaurar.estado === "feito"
                      ? "O sistema foi restaurado.\nTire a pen da ISO e reinicie o computador: ele volta a arrancar tal como estava na cópia."
                      : restaurar.passo.replace(/ \d+% /, " ")
            }
            Item { Layout.fillHeight: true }
        }

        // ---- botões -----------------------------------------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Botao { texto: "Voltar"; visible: restaurar.estado === "senha" || restaurar.estado === "disco"; onClicado: restaurar.voltar() }
            Botao { texto: "Procurar outra vez"; visible: restaurar.estado === "escolher"; onClicado: restaurar.procurar() }
            Botao { texto: "Escolher o ficheiro…"; visible: restaurar.estado === "escolher"; onClicado: restaurar.escolherFicheiro() }
            Item { Layout.fillWidth: true }
            Botao { texto: "Continuar"; destaque: true; visible: restaurar.estado === "senha"; ativo: campoSenha.text.length > 0 && !restaurar.ocupado
                    onClicado: restaurar.confirmarSenha(campoSenha.text) }
            Botao { texto: "Apagar o disco e restaurar"; destaque: true; perigo: true; visible: restaurar.estado === "disco"
                    ativo: escolhaDisco.disco !== "" && escolhaDisco.percebi
                    onClicado: restaurar.restaurarEm(escolhaDisco.disco) }
            Botao { texto: "Reiniciar agora"; destaque: true; visible: restaurar.estado === "feito"; onClicado: restaurar.reiniciar() }
        }
    }
}
