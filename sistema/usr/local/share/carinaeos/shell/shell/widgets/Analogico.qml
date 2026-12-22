import QtQuick
// Relógio de ponteiros
Item {
    id: ana
    property var w
    property var cartao
    property date agora: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: ana.agora = new Date() }
    readonly property real lado: Math.min(width, height)
    Item {
        id: mostrador
        width: ana.lado; height: ana.lado
        anchors.centerIn: parent
        Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.06); border.color: Qt.rgba(1, 1, 1, 0.25) }
        Repeater {
            model: 60
            delegate: Item {
                required property int index
                width: mostrador.width; height: mostrador.height
                rotation: index * 6
                Rectangle {
                    readonly property bool hora: index % 5 === 0
                    x: (parent.width - width) / 2; y: 5
                    width: hora ? 3 : 1; height: hora ? 10 : 4; radius: 1
                    color: "white"; opacity: hora ? 0.9 : 0.4
                }
            }
        }
        Texto {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.62
            text: ana.agora.getDate() + " " + ana.w.meses[ana.agora.getMonth()].substring(0, 3)
            font.pixelSize: 11; opacity: 0.7
        }
        component Ponteiro: Item {
            id: pt
            property real angulo
            property real comprido
            property real grosso
            property color cor: "white"
            width: parent ? parent.width : 0; height: parent ? parent.height : 0
            rotation: angulo
            Rectangle {
                x: (parent.width - pt.grosso) / 2; y: parent.height / 2 - pt.comprido
                width: pt.grosso; height: pt.comprido + 8; radius: pt.grosso / 2
                color: pt.cor
            }
        }
        Ponteiro { angulo: (ana.agora.getHours() % 12) * 30 + ana.agora.getMinutes() * 0.5; comprido: mostrador.height * 0.26; grosso: 5 }
        Ponteiro { angulo: ana.agora.getMinutes() * 6 + ana.agora.getSeconds() * 0.1; comprido: mostrador.height * 0.38; grosso: 3 }
        Ponteiro { angulo: ana.agora.getSeconds() * 6; comprido: mostrador.height * 0.42; grosso: 1.5; cor: "#ff8a65" }
        Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: "#ff8a65" }
    }
}
