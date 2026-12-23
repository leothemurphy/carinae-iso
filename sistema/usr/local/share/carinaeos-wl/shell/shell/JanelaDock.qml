/*
    CarinaeOS — a janela que segura a Dock (o mesmo Dock.qml que corria no Plasma),
    em baixo e ao centro do ecrã principal. Reserva a altura do vidro para as janelas não a taparem.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import CarinaeOS.Base
import "../dock"

Window {
    id: janela

    readonly property var ecra: Qt.application.screens[Sistema.indicePrincipal]

    screen: ecra
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "CarinaeOS Dock"
    // no modelo Windows 11 a barra ocupa a largura toda do ecrã
    width: dock.win && ecra ? ecra.width : Math.max(100, Math.ceil(dock.comprimento))
    height: Math.max(20, dock.alturaVidro)
    x: ecra ? ecra.virtualX + Math.round((ecra.width - width) / 2) : 0
    y: ecra ? ecra.virtualY + ecra.height - height : 0

    Dock {
        id: dock
        anchors.fill: parent
    }

    // Super+1..9 (vem do carinae-wm)
    Connections {
        target: Sistema
        function onAtivarTarefa(n) { dock.modelo.requestActivateByPosition(n); }
    }

    // ---- mostrar a Dock (Configurações › Dock): sempre / esconder e aparecer com o rato / sem Dock ----
    // ~/.config/carinaeos-dock.json  "visibilidade": "sempre" | "esconder" | "nao"
    property string modo: "sempre"
    property bool recolhida: false          // no modo "esconder": está escondida agora
    readonly property bool mostrar: modo === "sempre" || (modo === "esconder" && !recolhida)
    onModoChanged: { recolhida = modo === "esconder"; reservar.restart(); }
    // esconde-se quando o rato sai (e a onda da lupa já desceu)
    Timer {
        id: recolher
        interval: 900
        running: janela.modo === "esconder" && !janela.recolhida && !dock.sobre && dock.forca < 0.03
                 && !dock.lancadorAberto && !dock.menuAberto && dock.previasAbertas === 0 && !segurar.running
        onTriggered: janela.recolhida = true
    }
    // depois de um clique na Dock (menu de um ícone, prévia…) fica à vista mais uns segundos
    Timer { id: segurar; interval: 8000 }
    PointHandler {
        target: null
        parent: dock
        acceptedButtons: Qt.AllButtons
        onActiveChanged: if (active) segurar.restart()
    }
    // a faixa invisível no fundo do ecrã: o rato chega lá e a Dock aparece
    Window {
        id: gatilho
        screen: janela.ecra
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
        color: Qt.rgba(0, 0, 0, 0.01)
        title: "CarinaeOS Dock escondida"
        Component.onCompleted: Sistema.tornarPainel(gatilho, 2, 0)   // painel, sem reservar espaço
        width: Math.max(200, janela.width)
        height: 3
        x: janela.ecra ? janela.ecra.virtualX + Math.round((janela.ecra.width - width) / 2) : 0
        y: janela.ecra ? janela.ecra.virtualY + janela.ecra.height - height : 0
        visible: janela.modo === "esconder" && janela.recolhida
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: aparecer.restart()
            onExited: aparecer.stop()
        }
        Timer { id: aparecer; interval: 120; onTriggered: janela.recolhida = false }
    }

    Timer { id: reservar; interval: 60; onTriggered: Sistema.reservar(janela, 2, janela.modo === "sempre" ? janela.height : 0) }
    onXChanged: reservar.restart()
    onYChanged: reservar.restart()
    onWidthChanged: reservar.restart()
    onHeightChanged: reservar.restart()

    Component.onCompleted: {
        Sistema.tornarPainel(janela, 2, height);
        visible = Qt.binding(() => janela.mostrar);
    }

    // ---- a faixa do lançador ao encostar o rato à beira direita (Configurações › Dock) ----
    property bool bordaLigada: false
    function lerBorda() {
        let j = {};
        try { j = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/lancador.json") || "{}") || {}; } catch (e) { j = {}; }
        janela.bordaLigada = j.borda === true && j.estilo !== "ecra";
        let d = {};
        try { d = JSON.parse(Sistema.lerTexto(Sistema.casa + "/.config/carinaeos-dock.json") || "{}") || {}; } catch (e) { d = {}; }
        const v = ["sempre", "esconder", "nao"].indexOf(d.visibilidade) >= 0 ? d.visibilidade : "sempre";
        if (v !== janela.modo) janela.modo = v;
    }
    // 05/12: só relê a opção (antes também escondia e voltava a mostrar a beira de 3 em 3 s — se o rato chegava
    // nesse instante, o lançador não abria)
    Timer {
        interval: 3000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: janela.lerBorda()
    }
    // 05/12: a beira é um PAINEL da Aurora (como a Dock), na camada dos painéis da Gravidade-wl: fica sempre por
    // cima das janelas e por baixo do lançador e dos menus. Antes era uma "dica" (Qt.ToolTip), que no Wayland é
    // um popup preso à Dock: a Gravidade podia afastá-la da beira ou fechá-la ao clicar noutro sítio.
    Window {
        id: borda
        screen: janela.ecra
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
        color: Qt.rgba(0, 0, 0, 0.01)
        title: "CarinaeOS Beira"
        Component.onCompleted: Sistema.tornarPainel(borda, 2, 0)   // painel, sem reservar espaço
        // a beira direita toda, menos a barra de cima (antes só o meio: em cima e em baixo não abria)
        width: 3
        height: janela.ecra ? janela.ecra.height - 44 : 400
        x: janela.ecra ? janela.ecra.virtualX + janela.ecra.width - width : 0
        y: janela.ecra ? janela.ecra.virtualY + 44 : 0
        visible: janela.bordaLigada
        MouseArea {
            id: rato
            anchors.fill: parent
            hoverEnabled: true
            onEntered: espera.restart()
            onExited: espera.stop()
        }
        Timer { id: espera; interval: 180; onTriggered: dock.abrirFaixa() }
    }
}
