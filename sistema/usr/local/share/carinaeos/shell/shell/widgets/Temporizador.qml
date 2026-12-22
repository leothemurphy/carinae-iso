import QtQuick
import CarinaeOS.Base
// Temporizador: escolhe-se o tempo (atalhos ou a roda do rato), começa, pausa; no fim avisa com som e
// notificação. O fim fica guardado: sobrevive a recarregar o ambiente.
Item {
    id: tmp
    property var w
    property var cartao
    readonly property var d: cartao.dados
    readonly property int escolhido: d.minutos || 5                 // minutos escolhidos
    readonly property real fim: d.fim || 0                          // a correr: hora do fim (ms)
    readonly property real parado: d.resta || 0                     // em pausa: o que faltava (ms)
    property real agora: Date.now()
    readonly property bool aCorrer: fim > 0
    readonly property real resta: aCorrer ? Math.max(0, fim - agora) : parado > 0 ? parado : escolhido * 60000
    readonly property real total: d.total || escolhido * 60000
    Timer { interval: 250; running: tmp.aCorrer; repeat: true; onTriggered: { tmp.agora = Date.now(); if (tmp.agora >= tmp.fim) tmp.acabou(); } }
    function mm(ms) { const s = Math.ceil(ms / 1000); const m = Math.floor(s / 60); return (m < 10 ? "0" : "") + m + ":" + ((s % 60) < 10 ? "0" : "") + (s % 60); }
    function comecar() {
        const r = parado > 0 ? parado : escolhido * 60000;
        agora = Date.now();
        w.mudar(d.id, { fim: Date.now() + r, resta: 0, total: parado > 0 ? total : r });
    }
    function pausar() { w.mudar(d.id, { fim: 0, resta: Math.max(0, fim - Date.now()) }); }
    function repor() { w.mudar(d.id, { fim: 0, resta: 0, total: 0 }); }
    function escolher(m) { w.mudar(d.id, { minutos: Math.max(1, Math.min(600, m)), fim: 0, resta: 0, total: 0 }); }
    function acabou() {
        repor();
        Sistema.executar("notify-send -a Temporizador -i alarm-symbolic 'Acabou o tempo' '" + escolhido + " min'; "
                         + "for s in /usr/share/sounds/freedesktop/stereo/complete.oga /usr/share/sounds/freedesktop/stereo/bell.oga; do "
                         + "[ -e $s ] && { pw-play $s 2>/dev/null || paplay $s 2>/dev/null; pw-play $s 2>/dev/null || paplay $s 2>/dev/null; break; }; done");
    }
    // o anel
    Canvas {
        id: anel
        width: 110; height: 110
        anchors.verticalCenter: parent.verticalCenter
        readonly property real fracao: tmp.total > 0 ? tmp.resta / tmp.total : 1
        onFracaoChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.lineWidth = 7; c.lineCap = "round";
            c.strokeStyle = Qt.rgba(1, 1, 1, 0.15);
            c.beginPath(); c.arc(55, 55, 48, 0, 2 * Math.PI); c.stroke();
            c.strokeStyle = "#9f86ff";
            c.beginPath(); c.arc(55, 55, 48, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.max(0.001, fracao)); c.stroke();
        }
        Texto { anchors.centerIn: parent; text: tmp.mm(tmp.resta); font.pixelSize: 24; font.weight: Font.DemiBold }
        WheelHandler { enabled: !tmp.aCorrer; onWheel: (e) => tmp.escolher(tmp.escolhido + (e.angleDelta.y > 0 ? 1 : -1)) }
    }
    Column {
        anchors.left: anel.right; anchors.leftMargin: 14; anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Flow {
            width: parent.width; spacing: 5
            visible: !tmp.aCorrer
            Repeater {
                model: [1, 5, 10, 15, 25, 45]
                delegate: Botao {
                    required property int modelData
                    texto: modelData + "m"; ligado: tmp.escolhido === modelData && tmp.parado === 0
                    height: 26
                    onClicado: tmp.escolher(modelData)
                }
            }
        }
        Row {
            spacing: 8
            Botao { texto: tmp.aCorrer ? "Pausa" : tmp.parado > 0 ? "Continuar" : "Começar"; ligado: !tmp.aCorrer
                    onClicado: tmp.aCorrer ? tmp.pausar() : tmp.comecar() }
            Botao { texto: "Repor"; visible: tmp.aCorrer || tmp.parado > 0; onClicado: tmp.repor() }
        }
    }
}
