import QtQuick
import QtQuick.Controls.Basic as QQC2
import CarinaeOS.Base
// Tarefas: uma lista com caixas para marcar; guardada no próprio widget (widgets.json)
Item {
    id: tar
    property var w
    property var cartao
    readonly property real altura: Math.max(150, coluna.implicitHeight)
    readonly property var itens: cartao.dados.itens || []
    function gravar(l) { w.mudar(cartao.dados.id, { itens: l }); }
    function juntar(t) { if (t.trim()) gravar(itens.concat([{ t: t.trim(), f: false }])); }
    function marcar(i) { const l = JSON.parse(JSON.stringify(itens)); l[i].f = !l[i].f; gravar(l); }
    function tirar(i) { const l = itens.slice(); l.splice(i, 1); gravar(l); }
    function limpar() { gravar(itens.filter(x => !x.f)); }
    Column {
        id: coluna
        width: parent.width
        spacing: 6
        Item {
            width: parent.width; height: 22
            Texto { text: "Tarefas"; font.pixelSize: 13; font.weight: Font.DemiBold; opacity: 0.85 }
            Texto {
                anchors.right: parent.right
                visible: tar.itens.some(x => x.f)
                text: "limpar feitas"; font.pixelSize: 11; opacity: limparR.containsMouse ? 1 : 0.6
                MouseArea { id: limparR; anchors.fill: parent; hoverEnabled: true; onClicked: tar.limpar() }
            }
        }
        Repeater {
            model: tar.itens
            delegate: Item {
                required property var modelData
                required property int index
                width: coluna.width; height: Math.max(24, linha.implicitHeight + 4)
                Rectangle {
                    id: caixa
                    width: 18; height: 18; radius: 5; y: 3
                    color: modelData.f ? "#7c4dff" : "transparent"
                    border.color: modelData.f ? "#7c4dff" : Qt.rgba(1, 1, 1, 0.7); border.width: 1.5
                    Texto { anchors.centerIn: parent; text: "✓"; visible: modelData.f; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: tar.marcar(index) }
                }
                Texto {
                    id: linha
                    anchors.left: caixa.right; anchors.leftMargin: 8; anchors.right: fora.left; anchors.rightMargin: 4
                    text: modelData.t; font.pixelSize: 14; wrapMode: Text.Wrap
                    font.strikeout: modelData.f; opacity: modelData.f ? 0.5 : 1
                    MouseArea { anchors.fill: parent; onClicked: tar.marcar(index) }
                }
                Texto {
                    id: fora
                    anchors.right: parent.right; y: 2
                    text: "×"; font.pixelSize: 16; opacity: foraR.containsMouse ? 0.9 : 0.3
                    MouseArea { id: foraR; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: tar.tirar(index) }
                }
            }
        }
        Campo {
            id: nova
            w: tar.w
            width: parent.width
            placeholderText: "Nova tarefa…"
            onActiveFocusChanged: tar.cartao.editando = activeFocus
            onAccepted: { tar.juntar(text); text = ""; }
            Keys.onEscapePressed: focus = false
        }
    }
}
