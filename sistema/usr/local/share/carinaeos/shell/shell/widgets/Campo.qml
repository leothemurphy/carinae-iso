import QtQuick
import QtQuick.Controls.Basic as QQC2
import CarinaeOS.Base
// campo de escrever dos widgets: ao carregar, o teclado vem para o papel de parede
QQC2.TextField {
    id: campo
    property var w
    height: 30
    font.pixelSize: 13
    padding: 6
    color: "#1d1530"
    background: Rectangle { radius: 8; color: "white"; border.color: "#7c4dff"; border.width: campo.activeFocus ? 2 : 1 }
    function focar() { if (w) Sistema.focarTeclado(w.fundo); forceActiveFocus(); }
    onPressed: focar()
}
