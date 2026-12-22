import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
// Pastas: atalhos para as pastas de sempre, abrem no Documentos
Item {
    id: pas
    property var w
    property var cartao
    readonly property real altura: grelha.implicitHeight
    property var pastas: []
    Component.onCompleted: Sistema.correr(
        "for t in DESKTOP DOCUMENTS DOWNLOAD PICTURES MUSIC VIDEOS; do echo \"$t $(xdg-user-dir $t 2>/dev/null)\"; done",
        function (s) {
            const nomes = { DESKTOP: ["Área de trabalho", "user-desktop"], DOCUMENTS: ["Documentos", "folder-documents"],
                            DOWNLOAD: ["Transferências", "folder-download"], PICTURES: ["Imagens", "folder-pictures"],
                            MUSIC: ["Música", "folder-music"], VIDEOS: ["Vídeos", "folder-videos"] };
            const l = [{ n: "Pasta pessoal", i: "user-home", c: Sistema.casa }];
            for (const linha of (s || "").split("\n")) {
                const i = linha.indexOf(" ");
                if (i < 0) continue;
                const t = linha.substring(0, i), c = linha.substring(i + 1).trim();
                if (nomes[t] && c && c !== Sistema.casa) l.push({ n: nomes[t][0], i: nomes[t][1], c: c });
            }
            pas.pastas = l;
        })
    Grid {
        id: grelha
        columns: Math.max(2, Math.floor(pas.width / 80))
        width: parent.width
        rowSpacing: 4
        Repeater {
            model: pas.pastas
            delegate: Rectangle {
                required property var modelData
                width: grelha.width / grelha.columns; height: 78; radius: 14
                color: rp.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                C.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: 40; height: 40; source: modelData.i; fallback: "folder" }
                Texto { anchors.horizontalCenter: parent.horizontalCenter; y: 50; width: parent.width - 4; horizontalAlignment: Text.AlignHCenter
                        text: modelData.n; font.pixelSize: 11 }
                MouseArea { id: rp; anchors.fill: parent; hoverEnabled: true; onClicked: Sistema.executar("carinaeos-arquivos " + pas.w.aspas(modelData.c)) }
            }
        }
    }
}
