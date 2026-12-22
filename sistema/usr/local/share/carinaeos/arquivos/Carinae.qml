// CarinaeOS — Documentos, aspeto Carinae (de teste): a janela. Tem um painel (um Documentos inteiro,
// Painel.qml) ou, com o botão dos dois painéis (F6), dois painéis iguais lado a lado: como dois Documentos
// abertos na mesma janela, cada um com a sua barra lateral, abas, caminho, menus e atalhos. O painel onde se
// clicou por último tem a borda violeta e é o dos atalhos. Ao meio: «Copiar →», «← Copiar», «Transferir →»,
// «← Transferir» (o Transferir move de verdade: apaga da origem depois de chegar ao destino).
// (Feito a partir de ferramentas/documentos-novo/janela.qml pelo fazer-carinae.py.)
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: win
    readonly property string modoEscolher: arquivos.escolher.modo || ""
    width: modoEscolher ? 1040 : 1220; height: modoEscolher ? 680 : 780
    minimumWidth: 720; minimumHeight: 460
    // abre sempre maximizado (pedido do Leo, 05/12/2026); as janelas de Abrir/Guardar das outras apps não
    visibility: modoEscolher ? Window.Windowed : Window.Maximized
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    font.family: "Inter"
    font.pixelSize: 13

    readonly property bool maximizada: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property bool escuro: arquivos.escuro
    property bool duplo: false
    property var b: null                       // o motor do segundo painel (criado só quando se liga)
    property string lado: "A"                  // o painel ativo
    property int larguraAntes: 0
    readonly property var arqAtivo: lado === "B" && b ? b : arquivos
    title: modoEscolher ? (arquivos.escolher.titulo || (modoEscolher === "abrir" ? "Abrir" : "Salvar")) : arqAtivo.titulo
    onActiveChanged: if (active) { arquivos.verificarPasta(); if (duplo && b) b.verificarPasta() }

    function ligarDuplo(on) {
        if (on === duplo) return;
        if (on && !b) b = paineis.criar(arquivos.pagina === "" ? arquivos.caminho : arquivos.casa);
        if (on && !painelB.item) painelB.setSource("Painel.qml", { arq: b, win: win, objectName: "painelB" });
        if (on && !maximizada && width < 1500) {
            larguraAntes = width;
            const w = Math.min(Screen.desktopAvailableWidth - 40, 1640);
            x = Math.max(0, x - (w - width) / 2);
            width = w;
        }
        if (!on && larguraAntes && !maximizada) { width = larguraAntes; larguraAntes = 0; }
        duplo = on;
        lado = on ? "B" : "A";
        console.log("[documentos] dois painéis:", on);
    }

    // a Entrada abre sempre em dois painéis (estilo FTP): à esquerda a Entrada, à direita uma pasta para onde
    // arrumar (os Documentos, da primeira vez). Ao sair da Entrada, se foi ela que abriu os dois painéis, volta a
    // um só; se os dois painéis já estavam abertos antes, ficam.
    property bool duploPelaEntrada: false
    onDuploChanged: if (!duplo) duploPelaEntrada = false
    function pastaDocumentos() {
        const nav = arquivos.navLeve;
        for (let i = 0; i < nav.length; i++) if (nav[i].icone === "win:pasta-documentos") return nav[i].caminho;
        return "";
    }
    Connections {
        target: arquivos
        function onCaminhoMudou() {
            if (win.modoEscolher) return;
            if (arquivos.pagina === "entrada") {
                if (!win.duplo) {
                    const novo = !win.b;
                    win.ligarDuplo(true);
                    win.duploPelaEntrada = true;
                    // o lado direito tem de ser uma PASTA (os botões Copiar/Transferir só funcionam para uma pasta):
                    // da primeira vez os Documentos; se tinha ficado no Início, na Galeria, etc., também
                    if (win.b && (novo || win.b.pagina !== "")) win.b.entrar(win.pastaDocumentos() || arquivos.casa);
                    win.lado = "A";
                } else if (win.b && win.b.pagina !== "") {
                    win.b.entrar(win.pastaDocumentos() || arquivos.casa);
                }
            } else if (win.duploPelaEntrada) {
                win.ligarDuplo(false);
                win.duploPelaEntrada = false;
            }
        }
    }

    // o claro/escuro é o mesmo nos dois painéis
    Connections {
        target: arquivos
        function onTemaMudou() { if (win.b && win.b.escuro !== arquivos.escuro) win.b.alternarTema() }
    }
    Connections {
        target: win.b
        ignoreUnknownSignals: true
        function onTemaMudou() { if (win.b.escuro !== arquivos.escuro) arquivos.alternarTema() }
    }

    // o fundo por trás dos dois cartões
    Rectangle {
        anchors.fill: parent
        visible: win.duplo
        radius: win.maximizada ? 0 : 12
        color: win.escuro ? Tema.c("#121214") : Tema.c("#dcdce2")
        border.width: win.maximizada ? 0 : 1
        border.color: win.escuro ? Tema.c("#3a3a3e") : Tema.rgba(0, 0, 0, 0.18)
        MouseArea {
            anchors.fill: parent
            onPressed: win.startSystemMove()
            onDoubleClicked: win.maximizada ? win.showNormal() : win.showMaximized()
        }
    }

    Loader {
        id: painelA
        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.margins: win.duplo ? 6 : 0
        width: win.duplo ? (parent.width - meio.width) / 2 - 6 : parent.width
        Component.onCompleted: setSource("Painel.qml", { arq: arquivos, win: win, objectName: "painelA" })
    }
    Binding { target: painelA.item; property: "duplo"; value: win.duplo; when: painelA.status === Loader.Ready }
    Binding { target: painelA.item; property: "ativo"; value: !win.duplo || win.lado === "A"; when: painelA.status === Loader.Ready }
    Binding { target: painelA.item; property: "mostrarBotoes"; value: !win.duplo; when: painelA.status === Loader.Ready }
    Binding { target: painelA.item; property: "semBorda"; value: win.duplo ? Qt.RightEdge : 0; when: painelA.status === Loader.Ready }
    Binding { target: painelA.item; property: "outro"; value: win.b; when: painelA.status === Loader.Ready }
    Connections {
        target: painelA.item
        ignoreUnknownSignals: true
        function onPedirDuplo() { win.ligarDuplo(!win.duplo) }
        function onAtivado() { win.lado = "A" }
        function onAbrirNoOutro(c) { win.ligarDuplo(true); win.b.entrar(c) }
    }

    // ao meio: copiar/transferir o que está escolhido de um lado para o outro.
    // «Copiar» mantém o original (enviarSelecaoPara(..., false));
    // «Transferir» move de verdade e só apaga da origem depois de chegar ao destino
    // (enviarSelecaoPara(..., true) → _colar_fundo(..., true) → shutil.move com barra de progresso).
    Item {
        id: meio
        visible: win.duplo
        anchors.left: painelA.right; anchors.top: parent.top; anchors.bottom: parent.bottom
        width: win.duplo ? 52 : 0
        Column {
            anchors.centerIn: parent
            spacing: 10

            // ===== COPIAR (o que já existia; mantém o original) =====
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Copiar"; font.pixelSize: 11
                   color: win.escuro ? "#98989d" : "#6e6e73" }
            Repeater {
                model: [{ seta: "→", de: "A", dica: "Copiar o que está escolhido à esquerda para a pasta da direita" },
                        { seta: "←", de: "B", dica: "Copiar o que está escolhido à direita para a pasta da esquerda" }]
                delegate: Rectangle {
                    required property var modelData
                    readonly property var origem: modelData.de === "A" ? arquivos : win.b
                    readonly property var destino: modelData.de === "A" ? win.b : arquivos
                    // destino: uma pasta, ou a Entrada (o que se envia para a Entrada vai para as Transferências)
                    readonly property bool pode: !!origem && !!destino && origem.selecao.length > 0
                                                 && (destino.pagina === "" || destino.pagina === "entrada")
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 38; height: 38; radius: 19
                    color: pode ? (rSeta.pressed ? Qt.darker(Tema.c("#6d4ae0"), 1.2) : Tema.c("#6d4ae0")) : (win.escuro ? "#3a3a3e" : "#c7c7cf")
                    Text { anchors.centerIn: parent; text: parent.modelData.seta; color: "white"; font.pixelSize: 19; font.weight: Font.Bold }
                    MouseArea { id: rSeta; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    const o = parent.origem, d = parent.destino;
                                    if (parent.pode) { o.enviarSelecaoPara(d.caminho, false); return }
                                    // desligado: diz porquê (e fica anotado para se perceber problemas)
                                    if (o) o.registarDepuracao("botão desligado: origem=" + (o ? o.caminho : "-") + " seleção=" + (o ? o.selecao.length : 0)
                                                               + " destino=" + (d ? d.caminho : "-") + " página do destino=" + (d ? d.pagina : "-"));
                                    if (!o || !d) return;
                                    if (o.selecao.length === 0) o.avisar("Escolha primeiro um ficheiro deste lado");
                                    else if (d.pagina !== "" && d.pagina !== "entrada") o.avisar("Do outro lado abra uma pasta ou a Entrada (os ficheiros vão para lá)");
                                } }
                    ToolTip { visible: rSeta.containsMouse; text: parent.modelData.dica; delay: 400 }
                }
            }

            // ===== TRANSFERIR (NOVO: move de verdade, apaga da origem) =====
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Transferir"; font.pixelSize: 11
                   color: win.escuro ? "#98989d" : "#6e6e73" }
            Repeater {
                model: [{ seta: "→", de: "A", dica: "Mover o que está escolhido à esquerda para a pasta da direita (sai da esquerda)" },
                        { seta: "←", de: "B", dica: "Mover o que está escolhido à direita para a pasta da esquerda (sai da direita)" }]
                delegate: Rectangle {
                    required property var modelData
                    readonly property var origem: modelData.de === "A" ? arquivos : win.b
                    readonly property var destino: modelData.de === "A" ? win.b : arquivos
                    // destino: uma pasta, ou a Entrada (o que se envia para a Entrada vai para as Transferências)
                    readonly property bool pode: !!origem && !!destino && origem.selecao.length > 0
                                                 && (destino.pagina === "" || destino.pagina === "entrada")
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 38; height: 38; radius: 19
                    // verde-água, para não se confundir com o violeta do Copiar
                    color: pode ? (rSeta2.pressed ? Qt.darker(Tema.c("#2f9e7a"), 1.2) : Tema.c("#2f9e7a")) : (win.escuro ? "#3a3a3e" : "#c7c7cf")
                    Text { anchors.centerIn: parent; text: parent.modelData.seta; color: "white"; font.pixelSize: 19; font.weight: Font.Bold }
                    MouseArea { id: rSeta2; anchors.fill: parent; hoverEnabled: true
                                onClicked: {
                                    const o = parent.origem, d = parent.destino;
                                    if (parent.pode) { o.enviarSelecaoPara(d.caminho, true); return }
                                    // desligado: diz porquê (e fica anotado para se perceber problemas)
                                    if (o) o.registarDepuracao("botão desligado: origem=" + (o ? o.caminho : "-") + " seleção=" + (o ? o.selecao.length : 0)
                                                               + " destino=" + (d ? d.caminho : "-") + " página do destino=" + (d ? d.pagina : "-"));
                                    if (!o || !d) return;
                                    if (o.selecao.length === 0) o.avisar("Escolha primeiro um ficheiro deste lado");
                                    else if (d.pagina !== "" && d.pagina !== "entrada") o.avisar("Do outro lado abra uma pasta ou a Entrada (os ficheiros vão para lá)");
                                } }
                    ToolTip { visible: rSeta2.containsMouse; text: parent.modelData.dica; delay: 400 }
                }
            }
        }
    }

    Loader {
        id: painelB
        visible: win.duplo
        anchors.left: meio.right; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.margins: 6; anchors.leftMargin: 0
    }
    Binding { target: painelB.item; property: "duplo"; value: true; when: painelB.status === Loader.Ready }
    Binding { target: painelB.item; property: "ativo"; value: win.duplo && win.lado === "B"; when: painelB.status === Loader.Ready }
    Binding { target: painelB.item; property: "mostrarBotoes"; value: true; when: painelB.status === Loader.Ready }
    Binding { target: painelB.item; property: "semBorda"; value: Qt.LeftEdge; when: painelB.status === Loader.Ready }
    Binding { target: painelB.item; property: "outro"; value: arquivos; when: painelB.status === Loader.Ready }
    Connections {
        target: painelB.item
        ignoreUnknownSignals: true
        function onPedirDuplo() { win.ligarDuplo(false) }
        function onAtivado() { win.lado = "B" }
        function onAbrirNoOutro(c) { arquivos.entrar(c) }
    }
}