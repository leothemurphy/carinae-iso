/*
    CarinaeOS — o vidro líquido dos widgets: o papel de parede que está por trás aparece através do vidro,
    quase nítido, e dobrado na orla como por uma lente (refração), com reflexos de luz na borda.
    O desenho é feito pelo widgets/vidro.frag.qsb. Fica num ficheiro à parte: se faltar alguma peça
    (o módulo QtQuick.Effects ou o desenho), os widgets ficam com o vidro escuro.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Effects

Item {
    id: vidro
    property Item papel                 // a imagem do papel de parede
    property rect zona                  // o pedaço do papel que está por trás do widget
    property real raio: 28
    property color tinta: "transparent"  // a cor escolhida para o widget (com a opacidade escolhida)

    // sombra muito suave por baixo (o vidro a flutuar)
    Rectangle { x: 3; y: 8; width: parent.width - 6; height: parent.height - 4; radius: vidro.raio; color: Qt.rgba(0, 0, 0, 0.10) }
    Rectangle { x: 1; y: 4; width: parent.width - 2; height: parent.height - 2; radius: vidro.raio; color: Qt.rgba(0, 0, 0, 0.08) }

    ShaderEffectSource {
        id: bruto
        anchors.fill: parent
        sourceItem: vidro.papel
        sourceRect: vidro.zona
        visible: false
    }
    // só um nadinha desfocado (o vidro líquido é transparente, não fosco)
    MultiEffect {
        id: leve
        anchors.fill: parent
        source: bruto
        blurEnabled: true
        blur: 0.35
        blurMax: 12
        saturation: 0.18
        brightness: 0.04
    }
    ShaderEffectSource {
        id: fonte
        sourceItem: leve
        hideSource: true
        visible: false
    }
    ShaderEffect {
        anchors.fill: parent
        property var fonte: fonte
        property size tamanho: Qt.size(width, height)
        property real raio: vidro.raio
        property real borda: Math.min(26, Math.min(width, height) * 0.3)
        property real forca: 16
        property real brilho: 1.0
        fragmentShader: Qt.resolvedUrl("widgets/vidro.frag.qsb")
    }
    // a cor do vidro (se escolhida): por cima, sem tapar a orla de luz por completo
    Rectangle { anchors.fill: parent; anchors.margins: 1; radius: vidro.raio - 1; color: vidro.tinta }
}
