// CarinaeOS — Documentos (aspeto Carinae): ver um vídeo (ou ouvir uma música) na metade da direita.
// Começa a tocar logo com um clique no ficheiro; para quando se escolhe outro ou se fecha.
// Fica num ficheiro à parte: se faltar o módulo do Qt (qml6-module-qtmultimedia), só esta parte falha.
import QtQuick
import QtMultimedia

Item {
    id: raiz
    property string ficheiro: ""
    property bool escuro: false
    readonly property bool aTocar: mp.playbackState === MediaPlayer.PlayingState
    function tempo(ms) {
        const s = Math.max(0, Math.floor(ms / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, ss = s % 60;
        return (h ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (ss < 10 ? "0" : "") + ss;
    }

    Rectangle { anchors.fill: parent; color: "#0e0c14" }
    MediaPlayer {
        id: mp
        source: raiz.ficheiro ? "file://" + raiz.ficheiro.split("/").map(encodeURIComponent).join("/") : ""
        videoOutput: vo
        audioOutput: AudioOutput { id: som; volume: 0.8 }
        onSourceChanged: if (source.toString() !== "") play()
        onErrorOccurred: (e, txt) => console.log("[documentos] vídeo:", txt)
    }
    VideoOutput {
        id: vo
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: barra.top
        MouseArea { anchors.fill: parent; onClicked: raiz.aTocar ? mp.pause() : mp.play() }
    }
    // só som (música): um disco a girar no meio
    Rectangle {
        visible: !mp.hasVideo && mp.mediaStatus !== MediaPlayer.NoMedia
        anchors.centerIn: vo
        width: 140; height: 140; radius: 70
        color: "#2a2538"; border.width: 2; border.color: "#9b7bff"
        Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: "#9b7bff" }
        RotationAnimation on rotation { from: 0; to: 360; duration: 6000; loops: Animation.Infinite; running: raiz.aTocar }
    }
    Text {
        anchors.centerIn: vo
        visible: mp.error !== MediaPlayer.NoError
        text: "Não consegui tocar este ficheiro."
        color: "#c8c2dc"; font.pixelSize: 13
    }

    // os controlos: tocar/parar, a barra do tempo (clicar salta para lá), o tempo e o som
    Rectangle {
        id: barra
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 52
        color: "#17141f"
        Rectangle {
            id: botaoTocar
            x: 14; anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34; radius: 17
            color: "#6d4ae0"
            Canvas {
                id: simbolo
                anchors.centerIn: parent; width: 14; height: 14
                property bool aTocar: raiz.aTocar
                onATocarChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset(); c.fillStyle = "#ffffff";
                    if (aTocar) { c.fillRect(1, 0, 4, 14); c.fillRect(9, 0, 4, 14); }
                    else { c.beginPath(); c.moveTo(2, 0); c.lineTo(14, 7); c.lineTo(2, 14); c.closePath(); c.fill(); }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: raiz.aTocar ? mp.pause() : mp.play() }
        }
        Text {
            id: tAgora
            anchors.left: botaoTocar.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
            text: raiz.tempo(mp.position); color: "#ece8f7"; font.pixelSize: 12
        }
        Item {
            id: trilho
            anchors.left: tAgora.right; anchors.leftMargin: 12; anchors.right: tTotal.left; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 24
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 5; radius: 3; color: "#3a3350" }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 5; radius: 3; color: "#9b7bff"
                        width: mp.duration > 0 ? parent.width * mp.position / mp.duration : 0 }
            MouseArea {
                anchors.fill: parent
                onPressed: (m) => { if (mp.duration > 0) mp.position = Math.round(mp.duration * Math.max(0, Math.min(1, m.x / width))) }
                onPositionChanged: (m) => { if (pressed && mp.duration > 0) mp.position = Math.round(mp.duration * Math.max(0, Math.min(1, m.x / width))) }
            }
        }
        Text {
            id: tTotal
            anchors.right: botaoSom.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
            text: raiz.tempo(mp.duration); color: "#9a93b3"; font.pixelSize: 12
        }
        Rectangle {
            id: botaoSom
            anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34; radius: 8
            color: rSom.containsMouse ? "#2a2538" : "transparent"
            Text { anchors.centerIn: parent; text: som.muted ? "sem som" : "som"; color: som.muted ? "#9a93b3" : "#ece8f7"; font.pixelSize: 10 }
            MouseArea { id: rSom; anchors.fill: parent; hoverEnabled: true; onClicked: som.muted = !som.muted }
        }
    }
    Component.onDestruction: mp.stop()
}
