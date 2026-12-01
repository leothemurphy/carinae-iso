// Substituto de Kirigami.Icon: recebe o nome do ícone e resolve pelo tema (Python).
import QtQuick
import "file:///usr/local/share/carinaeos/comum/tema"

Item {
    id: raiz
    property string source: ""
    property color color: Tema.c("#ffffff")
    property bool isMask: true
    property real fonteTamanho: 0

    implicitWidth: img.implicitWidth
    implicitHeight: img.implicitHeight

    Image {
        id: img
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
        sourceSize.width: Math.max(16, Math.round(width))
        sourceSize.height: Math.max(16, Math.round(height))
        source: raiz.source === "" ? "" : "file://" + sistema.icone(raiz.source)
    }
}
