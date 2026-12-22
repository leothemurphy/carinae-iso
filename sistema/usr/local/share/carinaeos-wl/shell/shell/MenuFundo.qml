/*
    CarinaeOS — o menu do botão direito no papel de parede (06/12/2026: vidro, como as Configurações).
    Em cima, o papel de parede atual: clicar muda-o; o botão de misturar passa ao seguinte. Depois os atalhos
    (widgets, telas, zonas, terminal, configurações) com os nossos ícones de cor, a área de trabalho, a área
    atual (com o nome) e, em baixo, recarregar o ambiente.
    As opções vêm do menu antigo do Fundo.qml (o que lá estiver, aparece aqui, e cada uma faz o mesmo).
    Abre por cima das janelas; fecha ao escolher, ao clicar no papel de parede ou quando o rato sai dele.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Window
import QtQuick.Effects
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "file:///usr/local/share/carinaeos/comum/tema"
import "file:///usr/local/share/carinaeos/comum/glifos"

Window {
    id: mf
    property var fundo                  // a janela do papel de parede
    property var menu                   // o menu antigo (C.Menu) de onde vêm as opções

    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "CarinaeOS Menu do papel de parede"
    visible: false
    width: 300
    height: caixa.height + 28

    // ---- as opções, arrumadas em grupos --------------------------------------------------------------
    property var opPapel: null          // «Mudar o papel de parede…» (o cartão de cima)
    property var atalhos: []            // widgets, telas, zonas, terminal, configurações
    property var mesa: []               // a área de trabalho (ícones, pastas…)
    property string tituloArea: ""
    property var area: []               // a área atual (renomear, personalizar, nova, apagar)
    property var fim: []                // recarregar o ambiente
    function ler() {
        const at = [], me = [], ar = [], fi = [];
        let tit = "", naArea = false, pp = null;
        const l = menu ? menu.content : [];
        for (let i = 0; i < l.length; i++) {
            const o = l[i];
            if (!o || o.separator || o.visible === false) continue;
            if (o.section) { naArea = true; tit = String(o.text || ""); continue; }
            const t = String(o.text || "");
            if (/^recarregar/i.test(t)) { fi.push(o); continue; }
            if (naArea) { ar.push(o); continue; }
            if (!pp && /papel de parede…$/i.test(t)) { pp = o; continue; }
            if (/widget|^telas|zonas|terminal|^configura/i.test(t)) at.push(o);
            else me.push(o);
        }
        const ordem = [/widget/i, /^telas/i, /zonas/i, /terminal/i, /^configura/i];
        const peso = o => { const t = String(o.text || ""); for (let k = 0; k < ordem.length; k++) if (ordem[k].test(t)) return k; return ordem.length; };
        at.sort((a, b) => peso(a) - peso(b));
        const ordemMesa = [/^(mostrar|esconder)/i, /^nova pasta/i, /^organizar/i, /^abrir a pasta/i];
        const pesoM = o => { const t = String(o.text || ""); for (let k = 0; k < ordemMesa.length; k++) if (ordemMesa[k].test(t)) return k; return ordemMesa.length; };
        me.sort((a, b) => pesoM(a) - pesoM(b));
        opPapel = pp; atalhos = at; mesa = me; area = ar; fim = fi;
        tituloArea = tit.replace(/^Área:\s*/i, "");
    }
    function icone(o) { return typeof o.icon === "string" ? o.icon : (o.icon && o.icon.name ? o.icon.name : String(o.icon || "")); }
    function escolher(o) {
        if (!o || o.enabled === false) return;
        fechar();
        o.clicked();
    }

    // ---- abrir e fechar --------------------------------------------------------------------------------
    property bool entrou: false
    function abrir(x, y) {
        ler();
        const s = fundo.screen;
        mf.screen = s;
        const gx = fundo.x + x, gy = fundo.y + y;
        const sx = s ? s.virtualX : 0, sy = s ? s.virtualY : 0, sw = s ? s.width : 1920, sh = s ? s.height : 1080;
        mf.x = gx + width > sx + sw - 4 ? Math.max(sx + 4, gx - width + 14) : gx - 14;
        mf.y = gy + height > sy + sh - 60 ? Math.max(sy + 36, gy - height + 14) : gy - 14;
        entrou = false;
        visible = true;
        caixa.opacity = 0; caixa.scale = 0.95;
        abrirAnim.restart();
        semRato.restart();
    }
    function fechar() { visible = false; sair.stop(); semRato.stop(); }
    NumberAnimation { id: abrirAnim; target: caixa; properties: "opacity,scale"; to: 1; duration: 160; easing.type: Easing.OutCubic }
    Timer { id: sair; interval: 650; onTriggered: mf.fechar() }
    Timer { id: semRato; interval: 6000; onTriggered: if (!mf.entrou) mf.fechar() }

    // ---- o desenho ---------------------------------------------------------------------------------------
    readonly property color texto1: Tema.c("#ffffff")
    readonly property color texto2: Tema.c("#b9b2cc")
    readonly property color realce: Tema.rgba(1, 1, 1, 0.09)
    readonly property string papel: fundo ? String(fundo.papelVisto || "") : ""

    Rectangle { x: 10; y: 16; width: caixa.width + 4; height: caixa.height; radius: 24; color: Qt.rgba(0, 0, 0, 0.18); opacity: caixa.opacity }
    Item {
        id: caixa
        x: 12; y: 10
        width: mf.width - 24
        height: col.implicitHeight + 16
        transformOrigin: Item.TopLeft

        // vidro: o pedaço do papel de parede que está por trás, desfocado, com as nossas cores por cima
        Item {
            id: vidroFonte
            anchors.fill: parent
            visible: false
            clip: true
            Image {
                x: fundo ? -(mf.x + caixa.x - fundo.x) : 0
                y: fundo ? -(mf.y + caixa.y - fundo.y) : 0
                width: fundo ? fundo.width : 0; height: fundo ? fundo.height : 0
                source: mf.papel          // (12/12) fica carregada: abrir o menu não a lê outra vez
                sourceSize: Qt.size(width / 3, height / 3)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Rectangle { id: mascara; anchors.fill: parent; radius: 22; visible: false; layer.enabled: true }
        MultiEffect {
            anchors.fill: parent
            source: vidroFonte
            blurEnabled: true; blur: 1.0; blurMax: 48
            autoPaddingEnabled: false       // (12/12) o desfoque fica dentro da caixa, não enche a janela
            saturation: 0.2
            maskEnabled: true; maskSource: mascara
        }
        Rectangle {
            anchors.fill: parent
            radius: 22
            color: Tema.rgba(0.08, 0.07, 0.12, 0.70)
            border.color: Tema.rgba(1, 1, 1, 0.12)
        }
        HoverHandler {
            onHoveredChanged: {
                if (hovered) { mf.entrou = true; sair.stop(); }
                else if (mf.entrou) sair.restart();
            }
        }
        Column {
            id: col
            x: 8; y: 8; width: parent.width - 16
            spacing: 1

            // o papel de parede atual: clicar muda-o, ⤨ passa ao seguinte
            Item {
                width: parent.width; height: 118
                Rectangle { id: mascaraPapel; anchors.fill: parent; radius: 16; visible: false; layer.enabled: true }
                Image {
                    id: miniPapel
                    anchors.fill: parent
                    source: mf.papel          // (12/12) fica carregada: abrir o menu não a lê outra vez
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                MultiEffect { anchors.fill: parent; source: miniPapel; maskEnabled: true; maskSource: mascaraPapel
                              brightness: mpapel.containsMouse ? 0.06 : 0 }
                Rectangle {
                    anchors.fill: parent; radius: 16
                    gradient: Gradient {
                        GradientStop { position: 0.45; color: "transparent" }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.62) }
                    }
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                }
                MouseArea { id: mpapel; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: mf.escolher(mf.opPapel) }
                Column {
                    x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 11
                    Text { text: "Papel de parede"; color: "white"; font.pixelSize: 15; font.weight: Font.Bold }
                    Text { text: "Alterar"; color: Qt.rgba(1, 1, 1, 0.78); font.pixelSize: 12 }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                    width: 32; height: 32; radius: 16
                    color: mmist.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.35)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                    Glifo { anchors.centerIn: parent; nome: "misturar"; width: 16; height: 16; cor: "#ffffff" }
                    MouseArea { id: mmist; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: Sistema.papelSeguinte() }
                }
            }
            Item { width: 1; height: 6 }
            Repeater { model: mf.atalhos; delegate: Opcao { required property var modelData; o: modelData; onEscolhida: mf.escolher(modelData) } }
            Separador { visible: mf.mesa.length > 0 }
            Repeater { model: mf.mesa; delegate: Opcao { required property var modelData; o: modelData; onEscolhida: mf.escolher(modelData) } }
            Separador { visible: mf.area.length > 0 }
            Item {
                visible: mf.area.length > 0
                width: parent.width; height: 28
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "Área"; color: mf.texto2; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle {
                    x: 46; anchors.verticalCenter: parent.verticalCenter
                    width: nomeArea.implicitWidth + 18; height: 22; radius: 11
                    color: Tema.c("#a993ff")
                    Text { id: nomeArea; anchors.centerIn: parent; text: mf.tituloArea; color: Tema.c("#1d1b24"); font.pixelSize: 12; font.weight: Font.DemiBold }
                }
            }
            Repeater { model: mf.area; delegate: Opcao { required property var modelData; o: modelData; onEscolhida: mf.escolher(modelData) } }
            Separador { visible: mf.fim.length > 0 }
            Repeater { model: mf.fim; delegate: Opcao { required property var modelData; o: modelData; pequena: true; onEscolhida: mf.escolher(modelData) } }
        }
    }

    component Separador: Item {
        width: parent ? parent.width : 0; height: 9
        Rectangle { anchors.centerIn: parent; width: parent.width - 20; height: 1; color: Tema.rgba(1, 1, 1, 0.09) }
    }
    component Opcao: Rectangle {
        id: op
        property var o
        property bool pequena: false
        readonly property string t: o ? String(o.text || "") : ""
        readonly property string ic: o ? mf.icone(o) : ""
        readonly property bool perigo: /^apagar/i.test(t)
        readonly property bool ativo: o ? o.enabled !== false : false
        width: parent ? parent.width : 0; height: pequena ? 30 : 34; radius: height / 2
        color: ro.containsMouse && ativo ? (perigo ? Qt.rgba(1, 0.33, 0.33, 0.22) : mf.realce) : "transparent"
        opacity: ativo ? 1 : 0.4
        IconeQuadrado {
            id: q
            x: 8; anchors.verticalCenter: parent.verticalCenter
            nome: op.ic; lado: op.pequena ? 20 : 24
            corForcada: tem ? "" : Tema.c("#5c6272")
            C.Icon { visible: !q.tem; anchors.centerIn: parent; width: q.lado * 0.62; height: width; source: op.ic; color: "white" }
        }
        Text {
            anchors.left: q.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: op.t.replace(/\s*\(as janelas passam para outra\)/, "").replace(/ desta área…$/, "…")
            elide: Text.ElideRight
            color: op.perigo ? "#ff9e94" : (op.pequena ? mf.texto2 : mf.texto1)
            font.pixelSize: op.pequena ? 12 : 13
        }
        signal escolhida()
        MouseArea { id: ro; anchors.fill: parent; hoverEnabled: true; cursorShape: op.ativo ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (op.ativo) op.escolhida() }
    }
}
