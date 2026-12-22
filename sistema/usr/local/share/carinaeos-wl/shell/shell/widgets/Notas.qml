import QtQuick
import QtQuick.Controls.Basic as QQC2
import CarinaeOS.Base
// Notas rápidas: gravam-se sozinhas em ~/.config/carinaeos/widgets/notas-ID.txt
Item {
    id: nota
    property var w
    property var cartao
    readonly property string ficheiro: w.pastaNotas + "/notas-" + cartao.dados.id + ".txt"
    property bool carregando: false
    Component.onCompleted: { carregando = true; area.text = Sistema.lerTexto(ficheiro) || ""; carregando = false; }
    readonly property bool existe: (w.conf.lista || []).some(x => x.id === cartao.dados.id)
    Texto { id: titulo; text: "Notas"; font.pixelSize: 13; font.weight: Font.DemiBold; opacity: 0.85 }
    QQC2.ScrollView {
        anchors.top: titulo.bottom; anchors.topMargin: 6
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        QQC2.TextArea {
            id: area
            wrapMode: TextEdit.Wrap
            color: "white"
            font.pixelSize: 14
            placeholderText: "Escreva aqui…"
            placeholderTextColor: Qt.rgba(1, 1, 1, 0.45)
            selectByMouse: true
            selectionColor: "#7c4dff"
            background: null
            padding: 0
            onPressed: { Sistema.focarTeclado(nota.w.fundo); forceActiveFocus(); }
            onActiveFocusChanged: nota.cartao.editando = activeFocus
            onTextChanged: if (!nota.carregando) guardar.restart()
            Keys.onEscapePressed: focus = false
        }
    }
    Timer {
        id: guardar
        interval: 700
        // (uma nota que acabou de ser removida já não se grava)
        onTriggered: if (nota.existe && (Sistema.lerTexto(nota.ficheiro) || "") !== area.text) Sistema.gravarTexto(nota.ficheiro, area.text)
    }
    // enquanto se escreve, a barra de cima serve para largar o texto (e depois arrastar a nota)
    MouseArea {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.topMargin: -16; anchors.leftMargin: -16; anchors.rightMargin: -16
        height: 34
        visible: nota.cartao.editando
        onPressed: area.focus = false
    }
}
