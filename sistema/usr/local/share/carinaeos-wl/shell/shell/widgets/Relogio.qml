import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
// Relógio e tempo: as horas, a data e o tempo lá fora (Open-Meteo, sem conta nem chave; de 30 em 30 min,
// guardado em widgets.json para aparecer logo). A cidade escolhe-se no próprio widget.
Item {
    id: rel
    property var w
    property var cartao
    readonly property string textoConfigurar: "Mudar a cidade do tempo…"
    function configurar() { cartao.editando = true; }
    property date agora: new Date()
    readonly property var tempo: w.conf.tempo || null
    readonly property var cidade: w.conf.cidade || null
    Timer { interval: 1000; running: true; repeat: true; onTriggered: rel.agora = new Date() }
    Timer { interval: 30 * 60000; running: true; repeat: true; onTriggered: rel.atualizar(false) }
    Component.onCompleted: atualizar(false)

    function texto(c) {
        if (c === 0) return "Céu limpo";
        if (c <= 2) return "Pouco nublado";
        if (c === 3) return "Nublado";
        if (c === 45 || c === 48) return "Nevoeiro";
        if (c >= 51 && c <= 57) return "Chuviscos";
        if (c >= 61 && c <= 67) return "Chuva";
        if (c >= 71 && c <= 77) return "Neve";
        if (c >= 80 && c <= 82) return "Aguaceiros";
        if (c === 85 || c === 86) return "Aguaceiros de neve";
        if (c >= 95) return "Trovoada";
        return "";
    }
    function icone(c, dia) {
        if (c === 0) return dia ? "weather-clear" : "weather-clear-night";
        if (c <= 2) return dia ? "weather-few-clouds" : "weather-few-clouds-night";
        if (c === 3) return "weather-overcast";
        if (c === 45 || c === 48) return "weather-fog";
        if ((c >= 51 && c <= 57) || (c >= 80 && c <= 82)) return "weather-showers-scattered";
        if (c >= 61 && c <= 67) return "weather-showers";
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather-snow";
        if (c >= 95) return "weather-storm";
        return "weather-few-clouds";
    }
    function atualizar(forcar) {
        const cd = cidade;
        if (!cd) return;
        if (!forcar && tempo && tempo.lat === cd.lat && tempo.lon === cd.lon && Date.now() - (tempo.quando || 0) < 25 * 60000) return;
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + cd.lat + "&longitude=" + cd.lon
                  + "&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min&forecast_days=1&timezone=auto";
        Sistema.correr("curl -fsS --max-time 7 " + w.aspas(url), function (saida, codigo) {
            if (codigo !== 0) return;
            try {
                const j = JSON.parse(saida);
                const t = { quando: Date.now(), lat: cd.lat, lon: cd.lon,
                            temp: Math.round(j.current.temperature_2m), cod: j.current.weather_code, dia: j.current.is_day === 1,
                            max: Math.round(j.daily.temperature_2m_max[0]), min: Math.round(j.daily.temperature_2m_min[0]) };
                w.mudarGeral({ tempo: t });
            } catch (e) {}
        });
    }
    function procurar(nome) {
        aviso.text = "A procurar…";
        const url = "https://geocoding-api.open-meteo.com/v1/search?count=1&language=pt&format=json&name=" + encodeURIComponent(nome);
        Sistema.correr("curl -fsS --max-time 7 " + w.aspas(url), function (saida, codigo) {
            let r = null;
            try {
                const j = JSON.parse(saida);
                if (j.results && j.results.length) {
                    const x = j.results[0];
                    r = { nome: x.name, pais: x.country || "", lat: Math.round(x.latitude * 100) / 100, lon: Math.round(x.longitude * 100) / 100 };
                }
            } catch (e) {}
            if (r) { w.mudarGeral({ cidade: r, tempo: null }); rel.cartao.editando = false; Qt.callLater(() => rel.atualizar(true)); }
            else aviso.text = codigo !== 0 ? "Sem internet?" : "Não encontrei essa cidade";
        });
    }

    Texto {
        id: horas
        text: Qt.formatTime(rel.agora, "HH:mm")
        font.pixelSize: 56; font.weight: Font.Light
        anchors.left: parent.left; anchors.top: parent.top; anchors.topMargin: -8
    }
    Texto {
        anchors.left: parent.left; anchors.top: horas.bottom; anchors.topMargin: -4
        width: parent.width * 0.55
        text: w.dias[rel.agora.getDay()] + ", " + rel.agora.getDate() + " de " + w.meses[rel.agora.getMonth()]
        font.pixelSize: 14; opacity: 0.85
        wrapMode: Text.Wrap; maximumLineCount: 2
    }
    Column {
        visible: !rel.cartao.editando
        anchors.right: parent.right; anchors.top: parent.top
        spacing: 2
        width: parent.width * 0.42
        Row {
            anchors.right: parent.right
            spacing: 6
            visible: rel.tempo !== null && rel.cidade !== null
            C.Icon { width: 40; height: 40; source: rel.tempo ? rel.icone(rel.tempo.cod, rel.tempo.dia) : ""; fallback: "weather-few-clouds" }
            Texto { text: rel.tempo ? rel.tempo.temp + "°" : ""; font.pixelSize: 34; font.weight: Font.Light }
        }
        Texto {
            visible: rel.tempo !== null && rel.cidade !== null
            width: parent.width; horizontalAlignment: Text.AlignRight
            text: rel.tempo ? rel.texto(rel.tempo.cod) : ""
            font.pixelSize: 13; opacity: 0.9
        }
        Texto {
            visible: rel.tempo !== null && rel.cidade !== null
            width: parent.width; horizontalAlignment: Text.AlignRight
            text: rel.tempo ? "↑ " + rel.tempo.max + "°  ↓ " + rel.tempo.min + "°" : ""
            font.pixelSize: 12; opacity: 0.8
        }
        Texto {
            visible: rel.cidade !== null
            width: parent.width; horizontalAlignment: Text.AlignRight
            text: rel.cidade ? rel.cidade.nome : ""
            font.pixelSize: 12; opacity: 0.7
        }
        Rectangle {
            visible: rel.cidade === null
            width: parent.width; height: 58; radius: 12
            color: convite.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)
            Texto {
                anchors.fill: parent; anchors.margins: 6
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap; font.pixelSize: 12
                text: "Para ver o tempo, escolha a sua cidade"
            }
            MouseArea { id: convite; anchors.fill: parent; hoverEnabled: true; onClicked: rel.configurar() }
        }
    }
    Column {
        visible: rel.cartao.editando
        onVisibleChanged: if (visible) { campo.text = rel.cidade ? rel.cidade.nome : ""; aviso.text = ""; campo.focar(); campo.selectAll(); }
        anchors.right: parent.right; anchors.top: parent.top
        width: parent.width * 0.48
        spacing: 6
        Texto { text: "A sua cidade:"; font.pixelSize: 12; opacity: 0.85 }
        Campo {
            id: campo
            w: rel.w
            width: parent.width
            placeholderText: "ex.: Lisboa"
            Keys.onEscapePressed: rel.cartao.editando = false
            onAccepted: text.trim() ? rel.procurar(text.trim()) : (rel.cartao.editando = false)
        }
        Texto { id: aviso; font.pixelSize: 11; opacity: 0.85; width: parent.width; text: "" }
    }
}
