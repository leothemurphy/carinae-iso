// CarinaeOS Shell — compositor Wayland (v0.5)
//   fundo com papel de parede · barra de arrasto por janela (título + ✕)
//   painel em baixo: ★ launcher · botões das janelas · ⏻ energia · relógio
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import "launcher"
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell
import "file:///usr/local/share/carinaeos/comum/tema"

WaylandCompositor {
    id: compositor
    socketName: "carinaeos-0"

    property var ecras: []
    readonly property var ecraSec: {
        for (let i = 0; i < ecras.length; ++i)
            if (!ecras[i].principal) return ecras[i];
        return null;
    }
    readonly property int menorX: {
        let m = 100000;
        for (let i = 0; i < ecras.length; ++i) m = Math.min(m, ecras[i].x);
        return m === 100000 ? 0 : m;
    }
    readonly property int desloc: {
        let menor = 100000, dx = 0;
        for (let i = 0; i < ecras.length; ++i) menor = Math.min(menor, ecras[i].x);
        for (let i = 0; i < ecras.length; ++i)
            if (ecras[i].principal) { dx = ecras[i].x - menor; break; }
        return dx;
    }
    Timer {
        interval: 900
        running: true
        repeat: true
        onTriggered: {
            const l = sistema.ecras();
            if (l.length !== compositor.ecras.length)
                compositor.ecras = l;
        }
    }
    readonly property int larguraTotal: {
        let m = 0;
        for (let i = 0; i < ecras.length; ++i) m = Math.max(m, ecras[i].x + ecras[i].largura);
        return m > 0 ? m : 1920;
    }
    readonly property int alturaTotal: {
        let m = 0;
        for (let i = 0; i < ecras.length; ++i) m = Math.max(m, ecras[i].altura);
        return m > 0 ? m : 1080;
    }
    readonly property int larguraPrincipal: {
        for (let i = 0; i < ecras.length; ++i)
            if (ecras[i].principal) return ecras[i].largura;
        return ecras.length > 0 ? ecras[0].largura : 1920;
    }
    readonly property int alturaPrincipal: {
        for (let i = 0; i < ecras.length; ++i)
            if (ecras[i].principal) return ecras[i].altura;
        return ecras.length > 0 ? ecras[0].altura : 1080;
    }
    property int proximoNivel: 1

    function paraFrente(indice) {
        const it = repetidor.itemAt(indice);
        if (it) it.zNivel = Math.min(900, ++compositor.proximoNivel);
    }

    WaylandOutput {
        sizeFollowsWindow: true

        window: WaylandOutputWindow {
            id: ecra
            flags: Qt.FramelessWindowHint
            x: 0
            y: 0
            width: compositor.larguraPrincipal
            height: compositor.alturaPrincipal
            visible: true
            color: Tema.c("#1d1726")

            // ---- fundo ----------------------------------------------------------
            Image {
                anchors.fill: parent
                source: sistema.papel ? "file://" + sistema.papel : ""
                fillMode: Image.PreserveAspectCrop
            }
            Rectangle {
                anchors.fill: parent
                color: Tema.rgba(0.05, 0.03, 0.09, 0.35)
            }

            Item {
                id: atalhos
                anchors.fill: parent
                focus: true
                z: 5

                Keys.onPressed: (evento) => {
                    if (evento.key === Qt.Key_Print) {
                        const destino = sistema.caminhoPrint();
                        ecra.contentItem.grabToImage(function (r) { r.saveToFile("file://" + destino); });
                        evento.accepted = true;
                        return;
                    }
                    if (evento.key === Qt.Key_Meta) {
                        launcher.visible = !launcher.visible;
                        launcher.aberto = "";
                        busca.text = "";
                        launcher.editando = false;
                        evento.accepted = true;
                    } else if (evento.key === Qt.Key_End
                               && (evento.modifiers & Qt.ControlModifier)
                               && (evento.modifiers & Qt.AltModifier)) {
                        sistema.terminar_sessao();
                        evento.accepted = true;
                    } else if (evento.key === Qt.Key_Tab && (evento.modifiers & Qt.AltModifier)) {
                        if (janelas.quantas > 0)
                            compositor.paraFrente(0);
                        evento.accepted = true;
                    }
                }
            }

            // ---- área do monitor principal ---------------------------------------
            Item {
                id: areaPrincipal
                anchors.top: parent.top
                anchors.left: parent.left
                x: 0
                width: compositor.larguraPrincipal
                height: compositor.alturaPrincipal
            }

            // ---- barra de cima ---------------------------------------------------
            Rectangle {
                id: barraTopo
                anchors.top: parent.top
                x: 0
                width: compositor.larguraPrincipal
                height: 32
                color: Tema.rgba(0.07, 0.05, 0.11, 0.72)
                z: 10000

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tema.rgba(1, 1, 1, 0.10)
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                        text: "★"
                        color: Tema.c("#ffb46e")
                        font.pixelSize: 14
                        MouseArea { anchors.fill: parent; anchors.margins: -6
                                    onClicked: { launcher.visible = !launcher.visible; launcher.aberto = ""; busca.text = ""; launcher.editando = false } }
                    }
                    Text {
                        text: "CarinaeOS"
                        color: Tema.c("#e8e2f5")
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "⏻"
                        color: Tema.c("#ffb4b4")
                        font.pixelSize: 13
                        MouseArea { anchors.fill: parent; anchors.margins: -6
                                    onClicked: menuTopo.visible = !menuTopo.visible }
                    }
                    Text {
                        text: janelas.primeiroTitulo
                        color: Tema.c("#b6aecb")
                        font.pixelSize: 12
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    property var estado: sistema.estadoSistema()
                    Timer { interval: 6000; running: true; repeat: true
                            onTriggered: parent.estado = sistema.estadoSistema() }

                    Image {
                        width: 16; height: 16
                        source: "file://" + sistema.caminhoIcone(parent.estado && parent.estado.mudo
                                ? "audio-volume-muted" : "audio-volume-medium")
                        opacity: 0.85
                        MouseArea { anchors.fill: parent; anchors.margins: -6
                                    onClicked: { sistema.mudo(); parent.parent.estado = sistema.estadoSistema() } }
                    }
                    Image {
                        width: 16; height: 16
                        source: "file://" + sistema.caminhoIcone(parent.estado && parent.estado.tipo === "wifi"
                                ? "network-wireless-signal-excellent" : "network-wired")
                        opacity: 0.85
                        MouseArea { anchors.fill: parent; anchors.margins: -6
                                    onClicked: sistema.alternarWifi() }
                    }
                    Text {
                        visible: parent.estado && parent.estado.bateria !== ""
                        text: parent.estado ? parent.estado.bateria : ""
                        color: Tema.c("#cfc7e0"); font.pixelSize: 11
                    }
                }

                Text {
                    id: relogioBarra
                    anchors.right: parent.right
                    anchors.rightMargin: 84
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tema.c("#e8e2f5")
                    font.pixelSize: 13
                    text: Qt.formatDateTime(new Date(), "dd/MM hh:mm")
                    MouseArea { anchors.fill: parent; anchors.margins: -6
                                onClicked: calendario.visible = !calendario.visible }
                    Timer { interval: 20000; running: true; repeat: true
                            onTriggered: parent.text = Qt.formatDateTime(new Date(), "dd/MM hh:mm") }
                }
            }

            Rectangle {
                id: menuTopo
                visible: false
                z: 90
                width: 220; height: 300
                radius: 12
                color: Tema.c("#241d30")
                border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)
                x: 60
                y: 36
                Column {
                    anchors.fill: parent; anchors.margins: 6; spacing: 2
                    Repeater {
                        model: [{ t: "Encerrar sessão", f: 1 },
                                { t: "Reiniciar", f: 2 },
                                { t: "Desligar", f: 3 },
                                { t: "Sobre o computador", f: 4 }]
                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width; height: 32; radius: 8
                            color: ratoMenuTopo.containsMouse ? Tema.c("#3a2f4d") : "transparent"
                            Text { anchors.centerIn: parent; text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 12 }
                            MouseArea {
                                id: ratoMenuTopo
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    if (modelData.f === 1) sistema.terminar_sessao();
                                    else if (modelData.f === 2) sistema.reiniciar();
                                    else if (modelData.f === 3) sistema.desligar();
                                    else sobre.visible = true;
                                    menuTopo.visible = false;
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: sobre
                visible: false
                z: 95
                anchors.centerIn: parent
                width: 360; height: 140; radius: 16
                color: Tema.c("#241d30")
                border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)
                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    Text { text: "CarinaeOS Shell"; color: Tema.c("#f6f2ff"); font.pixelSize: 18; font.weight: Font.DemiBold }
                    Text { text: "Compositor próprio · 0.9"; color: Tema.c("#b6aecb"); font.pixelSize: 11 }
                    Text { text: "Fechar"; color: Tema.c("#9fb4ff"); font.pixelSize: 12
                           MouseArea { anchors.fill: parent; onClicked: sobre.visible = false } }
                }
            }

            // ---- menu de contexto da área de trabalho ---------------------------
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    atalhos.forceActiveFocus();
                    if (mouse.button === Qt.RightButton) {
                        menuArea.x = mouse.x;
                        menuArea.y = mouse.y;
                        menuArea.visible = !menuArea.visible;
                    }
                }
            }

            Rectangle {
                id: aviso
                property string texto: ""
                visible: false
                z: 95
                anchors.centerIn: parent
                width: 420; height: 60
                radius: 14
                color: Tema.c("#241d30")
                border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)
                Text {
                    anchors.centerIn: parent
                    text: aviso.texto
                    color: Tema.c("#e8e2f5"); font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    width: parent.width - 24
                    wrapMode: Text.WordWrap
                }
                MouseArea { anchors.fill: parent; onClicked: aviso.visible = false }
                Timer { interval: 2600; running: aviso.visible; repeat: false
                        onTriggered: aviso.visible = false }
            }

            // ---- configurações de tela ------------------------------------------
            Rectangle {
                id: dialogoTela
                visible: false
                z: 100000
                anchors.centerIn: parent
                width: 340; height: 190
                radius: 16
                color: Tema.c("#241d30")
                border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)

                Column {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 6
                    Text { text: "Configurações de tela"; color: Tema.c("#f6f2ff")
                           font.pixelSize: 15; font.weight: Font.DemiBold }
                    Repeater {
                        model: [{ t: "Ajustar resolução e posição", f: 1 },
                                { t: "Papel de parede · Monitor 1", f: 2 },
                                { t: "Papel de parede · Monitor 2", f: 3 }]
                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width; height: 36; radius: 10
                            color: ratoTela.containsMouse ? Tema.rgba(1, 1, 1, 0.16) : Tema.rgba(1, 1, 1, 0.08)
                            Text { anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    id: menuArea
                    visible: false
                    x: 60; y: 60
                    width: 300; height: 290
                    radius: 12
                    color: Tema.c("#241d30")
                    border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)
                    z: 80
                    Column {
                        anchors.fill: parent; anchors.margins: 6; spacing: 2
                        Repeater {
                            model: [{ t: "Área de trabalho e papel de parede", f: 5 },
                                    { t: "Configurações de tela", f: 6 },
                                    { t: "Criar novo", f: 12 },
                                    { t: "Ícones", f: 13 },
                                    { t: "Ocultar", f: 14 },
                                    { t: "Desfazer", f: 15 },
                                    { t: "Iniciar modo de edição", f: 16 },
                                    { t: "Editar barra de widgets", f: 17 }]
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.width; height: 30; radius: 8
                                color: ratoMenuArea.containsMouse ? Tema.c("#3a2f4d") : "transparent"
                                Text { anchors.centerIn: parent; text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 12 }
                                MouseArea {
                                    id: ratoMenuArea
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: {
                                        if (modelData.f === 1) { launcher.visible = true; launcher.editando = false; }
                                        else if (modelData.f === 2) sistema.abrir("carinaeos-arquivos.desktop");
                                        else if (modelData.f === 3) sistema.abrir("carinaeos-configuracoes.desktop");
                                        else if (modelData.f === 5) dialogoPapel.visible = true;
                                        else if (modelData.f === 6) dialogoTela.visible = true;
                                        else if (modelData.f === 7) sistema.reiniciar();
                                        else if (modelData.f === 8) sistema.desligar();
                                        else if (modelData.f === 12) sistema.criarNovo();
                                        else if (modelData.f === 13) { aviso.texto = "Ícones: ainda não há ícones no ambiente"; aviso.visible = true; }
                                        else if (modelData.f === 14) { aviso.texto = "Nada para ocultar"; aviso.visible = true; }
                                        else if (modelData.f === 15) { aviso.texto = "Nada para desfazer"; aviso.visible = true; }
                                        else if (modelData.f === 16) { launcher.editando = !launcher.editando; aviso.texto = "Modo de edição " + (launcher.editando ? "ligado" : "desligado"); aviso.visible = true; }
                                        else if (modelData.f === 17) { aviso.texto = "A barra de widgets é fixa nesta versão"; aviso.visible = true; }
                                        else sistema.terminar_sessao();
                                        menuArea.visible = false;
                                    }
                                }
                            }
                        }
                    }
                }
                                   anchors.left: parent.left; anchors.leftMargin: 12
                                   text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 13 }
                            MouseArea {
                                id: ratoTela
                                anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    dialogoTela.visible = false;
                                    if (modelData.f === 1) sistema.tela();
                                    else {
                                        dialogoPapel.alvoPapel = modelData.f - 2;
                                        dialogoPapel.visible = true;
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        width: parent.width; height: 34; radius: 10
                        color: Tema.rgba(1, 1, 1, 0.06)
                        Text { anchors.centerIn: parent; text: "Fechar"; color: Tema.c("#b6aecb"); font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; onClicked: dialogoTela.visible = false }
                    }
                }
            }

            // ---- escolha de papel de parede --------------------------------------
            Rectangle {
                id: dialogoPapel
                visible: false
                property int alvoPapel: 0
                z: 100000
                anchors.fill: parent
                color: Tema.rgba(0.04, 0.03, 0.08, 0.96)

                Row {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 44
                    anchors.leftMargin: 40
                    spacing: 8
                    Repeater {
                        model: [{ n: "Monitor 1", v: 0 }, { n: "Monitor 2", v: 1 }]
                        delegate: Rectangle {
                            required property var modelData
                            width: 110; height: 32; radius: 16
                            color: dialogoPapel.alvoPapel === modelData.v ? Tema.c("#5b7cff") : Tema.rgba(1, 1, 1, 0.10)
                            Text { anchors.centerIn: parent; text: modelData.n
                                   color: Tema.c("#ffffff"); font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent
                                        onClicked: dialogoPapel.alvoPapel = modelData.v }
                        }
                    }
                }

                Text {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 88
                    anchors.leftMargin: 40
                    text: "Papel de parede"
                    color: Tema.c("#f6f2ff"); font.pixelSize: 24; font.weight: Font.DemiBold
                }
                Text {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 44
                    text: "✕"
                    color: Tema.c("#b6aecb"); font.pixelSize: 16
                    MouseArea { anchors.fill: parent; anchors.margins: -8
                                onClicked: dialogoPapel.visible = false }
                }

                GridView {
                    anchors.fill: parent
                    anchors.topMargin: 100
                    anchors.leftMargin: 40
                    anchors.rightMargin: 40
                    anchors.bottomMargin: 90
                    cellWidth: 240; cellHeight: 150
                    clip: true
                    model: sistema.papeis()
                    delegate: Rectangle {
                        required property var modelData
                        width: 224; height: 134; radius: 12
                        color: Tema.c("#241d30")
                        border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.18)
                        Image {
                            anchors.fill: parent
                            anchors.margins: 4
                            source: "file://" + modelData.imagem
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            clip: true
                        }
                        Text {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.nome
                            color: Tema.c("#ffffff"); font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                sistema.definirPapel(modelData.imagem, dialogoPapel.alvoPapel);
                                dialogoPapel.visible = false;
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.margins: 40
                    width: 230; height: 40; radius: 10
                    color: ratoEscolher.containsMouse ? Tema.rgba(1, 1, 1, 0.20) : Tema.rgba(1, 1, 1, 0.10)
                    border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.22)
                    Text { anchors.centerIn: parent; text: "Escolher do computador…"
                           color: Tema.c("#ffffff"); font.pixelSize: 13 }
                    MouseArea { id: ratoEscolher; anchors.fill: parent; hoverEnabled: true
                                onClicked: escolherFicheiro.open() }
                }

                FileDialog {
                    id: escolherFicheiro
                    title: "Escolher imagem de fundo"
                    nameFilters: ["Imagens (*.png *.jpg *.jpeg *.webp)"]
                    onAccepted: {
                        sistema.definirPapel(String(selectedFile), dialogoPapel.alvoPapel);
                        dialogoPapel.visible = false;
                    }
                }
            }

            // ---- calendário -------------------------------------------------------
            Rectangle {
                id: calendario
                visible: false
                z: 85
                x: 0 + Math.min(compositor.larguraPrincipal - 320,
                                                 Math.max(8, compositor.larguraPrincipal - 340))
                y: 40
                width: 300; height: 300
                radius: 14
                color: Tema.c("#241d30")
                border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)

                property var agora: new Date()
                property int ano: agora.getFullYear()
                property int mes: agora.getMonth()

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Row {
                        width: parent.width
                        Text {
                            text: ["Janeiro","Fevereiro","Março","Abril","Maio","Junho","Julho",
                                   "Agosto","Setembro","Outubro","Novembro","Dezembro"][calendario.mes] + " " + calendario.ano
                            color: Tema.c("#f6f2ff"); font.pixelSize: 15; font.weight: Font.DemiBold
                            width: parent.width - 60
                        }
                        Text { text: "✕"; color: Tema.c("#b6aecb"); font.pixelSize: 13
                               MouseArea { anchors.fill: parent; anchors.margins: -6
                                           onClicked: calendario.visible = false } }
                    }

                    Grid {
                        columns: 7
                        columnSpacing: 2; rowSpacing: 2
                        Repeater {
                            model: ["D","S","T","Q","Q","S","S"]
                            delegate: Text {
                                required property var modelData
                                width: 36; height: 20
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: modelData; color: Tema.c("#8f86a6"); font.pixelSize: 10
                            }
                        }
                        Repeater {
                            model: {
                                const primeiro = new Date(calendario.ano, calendario.mes, 1).getDay();
                                const dias = new Date(calendario.ano, calendario.mes + 1, 0).getDate();
                                const r = [];
                                for (let i = 0; i < primeiro; ++i) r.push("");
                                for (let d = 1; d <= dias; ++d) r.push(d);
                                while (r.length % 7 !== 0) r.push("");
                                return r;
                            }
                            delegate: Rectangle {
                                required property var modelData
                                width: 36; height: 30; radius: 8
                                color: modelData === calendario.agora.getDate()
                                       ? Tema.c("#5b7cff") : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData === "" ? "" : modelData
                                    color: modelData === calendario.agora.getDate() ? Tema.c("#ffffff") : Tema.c("#e8e2f5")
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                }
            }

            // ---- janelas --------------------------------------------------------
            Repeater {
                id: repetidor
                model: janelas

                delegate: Item {
                    id: caixote
                    required property var cargo
                    required property var tl
                    required property var titulo
                    required property int index
                    property int zNivel: 1
                    property var gestor: null
                    property bool removida: false
                    property bool mostrarBarra: false
                    Component.onCompleted: caixote.gestor = compositor

                    x: 70 + index * 40
                    y: 60 + index * 40
                    width: Math.max(320, superficie.width)
                    height: superficie.height + 26
                    z: zNivel

                    // rede de segurança: se a superfície deixar de existir,
                    // esconde a moldura (o Connections não aceita "destroyed")
                    Timer {
                        interval: 250
                        running: true
                        repeat: true
                        onTriggered: {
                            if (typeof superficie === "undefined" || !superficie) return;
                            if (caixote.removida) return;
                            if (!superficie.shellSurface) {
                                caixote.removida = true;
                                caixote.visible = false;
                                if (caixote.gestor)
                                    caixote.gestor.removerJanela(caixote.modelData);
                            }
                        }
                    }

                        MouseArea {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 6
                            enabled: !caixote.mostrarBarra
                            drag.target: caixote
                            hoverEnabled: true
                            onContainsMouseChanged: caixote.mostrarBarra = containsMouse
                        }

                    ShellSurfaceItem {
                        id: superficie
                        y: 26
                        z: 0
                        shellSurface: caixote.cargo
                        onSurfaceDestroyed: {
                            caixote.visible = false;
                            
                        }
                    }

                    Rectangle {
                        z: 2
                        visible: true
                        width: parent.width
                        height: 24
                        radius: 7
                        color: Tema.rgba(0, 0, 0, 0.55)




                        Row {
                            z: 3
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Text {
                                text: "—"; color: Tema.c("#cfc7e0"); font.pixelSize: 13
                                MouseArea { anchors.fill: parent; anchors.margins: -5
                                            onClicked: if (caixote.tl) try { caixote.tl.sendMinimized() } catch (e) {} }
                            }
                            Text {
                                text: "▢"; color: Tema.c("#cfc7e0"); font.pixelSize: 12
                                MouseArea { anchors.fill: parent; anchors.margins: -5
                                            onClicked: if (caixote.tl) try { caixote.tl.sendMaximized(!caixote.tl.maximized) } catch (e) {} }
                            }
                            Text {
                                text: "✕"; color: Tema.c("#ffb4b4"); font.pixelSize: 13
                                MouseArea { anchors.fill: parent; anchors.margins: -5
                                            onClicked: janelas.fecharPorTl(caixote.tl) }
                            }
                        }
                        DragHandler {
                            target: caixote
                            onActiveChanged: if (active) compositor.paraFrente(caixote.index)
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.rightMargin: 96
                            onPressed: compositor.paraFrente(caixote.index)
                        }

                    }
                }
            }

            // ---- Dock (duas formas: barra fina ou dock flutuante) ----------------
            Item {
                id: dockArea
                anchors.bottom: parent.bottom
                x: 0
                width: compositor.larguraPrincipal
                height: sistema.dockEstilo === "macos" ? 104 : 48
                z: 10000

                readonly property string estiloDock: sistema.dockEstilo
                readonly property var atalhos: sistema.appsDock()
                readonly property int tamanhoIcone: dockArea.estiloDock === "macos" ? 52 : 36
                property real ratoX: -10000
                property bool dentro: false

                function escala(cx) {
                    if (dockArea.estiloDock !== "macos" || !dockArea.dentro)
                        return 1.0;
                    const d = (cx - dockArea.ratoX) / (tamanhoIcone * 0.85);
                    return 1.0 + 0.42 * Math.exp(-d * d);
                }

                HoverHandler {
                    onHoveredChanged: dockArea.dentro = hovered
                    onPointChanged: dockArea.ratoX = point.position.x
                }

                Rectangle {
                    id: fundoDock
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: dockArea.estiloDock === "macos" ? 14 : 0
                    width: dockArea.estiloDock === "macos" ? conteudoDock.width + 28 : parent.width
                    height: dockArea.estiloDock === "macos" ? 76 : 48
                    radius: dockArea.estiloDock === "macos" ? 22 : 0
                    color: Tema.rgba(0.08, 0.08, 0.11, dockArea.estiloDock === "macos" ? 0.72 : 0.92)
                    border.width: dockArea.estiloDock === "macos" ? 1 : 0
                    border.color: Tema.rgba(1, 1, 1, 0.25)
                }

                Row {
                    id: conteudoDock
                    anchors.horizontalCenter: dockArea.estiloDock === "macos" ? parent.horizontalCenter : undefined
                    anchors.left: dockArea.estiloDock === "macos" ? undefined : parent.left
                    anchors.leftMargin: dockArea.estiloDock === "macos" ? 0 : 10
                    anchors.verticalCenter: fundoDock.verticalCenter
                    spacing: dockArea.estiloDock === "macos" ? 10 : 8

                    // ★ launcher
                    Rectangle {
                        width: dockArea.tamanhoIcone; height: width
                        radius: dockArea.estiloDock === "macos" ? 12 : 9
                        color: ratoEstrela.containsMouse ? Tema.rgba(1, 1, 1, 0.18) : "transparent"
                        scale: dockArea.escala(mapToItem(dockArea, width / 2, 0).x)
                        transformOrigin: Item.Bottom
                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                        Text { anchors.centerIn: parent; text: "★"; color: Tema.c("#ffb46e")
                               font.pixelSize: dockArea.tamanhoIcone * 0.55 }
                        MouseArea {
                            id: ratoEstrela
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { launcher.visible = !launcher.visible; launcher.aberto = ""; busca.text = ""; launcher.editando = false }
                        }
                    }

                    Rectangle {
                        width: 1; height: dockArea.tamanhoIcone * 0.62
                        color: Tema.rgba(1, 1, 1, 0.22)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // atalhos
                    Repeater {
                        model: dockArea.atalhos
                        delegate: Rectangle {
                            required property var modelData
                            width: dockArea.tamanhoIcone; height: width
                            radius: dockArea.estiloDock === "macos" ? 12 : 9
                            color: ratoAtalho.containsMouse ? Tema.rgba(1, 1, 1, 0.18) : "transparent"
                            scale: dockArea.escala(mapToItem(dockArea, width / 2, 0).x)
                            transformOrigin: Item.Bottom
                            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                            Image {
                                anchors.centerIn: parent
                                width: parent.width * 0.72; height: width
                                source: modelData.icone ? "file://" + modelData.icone : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                            MouseArea {
                                id: ratoAtalho
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: sistema.abrir(modelData.ficheiro)
                            }
                        }
                    }

                    Rectangle {
                        width: 1; height: dockArea.tamanhoIcone * 0.7
                        color: Tema.rgba(1, 1, 1, 0.18)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: janelas.quantas > 0
                    }

                    // janelas abertas
                    Repeater {
                        model: janelas
                        delegate: Rectangle {
                            required property var tl
                            required property var titulo
                            required property var icone
                            required property int index
                            width: dockArea.estiloDock === "macos" ? dockArea.tamanhoIcone : Math.max(120, tituloJan.implicitWidth + 26)
                            height: dockArea.estiloDock === "macos" ? width : 36
                            radius: dockArea.estiloDock === "macos" ? 12 : 9
                            color: ratoJanela.containsMouse ? Tema.rgba(1, 1, 1, 0.18) : Tema.rgba(1, 1, 1, 0.06)
                            scale: dockArea.escala(mapToItem(dockArea, width / 2, 0).x)
                            transformOrigin: Item.Bottom
                            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }

                            Text {
                                id: tituloJan
                                visible: dockArea.estiloDock !== "macos"
                                anchors.centerIn: parent
                                width: parent.width - 20
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                color: Tema.c("#e8e2f5"); font.pixelSize: 12
                                text: titulo || "janela"
                            }
                            Image {
                                visible: dockArea.estiloDock === "macos" && icone !== ""
                                anchors.centerIn: parent
                                width: parent.width * 0.68; height: width
                                source: icone ? "file://" + icone : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                            Text {
                                visible: dockArea.estiloDock === "macos" && icone === ""
                                anchors.centerIn: parent
                                text: titulo ? titulo.charAt(0).toUpperCase() : "·"
                                color: Tema.c("#e8e2f5"); font.pixelSize: 20
                                font.weight: Font.DemiBold
                            }
                            Rectangle {
                                visible: dockArea.estiloDock === "macos"
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: -6
                                width: 6; height: 6; radius: 3
                                color: Tema.c("#ffb46e")
                            }
                            MouseArea {
                                id: ratoJanela
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: (mouse) => {
                                    if (mouse.button === Qt.RightButton) {
                                        menuJanela.indice = index; menuJanela.tl = tl;
                                        menuJanela.tituloJ = titulo || "janela";
                                        menuJanela.visible = true;
                                    } else {
                                        compositor.paraFrente(index);
                                    }
                                }
                            }
                        }
                    }
                }

                // menu do botão direito na dock
                Rectangle {
                    id: menuJanela
                    visible: false
                    z: 70
                    property int indice: -1
                    property var tl: null
                    property string tituloJ: ""
                    width: 190; height: 78
                    radius: 10
                    color: Tema.c("#241d30")
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.2)
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: fundoDock.top
                    anchors.bottomMargin: 6

                    Column {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 2
                        Repeater {
                            model: [{ t: "Trazer para a frente", f: 1 }, { t: "Fechar", f: 2 }]
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.width; height: 30; radius: 8
                                color: ratoMenuJan.containsMouse ? Tema.c("#3a2f4d") : "transparent"
                                Text { anchors.centerIn: parent; text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 12 }
                                MouseArea {
                                    id: ratoMenuJan
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (modelData.f === 1) compositor.paraFrente(menuJanela.indice);
                                        else janelas.fecharPorTl(menuJanela.tl);
                                        menuJanela.visible = false;
                                    }
                                }
                            }
                        }
                    }
                }

                // relógio + energia (só na barra fina)
                Text {
                    id: relogio
                    visible: dockArea.estiloDock !== "macos"
                    anchors.right: dockArea.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: fundoDock.verticalCenter
                    color: Tema.c("#e8e2f5"); font.pixelSize: 14
                    text: Qt.formatTime(new Date(), "hh:mm")
                    Timer { interval: 10000; running: true; repeat: true
                            onTriggered: relogio.text = Qt.formatTime(new Date(), "hh:mm") }
                }

                Rectangle {
                    visible: dockArea.estiloDock !== "macos"
                    width: 34; height: 34; radius: 9
                    anchors.right: relogio.left
                    anchors.rightMargin: 14
                    anchors.verticalCenter: fundoDock.verticalCenter
                    color: ratoEnergia.containsMouse ? Tema.c("#4a2b2b") : Tema.c("#2a2238")
                    Text { anchors.centerIn: parent; text: "⏻"; color: Tema.c("#ffb4b4"); font.pixelSize: 16 }
                    MouseArea {
                        id: ratoEnergia
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: menuEnergia.visible = !menuEnergia.visible
                    }
                }

                Rectangle {
                    id: menuEnergia
                    visible: false
                    z: 40
                    width: 170; height: 116
                    radius: 12
                    color: Tema.c("#241d30")
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.15)
                    anchors.right: dockArea.right
                    anchors.rightMargin: 12
                    anchors.bottom: dockArea.top
                    anchors.bottomMargin: 8
                    Column {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4
                        Repeater {
                            model: [{ t: "Terminar sessão", f: 1 }, { t: "Reiniciar", f: 2 }, { t: "Desligar", f: 3 }]
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.width; height: 32; radius: 8
                                color: ratoAcao.containsMouse ? Tema.c("#3a2f4d") : "transparent"
                                Text { anchors.centerIn: parent; text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 12 }
                                MouseArea {
                                    id: ratoAcao
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (modelData.f === 1) sistema.terminar_sessao();
                                        else if (modelData.f === 2) sistema.reiniciar();
                                        else sistema.desligar();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---- launcher (sobreposição) ---------------------------------------
            Item {
                id: launcher
                anchors.fill: parent
                visible: false
                z: 100000

                property int colunas: 4
                property int linhas: 2
                property int pagina: 0
                readonly property int porPagina: colunas * linhas
                readonly property int paginas: Math.max(1, Math.ceil(lista.length / porPagina))
                property string aberto: ""
                property bool editando: false
                property string corEscolhida: Tema.c("#a9673f")
                property color corFundo: sistema.launcherFundo
                property real opacidade: sistema.launcherOpacidade
                property bool guardado: false
                property string iconeEscolhido: "folder"
                readonly property var lista: sistema.ambientes
                readonly property var apps: aberto !== "" ? sistema.appsDe(aberto) : []
                readonly property var resultados: busca.text !== "" ? sistema.procurar(busca.text) : []

                Rectangle { anchors.fill: parent; color: Tema.rgba(0.03, 0.02, 0.06, 0.60) }

                // clique fora do painel fecha o launcher
                MouseArea { anchors.fill: parent; onClicked: launcher.visible = false }

                // moldura de vidro do painel
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 24
                    radius: 26
                    color: Tema.rgba(launcher.corFundo.r, launcher.corFundo.g, launcher.corFundo.b, launcher.opacidade)
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.22)
                }

                // cabeçalho: avatar + nome + saudação
                Row {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 44
                    anchors.leftMargin: 56
                    spacing: 12
                    Image {
                        width: 46; height: 46
                        source: "file:///usr/share/carinaeos/marca/avatar-redondo.png"
                        fillMode: Image.PreserveAspectFit
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text { text: "Leo"; color: Tema.c("#cfc7e0"); font.pixelSize: 12 }
                        Text {
                            text: { const h = new Date().getHours();
                                    return h < 13 ? "Bom dia" : (h < 20 ? "Boa tarde" : "Boa noite") }
                            color: Tema.c("#f6f2ff"); font.pixelSize: 22; font.weight: Font.DemiBold
                        }
                    }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 92
                    anchors.leftMargin: 40
                    width: 470; height: 44; radius: 22
                    color: Tema.rgba(1, 1, 1, 0.10)
                    border.width: 1
                    border.color: busca.activeFocus ? Tema.rgba(0.6, 0.7, 1, 0.7) : Tema.rgba(1, 1, 1, 0.18)
                    TextInput {
                        id: busca
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tema.c("#f6f2ff")
                        font.pixelSize: 14
                        selectionColor: Tema.c("#5b7cff")
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Pesquisar aplicativos…"
                            color: Tema.c("#9b93ad")
                            font.pixelSize: 14
                            visible: busca.text === ""
                        }
                    }
                }

                Rectangle {
                    visible: launcher.editando
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 26
                    width: 380; height: 38; radius: 19
                    color: Tema.rgba(1, 0.7, 0.35, 0.22)
                    border.width: 1
                    border.color: Tema.rgba(1, 0.7, 0.35, 0.55)
                    Text {
                        anchors.centerIn: parent
                        text: "Modo edição · botão direito num cartão para renomear, mudar cor/ícone ou apagar"
                        color: Tema.c("#ffd9b3")
                        font.pixelSize: 11
                    }
                }

                Text {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: 40
                    anchors.topMargin: 156
                    text: busca.text !== "" ? "Resultados"
                                : launcher.editando ? "Ambientes · modo edição"
                                : (launcher.aberto === "" ? "Ambientes" : launcher.aberto)
                    color: Tema.c("#f6f2ff")
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }

                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 34
                    anchors.rightMargin: 40
                    spacing: 8
                    z: 60

                    Rectangle {
                        visible: launcher.aberto !== "" || busca.text !== ""
                        width: 110; height: 36; radius: 18
                        color: ratoVoltar2.containsMouse ? Tema.rgba(1, 1, 1, 0.18) : Tema.rgba(1, 1, 1, 0.09)
                        Text { anchors.centerIn: parent; text: "← Voltar"; color: Tema.c("#e8e2f5"); font.pixelSize: 13 }
                        MouseArea { id: ratoVoltar2; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { launcher.aberto = ""; busca.text = ""; busca.focus = false; } }
                    }

                    Rectangle {
                        visible: launcher.aberto === "" && busca.text === ""
                        width: textoAdd.implicitWidth + 34; height: 36; radius: 18
                        color: ratoAdd.containsMouse ? Tema.rgba(1, 1, 1, 0.20) : Tema.rgba(1, 1, 1, 0.10)
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: "＋"; color: Tema.c("#ffffff"); font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                            Text { id: textoAdd; text: "Adicionar ambiente"; color: Tema.c("#ffffff"); font.pixelSize: 13
                                   anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: ratoAdd; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { campoNome.text = ""; dialogoNovo.visible = true; campoNome.focus = true } }
                    }

                    Rectangle {
                        id: btEditar
                        visible: launcher.aberto === "" && busca.text === ""
                        width: textoEditar.implicitWidth + 44; height: 36; radius: 18
                        color: launcher.editando ? Tema.c("#ffb46e") : (ratoEditar.containsMouse ? Tema.rgba(1, 1, 1, 0.20) : Tema.rgba(1, 1, 1, 0.10))
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text { text: "✎"; color: launcher.editando ? Tema.c("#1a1208") : Tema.c("#ffffff"); font.pixelSize: 14
                                   anchors.verticalCenter: parent.verticalCenter }
                            Text { id: textoEditar; text: launcher.editando ? "Concluído" : "Editar"
                                   color: launcher.editando ? Tema.c("#1a1208") : Tema.c("#ffffff"); font.pixelSize: 13
                                   anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: ratoEditar; anchors.fill: parent; hoverEnabled: true
                                    onClicked: launcher.editando = !launcher.editando }
                    }
                }

                Menu {
                    id: menuCartao
                    property string chave: ""
                    property string nome: ""
                    property string cor: ""
                    property string icone: ""
                    MenuItem { text: "Colocar em primeiro"; onTriggered: sistema.colocarPrimeiro(menuCartao.chave) }
                    MenuSeparator {}
                    MenuItem { text: "Mudar o nome…"; onTriggered: { campoEdicao.text = menuCartao.nome; dialogoEdicao.modo = "nome"; dialogoEdicao.visible = true } }
                    MenuItem { text: "Mudar a cor e o ícone…"; onTriggered: { campoEdicao.text = menuCartao.nome; dialogoEdicao.modo = "aspeto"; dialogoEdicao.visible = true } }
                    MenuSeparator {}
                    MenuItem { text: "Novo ambiente…"; onTriggered: { campoNome.text = ""; dialogoNovo.visible = true; campoNome.forceActiveFocus() } }
                    MenuItem { text: "Esconder este ambiente"; onTriggered: sistema.esconderAmbiente(menuCartao.chave) }
                    MenuItem { text: "Apagar este ambiente"; onTriggered: sistema.apagarAmbiente(menuCartao.chave) }
                }

                // diálogo de novo ambiente
                Rectangle {
                    id: dialogoEdicao
                    visible: false
                    z: 210
                    anchors.centerIn: parent
                    width: 420; height: 220; radius: 16
                    color: Tema.c("#241d30")
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.2)
                    property string modo: "nome"
                    Column {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        Text {
                            text: dialogoEdicao.modo === "nome" ? "Mudar nome" : "Cor e ícone"
                            color: Tema.c("#f6f2ff"); font.pixelSize: 15; font.weight: Font.DemiBold
                        }
                        Rectangle {
                            width: parent.width; height: 38; radius: 10
                            color: Tema.rgba(1, 1, 1, 0.10)
                            TextInput {
                                id: campoEdicao
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: Tema.c("#f6f2ff"); font.pixelSize: 14
                            }
                        }
                        Row {
                            visible: dialogoEdicao.modo === "aspeto"
                            spacing: 6
                            Repeater {
                                model: [Tema.c("#a9673f"), Tema.c("#8e3f68"), Tema.c("#7a3f8e"), Tema.c("#3f6a8e"), Tema.c("#3f8e5b"), Tema.c("#3f8e8e"), Tema.c("#8e8e3f"), Tema.c("#8e3f3f")]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 28; height: 28; radius: 14
                                    color: modelData
                                    border.width: launcher.corEscolhida === modelData ? 2 : 0
                                    border.color: Tema.c("#ffffff")
                                    MouseArea { anchors.fill: parent; onClicked: launcher.corEscolhida = modelData }
                                }
                            }
                        }
                        Row {
                            visible: dialogoEdicao.modo === "aspeto"
                            spacing: 6
                            Repeater {
                                model: ["folder", "applications-graphics", "applications-internet", "applications-multimedia",
                                        "applications-office", "applications-games", "applications-science", "system-help"]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 32; height: 32; radius: 8
                                    color: launcher.iconeEscolhido === modelData ? Tema.rgba(1,1,1,0.25) : Tema.rgba(1,1,1,0.08)
                                    Image { anchors.centerIn: parent; width: 20; height: 20
                                            source: "file://" + sistema.caminhoIcone(modelData) }
                                    MouseArea { anchors.fill: parent; onClicked: launcher.iconeEscolhido = modelData }
                                }
                            }
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                width: 90; height: 32; radius: 10; color: Tema.c("#5b7cff")
                                Text { anchors.centerIn: parent; text: "Guardar"; color: Tema.c("#ffffff"); font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; onClicked: {
                                    if (dialogoEdicao.modo === "nome") sistema.renomear(menuCartao.chave, campoEdicao.text);
                                    else sistema.definirCor(menuCartao.chave, launcher.corEscolhida, launcher.iconeEscolhido);
                                    dialogoEdicao.visible = false;
                                } }
                            }
                            Rectangle {
                                width: 90; height: 32; radius: 10; color: Tema.rgba(1, 1, 1, 0.1)
                                Text { anchors.centerIn: parent; text: "Cancelar"; color: Tema.c("#e8e2f5"); font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; onClicked: dialogoEdicao.visible = false }
                            }
                        }
                    }
                }

                Timer { id: guardarTimer; interval: 1600; onTriggered: launcher.guardado = false }

                // ---- personalizar a launcher (modo edição) ----
                Rectangle {
                    visible: launcher.editando
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 44
                    width: 300; height: 250
                    radius: 14
                    color: Tema.c("#241d30")
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.2)
                    z: 70

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8
                        Text { text: "Fundo da launcher"; color: Tema.c("#f6f2ff"); font.pixelSize: 13; font.weight: Font.DemiBold }
                        Grid {
                            columns: 5
                            spacing: 8
                            Repeater {
                                model: [
                                    { nome: "Vidro",           cor: Tema.c("#141020"), alfa: 0.15 },
                                    { nome: "Ameixa",          cor: Tema.c("#6b3a5a"), alfa: 0.92 },
                                    { nome: "Grafite",         cor: Tema.c("#3a3a42"), alfa: 0.92 },
                                    { nome: "Preto",           cor: Tema.c("#111114"), alfa: 0.95 },
                                    { nome: "Azul-noite",      cor: Tema.c("#1b2a4a"), alfa: 0.92 },
                                    { nome: "Violeta",         cor: Tema.c("#5a3a6b"), alfa: 0.92 },
                                    { nome: "Verde-floresta",  cor: Tema.c("#2f4a34"), alfa: 0.92 },
                                    { nome: "Vinho",           cor: Tema.c("#4a1f2a"), alfa: 0.92 },
                                    { nome: "Café",            cor: Tema.c("#3a2a1f"), alfa: 0.92 },
                                    { nome: "Petróleo",        cor: Tema.c("#1f3a3a"), alfa: 0.92 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 34; height: 34; radius: 17
                                    color: modelData.cor
                                    opacity: modelData.alfa < 0.5 ? 0.45 : 1
                                    border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.5)
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: { launcher.corFundo = modelData.cor; launcher.opacidade = modelData.alfa }
                                    }
                                }
                            }
                        }
                        Text {
                            color: Tema.c("#9b93ad"); font.pixelSize: 10
                            text: "Vidro · Ameixa · Grafite · Preto · Azul-noite · Violeta · Verde-floresta · Vinho · Café · Petróleo"
                            width: parent.width; wrapMode: Text.WordWrap
                        }
                        Text { text: "Opacidade " + Math.round(launcher.opacidade * 100) + "%"; color: Tema.c("#cfc7e0"); font.pixelSize: 11 }
                        Slider {
                            width: parent.width
                            from: 0.15; to: 1.0; value: launcher.opacidade
                            onMoved: launcher.opacidade = value
                        }
                        Rectangle {
                            width: parent.width; height: 30; radius: 8
                            color: ratoGuardarFundo.containsMouse ? Tema.rgba(1,1,1,0.18) : Tema.rgba(1,1,1,0.10)
                            Text { anchors.centerIn: parent; color: Tema.c("#ffffff"); font.pixelSize: 12
                                   text: launcher.guardado ? "Guardado ✓" : "Guardar" }
                            MouseArea { id: ratoGuardarFundo; anchors.fill: parent; hoverEnabled: true
                                        onClicked: {
                                            sistema.guardarLauncher(String(launcher.corFundo), launcher.opacidade);
                                            launcher.guardado = true;
                                            guardarTimer.restart();
                                        } }
                        }
                    }
                }

                Rectangle {
                    id: dialogoNovo
                    visible: false
                    z: 200
                    anchors.centerIn: parent
                    width: 420; height: 300; radius: 16
                    color: Tema.c("#241d30")
                    border.width: 1
                    border.color: Tema.rgba(1, 1, 1, 0.2)
                    Column {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        Text { text: "Novo ambiente"; color: Tema.c("#f6f2ff"); font.pixelSize: 15; font.weight: Font.DemiBold }
                        Rectangle {
                            width: parent.width; height: 38; radius: 10
                            color: Tema.rgba(1, 1, 1, 0.10)
                            TextInput {
                                id: campoNome
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: Tema.c("#f6f2ff"); font.pixelSize: 14
                                Text { anchors.verticalCenter: parent.verticalCenter; text: "Nome do ambiente"
                                       color: Tema.c("#9b93ad"); font.pixelSize: 14; visible: campoNome.text === "" }
                            }
                        }
                        Row {
                            spacing: 6
                            Repeater {
                                model: [Tema.c("#a9673f"), Tema.c("#8e3f68"), Tema.c("#7a3f8e"), Tema.c("#3f6a8e"), Tema.c("#3f8e5b"), Tema.c("#3f8e8e"), Tema.c("#8e8e3f"), Tema.c("#8e3f3f")]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 28; height: 28; radius: 14
                                    color: modelData
                                    border.width: launcher.corEscolhida === modelData ? 2 : 0
                                    border.color: Tema.c("#ffffff")
                                    MouseArea { anchors.fill: parent; onClicked: launcher.corEscolhida = modelData }
                                }
                            }
                        }
                        Row {
                            spacing: 6
                            Repeater {
                                model: ["folder", "applications-graphics", "applications-internet", "applications-multimedia",
                                        "applications-office", "applications-games", "applications-science", "system-help",
                                        "applications-education", "applications-development"]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 32; height: 32; radius: 8
                                    color: launcher.iconeEscolhido === modelData ? Tema.rgba(1,1,1,0.25) : Tema.rgba(1,1,1,0.08)
                                    Image { anchors.centerIn: parent; width: 20; height: 20
                                            source: "file://" + sistema.caminhoIcone(modelData) }
                                    MouseArea { anchors.fill: parent; onClicked: launcher.iconeEscolhido = modelData }
                                }
                            }
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                width: 90; height: 32; radius: 10; color: Tema.c("#5b7cff")
                                Text { anchors.centerIn: parent; text: "Criar"; color: Tema.c("#ffffff"); font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; onClicked: {
                                    sistema.criarAmbiente(campoNome.text, launcher.corEscolhida, launcher.iconeEscolhido);
                                    dialogoNovo.visible = false;
                                } }
                            }
                            Rectangle {
                                width: 90; height: 32; radius: 10; color: Tema.rgba(1, 1, 1, 0.1)
                                Text { anchors.centerIn: parent; text: "Cancelar"; color: Tema.c("#e8e2f5"); font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; onClicked: dialogoNovo.visible = false }
                            }
                        }
                    }
                }

                Flickable {
                    id: paginasLancador
                    visible: launcher.aberto === "" && busca.text === ""
                    anchors.fill: parent
                    anchors.topMargin: 196
                    anchors.leftMargin: 40
                    anchors.rightMargin: 40
                    anchors.bottomMargin: 52
                    contentWidth: width * launcher.paginas
                    contentHeight: height
                    clip: true
                    flickableDirection: Flickable.HorizontalFlick

                    onMovementEnded: {
                        const p = Math.max(0, Math.min(launcher.paginas - 1, Math.round(contentX / width)));
                        launcher.pagina = p;
                        encaixe.to = p * width;
                        encaixe.restart();
                    }

                    NumberAnimation { id: encaixe; target: paginasLancador; property: "contentX"; duration: 420; easing.type: Easing.OutQuint }

                    Keys.onLeftPressed: {
                        const p = Math.max(0, launcher.pagina - 1);
                        launcher.pagina = p; encaixe.to = p * paginasLancador.width; encaixe.restart();
                    }
                    Keys.onRightPressed: {
                        const p = Math.min(launcher.paginas - 1, launcher.pagina + 1);
                        launcher.pagina = p; encaixe.to = p * paginasLancador.width; encaixe.restart();
                    }
                    focus: true

                    WheelHandler {
                        onWheel: (evento) => {
                            if (evento.angleDelta.y === 0 && evento.angleDelta.x === 0) return;
                            const passo = (evento.angleDelta.y > 0 || evento.angleDelta.x > 0) ? -1 : 1;
                            const p = Math.max(0, Math.min(launcher.paginas - 1, launcher.pagina + passo));
                            launcher.pagina = p;
                            encaixe.to = p * paginasLancador.width;
                            encaixe.restart();
                            evento.accepted = true;
                        }
                    }

                    Row {
                        width: paginasLancador.contentWidth
                        height: paginasLancador.height

                        Repeater {
                            model: launcher.paginas
                            delegate: Item {
                                required property int index
                                width: paginasLancador.width
                                height: paginasLancador.height

                                Grid {
                                    anchors.fill: parent
                                    columns: launcher.colunas
                                    columnSpacing: 16
                                    rowSpacing: 16

                                    Repeater {
                                        model: launcher.lista.slice(index * launcher.porPagina,
                                                                    (index + 1) * launcher.porPagina)
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: (parent.width - 16 * (launcher.colunas - 1)) / launcher.colunas
                                            height: (parent.height - 16 * (launcher.linhas - 1)) / launcher.linhas
                                            radius: 20
                                            color: "transparent"

                                            Rectangle { anchors.fill: parent; radius: 20; color: modelData.cor; opacity: 0.62 }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 20
                                                gradient: Gradient {
                                                    GradientStop { position: 0;    color: Tema.rgba(1, 1, 1, 0.28) }
                                                    GradientStop { position: 0.45; color: Tema.rgba(1, 1, 1, 0.07) }
                                                    GradientStop { position: 1;    color: Tema.rgba(1, 1, 1, 0.02) }
                                                }
                                                border.width: 1
                                                border.color: ratoCartao.containsMouse ? Tema.rgba(1, 1, 1, 0.7) : Tema.rgba(1, 1, 1, 0.35)
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 20
                                                visible: launcher.editando
                                                color: "transparent"
                                                border.width: 2
                                                border.color: Tema.c("#ffb46e")
                                            }

                                            Image {
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                anchors.margins: -6
                                                width: 130; height: 130
                                                opacity: 0.16
                                                fillMode: Image.PreserveAspectFit
                                                source: "file://" + sistema.caminhoIcone(modelData.icone || "folder")
                                            }
                                            Column {
                                                anchors.left: parent.left; anchors.right: parent.right
                                                anchors.top: parent.top; anchors.margins: 14
                                                spacing: 4
                                                Text { text: modelData.nome; color: Tema.c("#ffffff"); font.pixelSize: 17
                                                       font.weight: Font.DemiBold; elide: Text.ElideRight }
                                                Text { text: modelData.n + " aplicativos"; color: Tema.c("#f4eeff")
                                                       font.pixelSize: 11; opacity: 0.85 }
                                                Row {
                                                    spacing: 6; topPadding: 8
                                                    Repeater {
                                                        model: sistema.miniaturas(modelData.chave)
                                                        delegate: Image {
                                                            required property var modelData
                                                            width: 34; height: 34
                                                            source: modelData.icone ? "file://" + modelData.icone : ""
                                                            fillMode: Image.PreserveAspectFit
                                                        }
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                id: ratoCartao
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (mouse) => {
                                                    if (mouse.button === Qt.RightButton) {
                                                        menuCartao.chave = modelData.chave;
                                                        menuCartao.nome = modelData.nome;
                                                        launcher.corEscolhida = modelData.cor;
                                                        launcher.iconeEscolhido = modelData.icone || "folder";
                                                        menuCartao.popup();
                                                    } else if (!launcher.editando) {
                                                        launcher.aberto = modelData.chave;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // bolinhas de página
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 26
                    spacing: 8
                    visible: launcher.aberto === "" && busca.text === ""
                    Repeater {
                        model: launcher.paginas
                        delegate: Rectangle {
                            required property int index
                            width: 9; height: 9; radius: 5
                            color: index === launcher.pagina ? Tema.c("#f6f2ff") : Tema.rgba(1, 1, 1, 0.3)
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -6
                                onClicked: { launcher.pagina = index; encaixe.to = index * paginasLancador.width; encaixe.restart(); }
                            }
                        }
                    }
                }

                GridView {
                    anchors.fill: parent
                    anchors.topMargin: 196
                    anchors.leftMargin: 40
                    anchors.rightMargin: 40
                    anchors.bottomMargin: 70
                    visible: launcher.aberto !== "" && busca.text === ""
                    cellWidth: 160
                    cellHeight: 130
                    clip: true
                    model: launcher.apps
                    delegate: Rectangle {
                        required property var modelData
                        width: 150; height: 120; radius: 16
                        color: ratoApp.containsMouse ? Tema.c("#2f2640") : "transparent"
                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            Image {
                                width: 44; height: 44
                                source: modelData.icone ? "file://" + modelData.icone : ""
                                fillMode: Image.PreserveAspectFit
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: modelData.icone !== ""
                            }
                            Text { visible: !modelData.icone; text: modelData.nome.substring(0, 2).toUpperCase()
                                   color: Tema.c("#c9bfe0"); font.pixelSize: 24; anchors.horizontalCenter: parent.horizontalCenter }
                            Text { text: modelData.nome; color: Tema.c("#f6f2ff"); font.pixelSize: 12
                                   width: 134; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                   anchors.horizontalCenter: parent.horizontalCenter }
                        }
                        MouseArea { id: ratoApp; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { sistema.abrir(modelData.ficheiro); launcher.visible = false; } }
                    }
                }

                GridView {
                    anchors.fill: parent
                    anchors.topMargin: 196
                    anchors.leftMargin: 40
                    anchors.rightMargin: 40
                    anchors.bottomMargin: 60
                    visible: busca.text !== ""
                    cellWidth: 160
                    cellHeight: 130
                    clip: true
                    model: launcher.resultados
                    delegate: Rectangle {
                        required property var modelData
                        width: 150; height: 120; radius: 16
                        color: ratoRes.containsMouse ? Tema.c("#2f2640") : "transparent"
                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            Image { width: 44; height: 44; source: modelData.icone ? "file://" + modelData.icone : ""
                                    fillMode: Image.PreserveAspectFit; anchors.horizontalCenter: parent.horizontalCenter }
                            Text { text: modelData.nome; color: Tema.c("#f6f2ff"); font.pixelSize: 12
                                   width: 134; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                   anchors.horizontalCenter: parent.horizontalCenter }
                        }
                        MouseArea { id: ratoRes; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { sistema.abrir(modelData.ficheiro); launcher.visible = false; } }
                    }
                }

            }
        }
    }

    // ---- janela do ecrã secundário (LG): papel próprio ----------------------
    Window {
        id: janelaSec
        visible: compositor.ecraSec !== null
        x: compositor.ecraSec ? compositor.ecraSec.x : 0
        y: compositor.ecraSec ? compositor.ecraSec.y : 0
        width: compositor.ecraSec ? compositor.ecraSec.largura : 1
        height: compositor.ecraSec ? compositor.ecraSec.altura : 1
        color: Tema.c("#1d1726")
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint

        Image {
            anchors.fill: parent
            source: sistema.papel2 ? "file://" + sistema.papel2 : ""
            fillMode: Image.PreserveAspectCrop
        }
        Rectangle { anchors.fill: parent; color: Tema.rgba(0.05, 0.03, 0.09, 0.35) }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    menuSec.x = mouse.x; menuSec.y = mouse.y;
                    menuSec.visible = !menuSec.visible;
                }
            }
        }
        Rectangle {
            id: menuSec
            visible: false
            z: 30
            width: 210; height: 108
            radius: 12
            color: Tema.c("#241d30")
            border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.2)
            Column {
                anchors.fill: parent; anchors.margins: 6; spacing: 2
                Repeater {
                    model: [{ t: "Mudar papel de parede", f: 1 },
                            { t: "Configurações de tela", f: 2 },
                            { t: "Encerrar sessão", f: 3 }]
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width; height: 30; radius: 8
                        color: ratoMenuSec.containsMouse ? Tema.c("#3a2f4d") : "transparent"
                        Text { anchors.centerIn: parent; text: modelData.t; color: Tema.c("#e8e2f5"); font.pixelSize: 12 }
                        MouseArea {
                            id: ratoMenuSec
                            anchors.fill: parent; hoverEnabled: true
                            onClicked: {
                                if (modelData.f === 1) seletorPapelSec.visible = true;
                                else if (modelData.f === 2) sistema.tela();
                                else sistema.terminar_sessao();
                                menuSec.visible = false;
                            }
                        }
                    }
                }
            }
        }

        // seletor de papel de parede próprio do ecrã secundário (Monitor 2)
        Rectangle {
            id: seletorPapelSec
            visible: false
            z: 100
            anchors.fill: parent
            color: Tema.rgba(0.04, 0.03, 0.08, 0.96)

            Text {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 20
                anchors.leftMargin: 24
                text: "Papel de parede · Monitor 2"
                color: Tema.c("#f6f2ff"); font.pixelSize: 18; font.weight: Font.DemiBold
            }
            Text {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 20
                text: "✕"
                color: Tema.c("#b6aecb"); font.pixelSize: 16
                MouseArea { anchors.fill: parent; anchors.margins: -8
                            onClicked: seletorPapelSec.visible = false }
            }

            GridView {
                anchors.fill: parent
                anchors.topMargin: 60
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                anchors.bottomMargin: 24
                cellWidth: 200; cellHeight: 130
                clip: true
                model: sistema.papeis()
                delegate: Rectangle {
                    required property var modelData
                    width: 184; height: 114; radius: 10
                    color: Tema.c("#241d30")
                    border.width: 1; border.color: Tema.rgba(1, 1, 1, 0.18)
                    Image {
                        anchors.fill: parent; anchors.margins: 4
                        source: "file://" + modelData.imagem
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        clip: true
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.nome
                        color: Tema.c("#ffffff"); font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            sistema.definirPapel(modelData.imagem, 1);
                            seletorPapelSec.visible = false;
                        }
                    }
                }
            }
        }
    }

    XdgShell {
        onToplevelCreated: (toplevel, xdgSurface) => {
            janelas.adicionar(xdgSurface, toplevel, toplevel.title || "janela", toplevel.appId || "");
        }
    }
}
