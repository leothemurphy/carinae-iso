import QtQuick
// Contagem: quantos dias faltam para uma data (o Natal, umas férias, um aniversário…)
Item {
    id: con
    property var w
    property var cartao
    readonly property string textoConfigurar: "Escolher a data…"
    function configurar() { cartao.editando = true; }
    readonly property var d: cartao.dados
    property date hoje: new Date()
    Timer { interval: 600000; running: true; repeat: true; onTriggered: con.hoje = new Date() }
    readonly property string titulo: d.titulo || "Natal"
    readonly property var alvo: {
        if (d.data) { const p = d.data.split("-").map(Number); return new Date(p[0], p[1] - 1, p[2]); }
        let n = new Date(hoje.getFullYear(), 11, 25);
        if (n < new Date(hoje.getFullYear(), hoje.getMonth(), hoje.getDate())) n = new Date(hoje.getFullYear() + 1, 11, 25);
        return n;
    }
    readonly property int dias: Math.round((alvo - new Date(hoje.getFullYear(), hoje.getMonth(), hoje.getDate())) / 86400000)
    Column {
        visible: !con.cartao.editando
        anchors.centerIn: parent
        spacing: 2
        Texto { anchors.horizontalCenter: parent.horizontalCenter; text: con.dias > 0 ? "Faltam" : con.dias === 0 ? "É hoje!" : "Foi há"; font.pixelSize: 13; opacity: 0.8 }
        Texto { anchors.horizontalCenter: parent.horizontalCenter; visible: con.dias !== 0; text: Math.abs(con.dias) + (Math.abs(con.dias) === 1 ? " dia" : " dias"); font.pixelSize: 38; font.weight: Font.DemiBold }
        Texto { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, con.width); text: (con.dias > 0 ? "para " : "") + con.titulo; font.pixelSize: 15 }
        Texto {
            anchors.horizontalCenter: parent.horizontalCenter
            text: con.alvo.getDate() + " de " + con.w.meses[con.alvo.getMonth()] + " de " + con.alvo.getFullYear()
            font.pixelSize: 11; opacity: 0.6
        }
    }
    Column {
        visible: con.cartao.editando
        onVisibleChanged: if (visible) {
            nome.text = con.titulo;
            dia.text = con.alvo.getDate(); mes.text = con.alvo.getMonth() + 1; ano.text = con.alvo.getFullYear();
            nome.focar(); nome.selectAll();
        }
        width: parent.width
        spacing: 6
        Texto { text: "O que é:"; font.pixelSize: 12; opacity: 0.85 }
        Campo { id: nome; w: con.w; width: parent.width; placeholderText: "ex.: Férias"; onAccepted: dia.focar() }
        Texto { text: "Quando (dia / mês / ano):"; font.pixelSize: 12; opacity: 0.85 }
        Row {
            spacing: 6
            Campo { id: dia; w: con.w; width: 46; inputMethodHints: Qt.ImhDigitsOnly; onAccepted: mes.focar() }
            Campo { id: mes; w: con.w; width: 46; inputMethodHints: Qt.ImhDigitsOnly; onAccepted: ano.focar() }
            Campo { id: ano; w: con.w; width: 66; inputMethodHints: Qt.ImhDigitsOnly; onAccepted: ok.clicado() }
            Botao {
                id: ok; texto: "OK"; ligado: true
                onClicado: {
                    const a = Number(ano.text), m = Number(mes.text), dd = Number(dia.text);
                    if (a > 1900 && m >= 1 && m <= 12 && dd >= 1 && dd <= 31)
                        con.w.mudar(con.d.id, { titulo: nome.text.trim() || "O dia", data: a + "-" + m + "-" + dd });
                    con.cartao.editando = false;
                }
            }
        }
    }
}
