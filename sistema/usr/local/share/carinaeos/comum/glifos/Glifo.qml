// CarinaeOS — um dos nossos símbolos de traço, numa cor (sem quadrado).
import QtQuick
import "glifos.js" as G

Image {
    property string nome: ""
    property color cor: "#ffffff"
    property real espessura: 2
    readonly property bool tem: G.nome(nome) !== ""
    width: 20; height: 20
    sourceSize: Qt.size(width * 2, height * 2)
    source: G.svg(nome, String(cor), espessura)
    smooth: true
}
