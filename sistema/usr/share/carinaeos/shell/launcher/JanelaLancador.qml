// Base do Launchpad portado — versão Item, para embutir no compositor.
import QtQuick

Item {
    id: janela
    property Item keyEventProxy: null
    property bool ativo: true

    focus: true

    signal keyEscapePressed()
    signal keyReturnPressed()
    signal keyUpPressed()
    signal keyDownPressed()
    signal keyLeftPressed()
    signal keyRightPressed()

    Keys.onEscapePressed: keyEscapePressed()
    Keys.onReturnPressed: keyReturnPressed()
    Keys.onUpPressed: keyUpPressed()
    Keys.onDownPressed: keyDownPressed()
    Keys.onLeftPressed: keyLeftPressed()
    Keys.onRightPressed: keyRightPressed()
}
