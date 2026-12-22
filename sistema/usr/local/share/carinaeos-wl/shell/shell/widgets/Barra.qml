import QtQuick
// uma linha com nome, valor e uma barra (processador, memória, disco…)
Item {
    id: barra
    property string nome
    property real valor
    property string texto
    property bool quente: false
    width: parent ? parent.width : 200
    height: 28
    Texto { text: barra.nome; font.pixelSize: 12; anchors.left: parent.left }
    Texto { text: barra.texto; font.pixelSize: 12; opacity: 0.8; anchors.right: parent.right }
    Rectangle {
        anchors.bottom: parent.bottom; width: parent.width; height: 6; radius: 3
        color: Qt.rgba(1, 1, 1, 0.15)
        Rectangle {
            height: parent.height; radius: 3
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, barra.valor)))
            color: barra.quente || barra.valor >= 0.9 ? "#ff6b6b" : barra.valor >= 0.75 ? "#ffb74d" : "#9f86ff"
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }
    }
}
