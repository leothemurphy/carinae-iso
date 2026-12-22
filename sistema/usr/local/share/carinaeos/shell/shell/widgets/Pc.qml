import QtQuick
import CarinaeOS.Base
// Estado do PC: processador, memória, disco e temperatura (do /proc e do /sys; o disco de minuto a minuto)
Item {
    id: pc
    property var w
    property var cartao
    readonly property real altura: coluna.implicitHeight
    property var antes: null
    property real cpu: 0
    property real ram: 0
    property string ramTexto: ""
    property real disco: 0
    property string discoTexto: ""
    property string sensor: ""
    property real temp: -1
    property string ligado: ""
    function ler() {
        const st = (Sistema.lerTexto("/proc/stat") || "").split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        if (st.length >= 4) {
            const ocioso = st[3] + (st[4] || 0);
            const total = st.reduce((a, b) => a + b, 0);
            if (antes) {
                const dt = total - antes.total;
                if (dt > 0) cpu = Math.max(0, Math.min(1, 1 - (ocioso - antes.ocioso) / dt));
            }
            antes = { total: total, ocioso: ocioso };
        }
        const mi = {};
        for (const l of (Sistema.lerTexto("/proc/meminfo") || "").split("\n")) {
            const m = l.match(/^(\w+):\s+(\d+)/);
            if (m) mi[m[1]] = Number(m[2]);
        }
        if (mi.MemTotal) {
            const usado = mi.MemTotal - (mi.MemAvailable || mi.MemFree || 0);
            ram = usado / mi.MemTotal;
            ramTexto = (usado / 1048576).toFixed(1) + " de " + (mi.MemTotal / 1048576).toFixed(1) + " GB";
        }
        if (sensor) {
            const t = Number((Sistema.lerTexto(sensor) || "").trim());
            temp = t > 0 ? t / 1000 : -1;
        }
        const up = Number((Sistema.lerTexto("/proc/uptime") || "0").split(" ")[0]);
        const h = Math.floor(up / 3600), mn = Math.floor((up % 3600) / 60);
        ligado = h > 0 ? "Ligado há " + h + " h " + mn + " min" : "Ligado há " + mn + " min";
    }
    function lerDisco() {
        Sistema.correr("df -Pk / | tail -1", function (s) {
            const c = (s || "").trim().split(/\s+/);
            if (c.length >= 5) {
                const total = Number(c[1]), usado = Number(c[2]);
                if (total > 0) { disco = usado / total; discoTexto = "livres " + ((total - usado) / 1048576).toFixed(0) + " GB"; }
            }
        });
    }
    Component.onCompleted: {
        Sistema.correr("for d in /sys/class/hwmon/hwmon*; do n=$(cat $d/name 2>/dev/null); case $n in coretemp|k10temp|zenpower|cpu_thermal|soc_thermal|acpitz) [ -r $d/temp1_input ] && { echo $d/temp1_input; exit 0; };; esac; done; "
                       + "for z in /sys/class/thermal/thermal_zone*; do t=$(cat $z/type 2>/dev/null); case $t in x86_pkg_temp|cpu*|acpitz) echo $z/temp; exit 0;; esac; done",
                       function (s) { pc.sensor = (s || "").trim().split("\n")[0] || ""; pc.ler(); });
        ler(); lerDisco();
    }
    Timer { interval: 3000; running: pc.w.visible; repeat: true; onTriggered: pc.ler() }
    Timer { interval: 60000; running: pc.w.visible; repeat: true; onTriggered: pc.lerDisco() }
    Column {
        id: coluna
        width: parent.width
        spacing: 9
        Texto { text: pc.ligado || "Estado do PC"; font.pixelSize: 12; opacity: 0.75 }
        Barra { nome: "Processador"; valor: pc.cpu; texto: Math.round(pc.cpu * 100) + "%" }
        Barra { nome: "Memória"; valor: pc.ram; texto: pc.ramTexto }
        Barra { nome: "Disco"; valor: pc.disco; texto: pc.discoTexto }
        Barra { visible: pc.temp > 0; nome: "Temperatura"; valor: Math.min(1, pc.temp / 100); texto: Math.round(pc.temp) + " °C"; quente: pc.temp >= 80 }
    }
}
