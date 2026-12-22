import QtQuick
import CarinaeOS.Compat as C
// A tocar agora: o leitor que está a tocar (MPRIS), com a capa e os botões
Item {
    id: mus
    property var w
    property var cartao
    readonly property string textoConfigurar: p ? "Abrir o leitor" : ""
    function configurar() { if (p) p.Raise(); }
    readonly property var p: w.leitor
    readonly property bool tocando: p !== null && p.playbackStatus === w.aTocar
    Rectangle {
        id: moldura
        width: parent.height; height: parent.height; radius: 14
        color: Qt.rgba(1, 1, 1, 0.10)
        clip: true
        Image {
            id: imgCapa
            anchors.fill: parent
            source: mus.p && mus.p.artUrl ? mus.p.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(200, 200)
            asynchronous: true
            visible: status === Image.Ready
        }
        C.Icon { visible: !imgCapa.visible; anchors.centerIn: parent; width: 44; height: 44; source: "audio-x-generic"; fallback: "multimedia-player" }
    }
    Column {
        anchors.left: moldura.right; anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Texto { width: parent.width; text: mus.p ? (mus.p.track || mus.p.identity || "A tocar") : "Nada a tocar"; font.pixelSize: 16; font.weight: Font.DemiBold }
        Texto { width: parent.width; text: mus.p ? (mus.p.artist || mus.p.identity || "") : "Ponha música a tocar e aparece aqui"; font.pixelSize: 13; opacity: 0.8 }
        Item { width: 1; height: 6 }
        Row {
            visible: mus.p !== null
            spacing: 10
            Botao { icone: "media-skip-backward"; enabled: mus.p && mus.p.canGoPrevious; onClicado: mus.p.Previous() }
            Botao { icone: mus.tocando ? "media-playback-pause" : "media-playback-start"; grande: true; onClicado: mus.p.PlayPause() }
            Botao { icone: "media-skip-forward"; enabled: mus.p && mus.p.canGoNext; onClicado: mus.p.Next() }
        }
        // o volume do leitor (a roda do rato em cima do widget também serve)
        Item {
            visible: mus.p !== null
            width: parent.width; height: 22
            C.Icon { id: icVol; width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter; color: "white"
                     source: mus.volume <= 0 ? "audio-volume-muted" : mus.volume < 0.5 ? "audio-volume-low" : "audio-volume-high" }
            Item {
                id: trilho
                anchors.left: icVol.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 8
                height: parent.height
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 2.5
                    color: Qt.rgba(1, 1, 1, 0.18)
                    Rectangle { width: parent.width * mus.volume; height: parent.height; radius: 2.5; color: "white" }
                }
                Rectangle { x: trilho.width * mus.volume - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: "white" }
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    onPressed: (m) => mus.porVolume(m.x / width)
                    onPositionChanged: (m) => { if (pressed) mus.porVolume(m.x / width); }
                }
            }
        }
    }
    readonly property real volume: p ? Math.max(0, Math.min(1, p.volume)) : 0
    function porVolume(v) { if (p) p.volume = Math.max(0, Math.min(1, v)); }
    WheelHandler { onWheel: (e) => mus.porVolume(mus.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05)) }
}
