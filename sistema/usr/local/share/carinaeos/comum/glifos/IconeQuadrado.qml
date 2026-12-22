// CarinaeOS — ícone num quadrado de cor (o símbolo em branco), como nas Configurações e no menu da área de
// trabalho. "nome": um dos nossos símbolos (glifos.js) ou um nome de ícone do tema que já tenha par.
import QtQuick
import "glifos.js" as G

Rectangle {
    id: q
    property string nome: ""
    property string corForcada: ""
    property int lado: 22
    readonly property bool tem: G.nome(nome) !== ""
    width: lado; height: lado
    radius: Math.round(lado * 0.3)
    color: corForcada !== "" ? corForcada : G.cor(nome)
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(q.color, 1.18) }
        GradientStop { position: 1; color: q.color }
    }
    Image {
        anchors.centerIn: parent
        width: Math.round(q.lado * 0.62); height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: G.svg(q.nome, "#ffffff", q.lado < 26 ? 2.2 : 2)
        smooth: true
    }
}
