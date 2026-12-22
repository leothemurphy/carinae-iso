import QtQuick
import CarinaeOS.Base
// Rede: velocidade a descer e a subir (do /proc/net/dev de 2 em 2 s), o gráfico do último minuto e o IP
Item {
    id: rede
    property var w
    property var cartao
    property var antes: null
    property real desce: 0
    property real sobe: 0
    property var historia: []
    property string ip: ""
    property string ligacao: ""
    function bonito(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s";
        if (b >= 1024) return Math.round(b / 1024) + " KB/s";
        return Math.round(b) + " B/s";
    }
    function ler() {
        let rx = 0, tx = 0;
        for (const l of (Sistema.lerTexto("/proc/net/dev") || "").split("\n")) {
            const m = l.match(/^\s*([^:\s]+):\s*(\d+)(?:\s+\d+){7}\s+(\d+)/);
            if (!m || m[1] === "lo" || /^(docker|veth|br-|virbr|tun|tailscale)/.test(m[1])) continue;
            rx += Number(m[2]); tx += Number(m[3]);
        }
        const agora = Date.now();
        if (antes) {
            const s = (agora - antes.t) / 1000;
            if (s > 0) { desce = Math.max(0, (rx - antes.rx) / s); sobe = Math.max(0, (tx - antes.tx) / s); }
            historia = historia.concat([desce]).slice(-30);
        }
        antes = { rx: rx, tx: tx, t: agora };
    }
    function lerIp() {
        Sistema.correr("ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* dev \\([^ ]*\\).* src \\([^ ]*\\).*/\\1 \\2/p'", function (s) {
            const c = (s || "").trim().split(/\s+/);
            rede.ligacao = c.length >= 2 ? (/^w/.test(c[0]) ? "Wi-Fi" : "Cabo") : "";
            rede.ip = c.length >= 2 ? c[1] : "";
        });
    }
    Component.onCompleted: { ler(); lerIp(); }
    Timer { interval: 2000; running: rede.w.visible; repeat: true; onTriggered: rede.ler() }
    Timer { interval: 60000; running: rede.w.visible; repeat: true; onTriggered: rede.lerIp() }
    readonly property real maximo: Math.max(1024, ...historia)
    Row {
        id: numeros
        spacing: 18
        Column {
            Texto { text: "↓ A descer"; font.pixelSize: 11; opacity: 0.7 }
            Texto { text: rede.bonito(rede.desce); font.pixelSize: 20; font.weight: Font.DemiBold }
        }
        Column {
            Texto { text: "↑ A subir"; font.pixelSize: 11; opacity: 0.7 }
            Texto { text: rede.bonito(rede.sobe); font.pixelSize: 20; font.weight: Font.DemiBold }
        }
    }
    Row {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: numeros.bottom; anchors.topMargin: 8
        anchors.bottom: rodape.top; anchors.bottomMargin: 6
        spacing: 2
        Repeater {
            model: 30
            delegate: Item {
                required property int index
                readonly property real v: rede.historia[rede.historia.length - 30 + index] || 0
                width: (parent.width - 29 * 2) / 30; height: parent.height
                Rectangle {
                    anchors.bottom: parent.bottom; width: parent.width; radius: 1
                    height: Math.max(2, parent.height * parent.v / rede.maximo)
                    color: "#9f86ff"; opacity: 0.8
                }
            }
        }
    }
    Texto {
        id: rodape
        anchors.bottom: parent.bottom
        width: parent.width
        text: rede.ip ? rede.ligacao + " · " + rede.ip : "Sem rede"
        font.pixelSize: 12; opacity: 0.75
    }
}
