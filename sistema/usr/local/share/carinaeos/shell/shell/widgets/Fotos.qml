import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
// Fotos: as imagens de uma pasta (a "Imagens", ou outra escolhida no próprio widget), a trocar com o
// tempo escolhido, misturadas ou pela ordem. Um clique passa à seguinte; duplo clique abre a foto.
Item {
    id: fot
    property var w
    property var cartao
    readonly property string textoConfigurar: "Escolher a pasta…"
    function configurar() { cartao.editando = true; }
    readonly property string pasta: cartao.dados.pasta || ""
    readonly property int segundos: cartao.dados.segundos || 30
    readonly property bool misturar: cartao.dados.ordem !== "nome"
    readonly property bool inteira: cartao.dados.encher === false
    readonly property real altura: cartao.editando ? 380 : 0
    property string pastaReal: ""
    property var lista: []
    property int atual: 0
    function procurar() {
        const p = pasta ? w.aspas(pasta) : "\"$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Imagens)\"";
        Sistema.correr("d=" + p + "; echo \"$d\"; find \"$d\" -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) "
                       + "-not -path '*/.*' 2>/dev/null | head -800", function (s) {
            const l = (s || "").split("\n").filter(x => x);
            fot.pastaReal = l.shift() || "";
            // misturadas (para não ver sempre as mesmas primeiro) ou pela ordem do nome
            if (fot.misturar) for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [l[i], l[j]] = [l[j], l[i]]; }
            else l.sort();
            fot.lista = l; fot.atual = 0;
        });
    }
    onPastaChanged: procurar()
    onMisturarChanged: procurar()
    Component.onCompleted: procurar()
    Timer { interval: fot.segundos * 1000; running: fot.w.visible && fot.lista.length > 1 && !fot.cartao.editando; repeat: true; onTriggered: fot.seguinte() }
    Timer { interval: 600000; running: fot.w.visible; repeat: true; onTriggered: fot.procurar() }
    function seguinte() { if (lista.length) atual = (atual + 1) % lista.length; }
    readonly property string foto: lista.length ? "file://" + lista[atual] : ""
    // duas imagens que se cruzam suavemente: a nova carrega na que está escondida e depois troca
    property bool emA: true
    onFotoChanged: { if (emA) b.source = foto; else a.source = foto; emA = !emA; }
    Rectangle {
        anchors.fill: parent; anchors.margins: -8
        radius: 16; color: Qt.rgba(0, 0, 0, 0.18); clip: true
        Image { id: a; anchors.fill: parent; fillMode: fot.inteira ? Image.PreserveAspectFit : Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(900, 900)
                opacity: fot.emA && status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 900 } } }
        Image { id: b; anchors.fill: parent; fillMode: fot.inteira ? Image.PreserveAspectFit : Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(900, 900)
                opacity: !fot.emA && status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 900 } } }
        Texto {
            visible: fot.lista.length === 0 && !fot.cartao.editando
            anchors.centerIn: parent; width: parent.width - 30
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
            text: "Não há fotos em\n" + (fot.pastaReal || "Imagens"); font.pixelSize: 13; opacity: 0.8
        }
        MouseArea {
            anchors.fill: parent
            enabled: !fot.cartao.editando
            onClicked: fot.seguinte()
            onDoubleClicked: if (fot.lista.length) Sistema.executar("xdg-open " + fot.w.aspas(fot.lista[fot.atual]))
        }
    }
    // ---- escolher a pasta, o tempo e a ordem ----
    property string aVer: ""             // a pasta que se está a ver no escolher
    property var subpastas: []
    function ver(d) {
        aVer = d;
        Sistema.correr("find " + w.aspas(d) + " -mindepth 1 -maxdepth 1 -type d -not -name '.*' 2>/dev/null | sort | head -200; "
                       + "echo \"#$(find " + w.aspas(d) + " -maxdepth 3 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | wc -l)\"",
                       function (s) {
            const l = (s || "").split("\n").filter(x => x);
            const n = l.length && l[l.length - 1].startsWith("#") ? l.pop().substring(1) : "0";
            fot.subpastas = l;
            fot.quantas = Number(n);
        });
    }
    property int quantas: 0
    Rectangle {
        visible: fot.cartao.editando
        onVisibleChanged: if (visible) fot.ver(fot.pasta || fot.pastaReal || Sistema.casa)
        anchors.fill: parent; anchors.margins: -8
        radius: 16; color: Qt.rgba(0.07, 0.06, 0.11, 0.88)
        Column {
            id: colConf
            anchors.fill: parent; anchors.margins: 12
            spacing: 6
            Texto { text: "Pasta das fotos"; font.pixelSize: 13; font.weight: Font.DemiBold }
            // onde se está: subir, o caminho, quantas fotos tem
            Row {
                width: parent.width; spacing: 6
                Botao { icone: "go-up"; enabled: fot.aVer !== "/" && fot.aVer !== ""; onClicado: fot.ver(fot.aVer.replace(/\/[^\/]*\/?$/, "") || "/") }
                Column {
                    width: parent.width - 38
                    anchors.verticalCenter: parent.verticalCenter
                    Texto { width: parent.width; text: fot.aVer.replace(Sistema.casa, "~"); font.pixelSize: 12; elide: Text.ElideMiddle }
                    Texto { text: fot.quantas === 1 ? "1 foto" : fot.quantas + " fotos"; font.pixelSize: 10; opacity: 0.6 }
                }
            }
            // atalhos
            Flow {
                width: parent.width; spacing: 5
                Repeater {
                    model: [{ t: "Pessoal", c: Sistema.casa }, { t: "Imagens", c: Sistema.casa + "/Imagens" },
                            { t: "Área de trabalho", c: Sistema.casa + "/Área de trabalho" }, { t: "Transferências", c: Sistema.casa + "/Transferências" }]
                    delegate: Botao { required property var modelData; texto: modelData.t; height: 24; onClicado: fot.ver(modelData.c) }
                }
            }
            // as pastas lá dentro
            ListView {
                width: parent.width
                height: Math.max(40, parent.height - y - 96)
                clip: true; spacing: 1
                boundsBehavior: Flickable.StopAtBounds
                model: fot.subpastas
                delegate: Rectangle {
                    required property string modelData
                    width: ListView.view.width; height: 26; radius: 7
                    color: rpasta.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                    C.Icon { id: icp; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; source: "folder" }
                    Texto { anchors.left: icp.right; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34
                            text: modelData.substring(modelData.lastIndexOf("/") + 1); font.pixelSize: 12 }
                    MouseArea { id: rpasta; anchors.fill: parent; hoverEnabled: true; onClicked: fot.ver(modelData) }
                }
                Texto { anchors.centerIn: parent; visible: !fot.subpastas.length; text: "(sem pastas aqui dentro)"; font.pixelSize: 11; opacity: 0.5 }
            }
            // de quanto em quanto tempo, e a ordem
            Flow {
                width: parent.width; spacing: 5
                Texto { text: "Trocar a cada"; font.pixelSize: 11; opacity: 0.7; height: 24; verticalAlignment: Text.AlignVCenter }
                Repeater {
                    model: [{ t: "10 s", s: 10 }, { t: "30 s", s: 30 }, { t: "1 min", s: 60 }, { t: "5 min", s: 300 }, { t: "15 min", s: 900 }, { t: "1 h", s: 3600 }]
                    delegate: Botao { required property var modelData; texto: modelData.t; height: 24; ligado: fot.segundos === modelData.s
                                      onClicado: fot.w.mudar(fot.cartao.dados.id, { segundos: modelData.s }) }
                }
            }
            Flow {
                width: parent.width; spacing: 5
                Botao { texto: "Misturadas"; height: 24; ligado: fot.misturar; onClicado: fot.w.mudar(fot.cartao.dados.id, { ordem: null }) }
                Botao { texto: "Pelo nome"; height: 24; ligado: !fot.misturar; onClicado: fot.w.mudar(fot.cartao.dados.id, { ordem: "nome" }) }
                Botao { texto: "Encher"; height: 24; ligado: !fot.inteira; onClicado: fot.w.mudar(fot.cartao.dados.id, { encher: null }) }
                Botao { texto: "Foto inteira"; height: 24; ligado: fot.inteira; onClicado: fot.w.mudar(fot.cartao.dados.id, { encher: false }) }
            }
            Row {
                anchors.right: parent.right; spacing: 6
                Botao { texto: "Cancelar"; height: 28; onClicado: fot.cartao.editando = false }
                Botao { texto: "Usar esta pasta"; height: 28; ligado: true
                        onClicado: { fot.w.mudar(fot.cartao.dados.id, { pasta: fot.aVer }); fot.cartao.editando = false; } }
            }
        }
    }
}
