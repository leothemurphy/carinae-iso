import QtQuick
import CarinaeOS.Base
import CarinaeOS.Compat as C
// Som: o volume da saída de som (PipeWire: wpctl; ou PulseAudio: pactl), silenciar; a roda do rato também serve
Item {
    id: som
    property var w
    property var cartao
    property real volume: 0
    property bool mudo: false
    property bool pronto: false
    readonly property string ler_: "if command -v wpctl >/dev/null; then wpctl get-volume @DEFAULT_AUDIO_SINK@; "
        + "else v=$(pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -1 | tr -d %); "
        + "m=$(pactl get-sink-mute @DEFAULT_SINK@ | grep -c yes); awk -v v=\"$v\" -v m=\"$m\" 'BEGIN { printf \"Volume: %.2f%s\\n\", v / 100, (m == 1 ? \" [MUTED]\" : \"\") }'; fi"
    function ler() {
        Sistema.correr(ler_, function (s) {
            const m = (s || "").match(/Volume:\s*([\d.]+)/);
            if (m) { som.volume = Number(m[1]); som.mudo = /MUTED/.test(s); som.pronto = true; }
        });
    }
    function por(v) {
        v = Math.max(0, Math.min(1.0, v));
        volume = v;
        const pct = Math.round(v * 100);
        Sistema.correr("if command -v wpctl >/dev/null; then wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (pct / 100).toFixed(2)
                       + "; else pactl set-sink-volume @DEFAULT_SINK@ " + pct + "%; fi", function () {});
    }
    function silenciar() {
        mudo = !mudo;
        Sistema.correr("if command -v wpctl >/dev/null; then wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; "
                       + "else pactl set-sink-mute @DEFAULT_SINK@ toggle; fi", function () { som.ler(); });
    }
    Component.onCompleted: ler()
    Timer { interval: 5000; running: som.w.visible && !arrasto.pressed; repeat: true; onTriggered: som.ler() }
    Row {
        id: cima
        width: parent.width
        spacing: 10
        Botao {
            icone: som.mudo || som.volume === 0 ? "audio-volume-muted" : som.volume < 0.34 ? "audio-volume-low"
                 : som.volume < 0.67 ? "audio-volume-medium" : "audio-volume-high"
            grande: true; ligado: som.mudo
            onClicado: som.silenciar()
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Texto { text: "Som"; font.pixelSize: 12; opacity: 0.7 }
            Texto { text: !som.pronto ? "…" : som.mudo ? "Silenciado" : Math.round(som.volume * 100) + "%"; font.pixelSize: 18; font.weight: Font.DemiBold }
        }
    }
    Item {
        id: trilho
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 24
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 8; radius: 4
            color: Qt.rgba(1, 1, 1, 0.15)
            Rectangle { width: parent.width * som.volume; height: parent.height; radius: 4; color: som.mudo ? Qt.rgba(1, 1, 1, 0.4) : "#9f86ff" }
        }
        Rectangle {
            x: trilho.width * som.volume - width / 2; anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18; radius: 9; color: "white"
        }
        MouseArea {
            id: arrasto
            anchors.fill: parent
            preventStealing: true
            onPressed: (m) => som.por(m.x / width)
            onPositionChanged: (m) => { if (pressed) som.por(m.x / width); }
        }
    }
    WheelHandler { onWheel: (e) => som.por(som.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05)) }
}
