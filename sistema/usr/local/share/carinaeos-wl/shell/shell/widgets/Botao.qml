import QtQuick
import CarinaeOS.Compat as C
// botão redondo com um ícone (tocar, seguinte, +, −…)
Rectangle {
    id: botao
    property string icone
    property string texto: ""
    property bool grande: false
    property bool ligado: false
    signal clicado()
    width: texto ? rotulo.implicitWidth + 24 : (grande ? 40 : 32)
    height: grande ? 40 : 32
    radius: height / 2
    color: ligado ? "#7c4dff" : area.pressed ? Qt.rgba(1, 1, 1, 0.30) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.20)
                  : Qt.rgba(1, 1, 1, grande || texto ? 0.14 : 0)
    opacity: enabled ? 1 : 0.4
    C.Icon {
        visible: !botao.texto
        anchors.centerIn: parent
        width: botao.grande ? 22 : 18; height: width
        source: botao.icone; color: "white"
    }
    Texto { id: rotulo; visible: !!botao.texto; anchors.centerIn: parent; text: botao.texto; font.pixelSize: 13 }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: botao.clicado() }
}
