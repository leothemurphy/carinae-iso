import QtQuick
// texto branco dos widgets (com uma sombra leve para se ler em qualquer papel de parede)
Text {
    color: "white"
    textFormat: Text.PlainText
    elide: Text.ElideRight
    style: Text.Raised
    styleColor: Qt.rgba(0, 0, 0, 0.42)
}
