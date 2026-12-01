// CarinaeOS Launchpad — ambientes em páginas, com os apps de cada um.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Window {
    id: janela
    width: 1180
    height: 760
    visible: true
    color: Tema.c("#1d1726")
    title: "CarinaeOS Launchpad"

    property int colunas: 3
    property int linhas: 2
    property int porPagina: colunas * linhas
    property int pagina: 0
    property string ambienteAberto: ""

    readonly property var lista: modelo.ambientes
    readonly property int paginas: Math.max(1, Math.ceil(lista.length / porPagina))
    readonly property var appsAbertos: ambienteAberto !== "" ? modelo.appsDe(ambienteAberto) : []

    function escolher(i) {
        const p = Math.max(0, Math.min(janela.paginas - 1, i));
        janela.pagina = p;
        encaixe.to = p * paginas.width;
        encaixe.restart();
    }

    // ---- cabeçalho ----
    RowLayout {
        id: cabecalho
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 32
        visible: janela.ambienteAberto === ""
        Text { text: "Ambientes"; color: Tema.c("#f6f2ff"); font.pixelSize: 26; font.weight: Font.DemiBold; Layout.fillWidth: true }
        Text { text: "Esc"; color: Tema.c("#8f86a6"); font.pixelSize: 12 }
    }

    // ---- ambiente aberto ----
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 32
        spacing: 14
        visible: janela.ambienteAberto !== ""

        RowLayout {
            Layout.fillWidth: true
            Button { text: "← Voltar"; onClicked: janela.ambienteAberto = "" }
            Text {
                Layout.fillWidth: true
                text: janela.ambienteAberto
                color: Tema.c("#f6f2ff"); font.pixelSize: 22; font.weight: Font.DemiBold
            }
        }
        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            cellWidth: 150; cellHeight: 140
            clip: true
            model: janela.appsAbertos
            delegate: Rectangle {
                required property var modelData
                width: 140; height: 130; radius: 16
                color: rato.containsMouse ? Tema.c("#2f2640") : "transparent"
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: modelData.nome.substring(0, 2).toUpperCase(); color: Tema.c("#c9bfe0"); font.pixelSize: 26; anchors.horizontalCenter: parent.horizontalCenter }
                    Text {
                        text: modelData.nome; color: Tema.c("#f6f2ff"); font.pixelSize: 12
                        width: 124; horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight; anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
                MouseArea { id: rato; anchors.fill: parent; hoverEnabled: true; onClicked: modelo.abrir(modelData.ficheiro) }
            }
        }
    }

    // ---- páginas de ambientes ----
    Flickable {
        id: paginas
        visible: janela.ambienteAberto === ""
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: cabecalho.bottom; anchors.bottom: bolinhas.top
        anchors.leftMargin: 32; anchors.rightMargin: 32
        anchors.topMargin: 12; anchors.bottomMargin: 12
        contentWidth: width * janela.paginas
        contentHeight: height
        clip: true
        flickableDirection: Flickable.HorizontalFlick
        onMovementEnded: {
            const p = Math.max(0, Math.min(janela.paginas - 1, Math.round(contentX / width)));
            janela.pagina = p;
            encaixe.to = p * width;
            encaixe.restart();
        }
        NumberAnimation { id: encaixe; target: paginas; property: "contentX"; duration: 420; easing.type: Easing.OutQuint }

        Row {
            width: paginas.contentWidth
            height: paginas.height
            Repeater {
                model: janela.paginas
                delegate: Item {
                    required property int index
                    width: paginas.width; height: paginas.height
                    Grid {
                        anchors.fill: parent
                        columns: janela.colunas
                        columnSpacing: 16
                        rowSpacing: 16
                        Repeater {
                            model: janela.lista.slice(index * janela.porPagina, (index + 1) * janela.porPagina)
                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 16 * (janela.colunas - 1)) / janela.colunas
                                height: (parent.height - 16 * (janela.linhas - 1)) / janela.linhas
                                radius: 18
                                color: modelData.cor
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: modelData.nome; color: Tema.c("#ffffff"); font.pixelSize: 18; font.weight: Font.DemiBold; anchors.horizontalCenter: parent.horizontalCenter }
                                    Text { text: modelData.n + " aplicativos"; color: Tema.c("#f0eaff"); font.pixelSize: 12; opacity: 0.85; anchors.horizontalCenter: parent.horizontalCenter }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: janela.ambienteAberto = modelData.nome }
                            }
                        }
                    }
                }
            }
        }
    }

    Row {
        id: bolinhas
        visible: janela.ambienteAberto === ""
        anchors.bottom: parent.bottom; anchors.bottomMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        Repeater {
            model: janela.paginas
            delegate: Rectangle {
                required property int index
                width: 9; height: 9; radius: 5
                color: index === janela.pagina ? Tema.c("#f6f2ff") : Tema.rgba(1, 1, 1, 0.3)
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: janela.escolher(index) }
            }
        }
    }

    Shortcut { sequences: ["Escape"]; onActivated: { if (janela.ambienteAberto !== "") janela.ambienteAberto = ""; else janela.close() } }
}
