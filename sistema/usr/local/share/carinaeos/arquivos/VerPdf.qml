// CarinaeOS — Documentos (aspeto Carinae): ler um PDF na metade da direita (um clique no ficheiro).
// Fica num ficheiro à parte: se faltar o módulo do Qt (qml6-module-qtquick-pdf), só esta parte falha.
import QtQuick
import QtQuick.Pdf

Item {
    id: raiz
    property string ficheiro: ""
    property bool escuro: false
    readonly property int paginas: doc.status === PdfDocument.Ready ? doc.pageCount : 0
    readonly property int pagina: vista.currentPage + 1
    readonly property real escala: vista.renderScale
    function ampliar(f) { vista.renderScale = Math.max(0.2, Math.min(5, vista.renderScale * f)) }
    function ajustar() { if (doc.status === PdfDocument.Ready && width > 80) vista.scaleToWidth(width - 48, height) }

    Rectangle { anchors.fill: parent; color: raiz.escuro ? "#121018" : "#edeaf4" }
    PdfDocument {
        id: doc
        source: raiz.ficheiro ? "file://" + raiz.ficheiro.split("/").map(encodeURIComponent).join("/") : ""
        onStatusChanged: (s) => { if (s === PdfDocument.Ready) Qt.callLater(raiz.ajustar) }
    }
    PdfMultiPageView {
        id: vista
        anchors.fill: parent
        document: doc
    }
    onWidthChanged: ajustarDepois.restart()
    Timer { id: ajustarDepois; interval: 120; onTriggered: raiz.ajustar() }
    Text {
        anchors.centerIn: parent
        visible: doc.status === PdfDocument.Error
        text: "Não consegui abrir este PDF (tem senha ou está estragado)."
        color: raiz.escuro ? "#c8c2dc" : "#4a4460"; font.pixelSize: 13
    }
}
