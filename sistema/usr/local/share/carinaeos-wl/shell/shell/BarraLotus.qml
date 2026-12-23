/*
    CarinaeOS — a barra de cima no visual Lótus: clara, em pílulas.
    Esquerda: o logo (menu do sistema), a data e a hora (calendário), as áreas de trabalho.
    Centro: o monitor do PC (processador, memória, temperatura). Direita: monitores, bateria, rede e som (uma pílula), velocidade da rede e desligar.
    As janelinhas (calendário, central de ajustes, menu) são as de sempre: os mesmos componentes da barra antiga.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import CarinaeOS.Base
import CarinaeOS.Compat as C
import "../barra"
import "areas.js" as Areas

Window {
    id: barra

    readonly property var ecra: Qt.application.screens[Sistema.indicePrincipal]
    readonly property int altura: 44
    readonly property bool ligada: (Sistema.shell || {}).barraCima !== false
    onLigadaChanged: reservar.restart()

    // ---- modo claro / escuro (~/.config/carinaeos/aparencia.conf, escrito pelo carinae-tema) ---------
    property bool escuro: false
    function lerTema() {
        const t = Sistema.lerTexto(Sistema.casa + "/.config/carinaeos/aparencia.conf");
        const e = /tema\s*=\s*escuro/.test(t);
        if (e !== escuro) escuro = e;
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: barra.lerTema() }

    // ---- cores do Lótus ----------------------------------------------------------------------------
    readonly property color corTexto: escuro ? "#ecebf5" : "#2a2740"
    readonly property color corSuave: escuro ? "#a9a5bd" : "#6b6785"
    readonly property color corLilas: escuro ? "#b39bff" : "#7c4dff"
    readonly property color corLilasClaro: escuro ? "#5b45b0" : "#cbb8ff"
    readonly property color corPilula: escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.58)
    readonly property color corPilulaSobre: escuro ? Qt.rgba(1, 1, 1, 0.17) : Qt.rgba(1, 1, 1, 0.92)
    readonly property color corBordaPilula: escuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.85)
    readonly property int alturaPilula: 30

    screen: ecra
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "CarinaeOS Barra"
    x: ligada ? (ecra ? ecra.virtualX : 0) : -30000
    y: ligada ? (ecra ? ecra.virtualY : 0) : -30000
    width: ecra ? ecra.width : 800
    height: altura

    // ---- o vidro: o papel de parede muito reduzido (fica desfocado de graça) + um véu claro ---------
    readonly property string papel: {
        const s = Sistema.shell || {};
        let p = Areas.papel(Sistema, Sistema.area) || s.papel || "";
        if (p === "") p = "/usr/share/wallpapers/CarinaeOS-Lago/contents/images/1920x1080.jpg";
        return p.startsWith("/") ? "file://" + p : p;
    }
    Item {
        anchors.fill: parent
        clip: true
        Image {
            width: barra.width
            height: ecra ? ecra.height : 1080
            source: barra.papel
            sourceSize.width: 96          // de propósito: muito pequeno = desfocado e leve
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            cache: false
        }
        Rectangle { anchors.fill: parent; color: barra.escuro ? Qt.rgba(0.06, 0.055, 0.10, 0.72) : Qt.rgba(0.93, 0.93, 0.985, 0.74) }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: barra.escuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.7) }
    }

    // ---- uma pílula ---------------------------------------------------------------------------------
    component Pilula: Rectangle {
        id: pil
        property bool realce: false
        readonly property bool sobre: hh.hovered
        implicitHeight: barra.alturaPilula
        radius: 10
        color: sobre || realce ? barra.corPilulaSobre : barra.corPilula
        border.width: 1
        border.color: barra.corBordaPilula
        Behavior on color { ColorAnimation { duration: 120 } }
        HoverHandler { id: hh; cursorShape: Qt.PointingHandCursor }
    }
    component Seta: Text {
        text: "▾"
        color: barra.corTexto
        font.pixelSize: 11
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }
    // símbolos de traço, desenhados aqui (o tema de ícones tinha versões coloridas que, pintadas
    // de uma cor só, ficavam um quadrado cheio: o monitor e a rede pareciam o mesmo ícone)
    component Simbolo: Image {
        property string nome: ""
        property color cor: barra.corTexto
        width: 16; height: 16
        sourceSize: Qt.size(32, 32)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        readonly property string tinta: cor.toString().substring(0, 7)
        readonly property var desenhos: ({
            "monitor": '<rect x="3" y="4" width="18" height="12" rx="2.2"/><path d="M9 20h6M12 16v4"/>',
            "wifi": '<path d="M2.5 9.2a14 14 0 0 1 19 0M5.6 12.6a9.4 9.4 0 0 1 12.8 0M8.8 15.9a4.8 4.8 0 0 1 6.4 0"/><circle cx="12" cy="19.3" r="1.4" fill="TINTA" stroke="none"/>',
            "cabo": '<rect x="9" y="2.8" width="6" height="5.6" rx="1.2"/><rect x="2.8" y="15.6" width="6" height="5.6" rx="1.2"/><rect x="15.2" y="15.6" width="6" height="5.6" rx="1.2"/><path d="M12 8.4v3.6M5.8 15.6V12h12.4v3.6"/>',
            "semrede": '<path d="M2.5 9.2a14 14 0 0 1 19 0M5.6 12.6a9.4 9.4 0 0 1 12.8 0M8.8 15.9a4.8 4.8 0 0 1 6.4 0" opacity="0.45"/><path d="M4 3.5l16 17"/>',
            "som0": '<path d="M3.5 9.3h3.8l4.9-4v13.4l-4.9-4H3.5z" fill="TINTA"/><path d="M16 9.4l5 5.2M21 9.4l-5 5.2"/>',
            "som1": '<path d="M3.5 9.3h3.8l4.9-4v13.4l-4.9-4H3.5z" fill="TINTA"/><path d="M15.6 9.6a3.4 3.4 0 0 1 0 4.8"/>',
            "som2": '<path d="M3.5 9.3h3.8l4.9-4v13.4l-4.9-4H3.5z" fill="TINTA"/><path d="M15.6 9.6a3.4 3.4 0 0 1 0 4.8M18.2 7.2a7 7 0 0 1 0 9.6"/>',
            "som3": '<path d="M3.5 9.3h3.8l4.9-4v13.4l-4.9-4H3.5z" fill="TINTA"/><path d="M15.6 9.6a3.4 3.4 0 0 1 0 4.8M18.2 7.2a7 7 0 0 1 0 9.6M20.7 4.8a10.6 10.6 0 0 1 0 14.4"/>'
        })
        source: nome === "" ? "" : "data:image/svg+xml;utf8," + encodeURIComponent(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="' + tinta +
            '" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">' +
            (desenhos[nome] || "").split("TINTA").join(tinta) + '</svg>')
    }
    component Icone: C.Icon {
        width: 16; height: 16
        isMask: true
        color: barra.corTexto
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }

    // ================================ ESQUERDA =======================================================
    Row {
        id: esquerda
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // o logo: o menu do sistema (o menu estrela de sempre, com o logo novo)
        Pilula {
            objectName: "pp-menu"      // os primeiros passos (PrimeirosPassos.qml) destacam-no
            width: 52
            height: barra.altura - 6
            radius: 12
            C.Icon {
                anchors.centerIn: parent
                width: 28; height: 28
                source: "carinaeos-estrela"
            }
            MenuEstrela {
                anchors.fill: parent
                opacity: 0              // só o clique e o menu: o desenho é o da pílula
            }
        }

        // data e hora: o calendário de sempre
        Pilula {
            id: pilData
            objectName: "pp-data"
            width: textoData.implicitWidth + 24
            height: barra.alturaPilula
            property date agora: new Date()
            Timer { interval: 1000; running: true; repeat: true; onTriggered: pilData.agora = new Date() }
            Text {
                id: textoData
                anchors.centerIn: parent
                text: Qt.formatDateTime(pilData.agora, "yyyy-MM-dd  HH:mm")
                color: barra.corTexto
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Relogio {
                anchors.fill: parent
                opacity: 0
            }
        }

        // áreas de trabalho: 1 2 3… — a que tem nome (Renomear…) mostra o nome em vez do número
        Pilula {
            id: pilAreas
            objectName: "pp-areas"
            width: filaAreas.width + 10
            height: barra.alturaPilula
            Row {
                id: filaAreas
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: Math.max(1, Sistema.numAreas)
                    delegate: Rectangle {
                        id: ar
                        required property int index
                        readonly property bool esta: index === Sistema.area
                        // o nome que o Leo deu à área ("" = não tem: fica o número)
                        readonly property string nomeProprio: { Sistema.shell; const t = Areas.da(Sistema, ar.index).nome; return t ? String(t).trim() : ""; }
                        width: nomeProprio ? Math.min(120, rotulo.implicitWidth + 16) : 24
                        height: 22; radius: 7
                        Behavior on width { NumberAnimation { duration: 150 } }
                        color: esta ? barra.corLilasClaro : (ma.containsMouse ? Qt.rgba(0.49, 0.30, 1, 0.12) : "transparent")
                        border.width: esta ? 1 : 0
                        border.color: Qt.rgba(0.49, 0.30, 1, 0.35)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Text {
                            id: rotulo
                            anchors.centerIn: parent
                            width: ar.nomeProprio ? Math.min(implicitWidth, 104) : implicitWidth
                            elide: Text.ElideRight
                            text: ar.nomeProprio || (ar.index + 1)
                            color: ar.esta ? (barra.escuro ? "#ffffff" : "#3b1f9e") : barra.corTexto
                            font.pixelSize: 12
                            font.weight: ar.esta ? Font.Bold : Font.Medium
                        }
                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (!ar.esta) Sistema.pedirArea("area " + (ar.index + 1))
                        }
                    }
                }
                // uma área nova (como "Nova área de trabalho" no botão direito); os primeiros passos levam a clicar aqui
                Rectangle {
                    objectName: "pp-area-nova"
                    visible: Sistema.numAreas < Areas.MAX
                    width: 22; height: 22; radius: 7
                    color: maNova.containsMouse ? Qt.rgba(0.49, 0.30, 1, 0.16) : "transparent"
                    Text { anchors.centerIn: parent; text: "+"; color: barra.corTexto; font.pixelSize: 15; font.weight: Font.Medium }
                    MouseArea {
                        id: maNova
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Sistema.pedirArea("area " + (Sistema.numAreas + 1))
                    }
                }
            }
            WheelHandler {
                onWheel: (ev) => Sistema.pedirArea(ev.angleDelta.y > 0 ? "area-acima" : "area-abaixo")
            }
        }
    }

    // ================================ CENTRO =========================================================
    // o monitor do PC: processador, memória e temperatura (lidos do /proc e do /sys a cada 2 s, como o widget
    // «Estado do PC»; não custa nada). O nome da área passou para a pílula das áreas. Clique: abre o Monitor.
    component Medidor: Row {
        id: med
        property string nome
        property real valor: 0          // 0..1
        property string texto
        property color cor: barra.corLilas
        spacing: 6
        Text { anchors.verticalCenter: parent.verticalCenter; text: med.nome; color: barra.corSuave
               font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.6 }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 5; radius: 2.5
            color: barra.escuro ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0.16, 0.15, 0.25, 0.12)
            Rectangle {
                width: Math.max(3, parent.width * Math.min(1, Math.max(0, med.valor))); height: parent.height; radius: 2.5
                color: med.valor >= 0.9 ? "#ef5b6b" : (med.valor >= 0.75 ? "#f0a33a" : med.cor)
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: med.texto; color: barra.corTexto
               width: Math.max(implicitWidth, 28); font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
    }
    Rectangle {
        id: capsula
        objectName: "pp-monitor"
        anchors.centerIn: parent
        property var antes: null
        property real cpu: 0
        property real ram: 0
        property string ramTexto: ""
        property string sensor: ""
        property real temp: -1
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
                ramTexto = (usado / 1048576).toFixed(1).replace(".", ",") + " GB";
            }
            if (sensor) {
                const t = Number((Sistema.lerTexto(sensor) || "").trim());
                temp = t > 0 ? t / 1000 : -1;
            }
        }
        Component.onCompleted: {
            Sistema.correr("for d in /sys/class/hwmon/hwmon*; do n=$(cat $d/name 2>/dev/null); case $n in coretemp|k10temp|zenpower|cpu_thermal|soc_thermal|acpitz) [ -r $d/temp1_input ] && { echo $d/temp1_input; exit 0; };; esac; done; "
                           + "for z in /sys/class/thermal/thermal_zone*; do t=$(cat $z/type 2>/dev/null); case $t in x86_pkg_temp|cpu*|acpitz) echo $z/temp; exit 0;; esac; done",
                           function (s) { capsula.sensor = (s || "").trim().split("\n")[0] || ""; capsula.ler(); });
        }
        Timer { interval: 2000; running: barra.ligada; repeat: true; triggeredOnStart: true; onTriggered: capsula.ler() }

        width: filaMon.implicitWidth + 30
        height: 24
        radius: 12
        color: maMon.containsMouse ? (barra.escuro ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.6))
                                   : (barra.escuro ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.35))
        border.width: 1.5
        border.color: Qt.rgba(0.49, 0.30, 1, 0.55)
        Row {
            id: filaMon
            anchors.centerIn: parent
            spacing: 16
            Medidor { nome: "CPU"; valor: capsula.cpu; texto: Math.round(capsula.cpu * 100) + "%"; cor: barra.corLilas }
            Medidor { nome: "RAM"; valor: capsula.ram; texto: capsula.ramTexto || "—"; cor: "#34c38f" }
            Medidor { visible: capsula.temp > 0; nome: "TEMP"; valor: Math.min(1, capsula.temp / 100)
                      texto: Math.round(capsula.temp) + "°"; cor: "#f0a33a" }
        }
        MouseArea {
            id: maMon
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Sistema.executar("carinaeos-monitor desempenho")
        }
    }

    // ================================ DIREITA ========================================================
    Row {
        id: direita
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // a música a tocar: Pulsar (MPD), Carinae Tube, YouTube Music… (só quando há alguma)
        Item {
            visible: musica.ativo
            width: visible ? musica.Layout.minimumWidth : 0
            height: barra.alturaPilula + 4
            Pulsar {
                id: musica
                anchors.fill: parent
            }
        }

        // as apps em segundo plano (bandeja), só quando há alguma
        Pilula {
            visible: bandeja.implicitWidth > 4
            width: bandeja.implicitWidth + 12
            height: barra.alturaPilula
            // muitos ícones de segundo plano são brancos (Claude, Discord, Steam…): no modo claro
            // ficam num vidro escuro, para se verem sempre
            color: barra.escuro ? (sobre ? barra.corPilulaSobre : barra.corPilula)
                                : (sobre ? Qt.rgba(0.20, 0.17, 0.32, 0.86) : Qt.rgba(0.16, 0.14, 0.26, 0.78))
            border.color: barra.escuro ? barra.corBordaPilula : Qt.rgba(1, 1, 1, 0.35)
            IconesBandeja { id: bandeja; anchors.centerIn: parent; height: parent.height }
        }

        // monitores
        Pilula {
            width: linhaTela.width + 22
            height: barra.alturaPilula
            Row { id: linhaTela; anchors.centerIn: parent; spacing: 6
                Simbolo { nome: "monitor" }
                Seta {}
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("carinae-telas-wl") }
        }

        // bateria (só nos portáteis)
        Pilula {
            id: pilBateria
            property int carga: -1
            property bool aCarregar: false
            visible: carga >= 0
            width: linhaBat.width + 22
            height: barra.alturaPilula
            function ler() {
                for (const n of ["BAT0", "BAT1", "BAT2"]) {
                    const c = Sistema.lerTexto("/sys/class/power_supply/" + n + "/capacity").trim();
                    if (c !== "") {
                        carga = parseInt(c);
                        aCarregar = Sistema.lerTexto("/sys/class/power_supply/" + n + "/status").trim() === "Charging";
                        return;
                    }
                }
                carga = -1;
            }
            Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilBateria.ler() }
            Row { id: linhaBat; anchors.centerIn: parent; spacing: 6
                Text { text: pilBateria.carga + "%"; color: barra.corTexto; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                Icone {
                    source: {
                        const n = Math.max(0, Math.min(100, Math.round(pilBateria.carga / 10) * 10));
                        return "battery-" + String(n).padStart(3, "0") + (pilBateria.aCarregar ? "-charging" : "");
                    }
                }
            }
        }

        // rede e som numa pílula só: abre a central de ajustes (Wi-Fi, Bluetooth, som, brilho…).
        // Roda do rato = volume; botão do meio = silenciar. (Antes eram duas pílulas que abriam a mesma coisa.)
        Pilula {
            id: pilRede
            objectName: "pp-rede"
            property string tipo: ""          // "wifi", "cabo" ou ""
            property real nivel: -1
            property bool mudo: false
            function lerSom() {
                Sistema.correr("wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null", function (s) {
                    const m = s.match(/Volume:\s*([\d.]+)/);
                    pilRede.nivel = m ? parseFloat(m[1]) : -1;
                    pilRede.mudo = s.indexOf("MUTED") !== -1;
                });
            }
            Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilRede.lerSom() }
            width: linhaRede.width + 22
            height: barra.alturaPilula
            function ler() {
                // 17/12: a ligação por onde se sai para a internet, lida do núcleo (antes abria o nmcli)
                let t = "", melhor = Infinity;
                for (const l of (Sistema.lerTexto("/proc/net/route") || "").split("\n").slice(1)) {
                    const c = l.trim().split(/\s+/);
                    if (c.length < 8 || c[1] !== "00000000" || c[7] !== "00000000") continue;
                    const placa = /^(wl|en|eth|usb)/.test(c[0]);
                    const peso = Number(c[6]) + (placa ? 0 : 1e9);       // uma VPN só conta se não houver mais nada
                    if (peso < melhor) { melhor = peso; t = /^wl/.test(c[0]) ? "wifi" : "cabo"; }
                }
                pilRede.tipo = t;
            }
            Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilRede.ler() }
            Row { id: linhaRede; anchors.centerIn: parent; spacing: 6
                Simbolo { nome: pilRede.tipo === "wifi" ? "wifi" : pilRede.tipo === "cabo" ? "cabo" : "semrede" }
                Simbolo {
                    nome: pilRede.mudo || pilRede.nivel <= 0 ? "som0" : pilRede.nivel < 0.34 ? "som1"
                        : pilRede.nivel < 0.67 ? "som2" : "som3"
                }
                Seta {}
            }
            Central {
                id: central
                comBotao: false
                anchors.fill: parent
                opacity: 0
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: (ev) => {
                    if (ev.button === Qt.MiddleButton)
                        Sistema.correr("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", function () { pilRede.lerSom(); });
                    else central.abrir();
                }
                onWheel: (ev) => Sistema.correr("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%" + (ev.angleDelta.y > 0 ? "+" : "-"),
                                                function () { pilRede.lerSom(); })
            }
        }

        // velocidade da rede (MB/s, a soma de receber e enviar)
        Pilula {
            id: pilVel
            property real ultimo: -1
            property real quando: 0
            property real mbs: 0
            width: linhaVel.width + 22
            height: barra.alturaPilula
            function ler() {
                const t = Sistema.lerTexto("/proc/net/dev");
                let total = 0;
                for (const l of t.split("\n")) {
                    const m = l.match(/^\s*([^:\s]+):\s*(\d+)\s+(?:\d+\s+){7}(\d+)/);
                    if (m && m[1] !== "lo") total += Number(m[2]) + Number(m[3]);
                }
                const agora = Date.now();
                if (ultimo >= 0 && agora > quando) mbs = Math.max(0, (total - ultimo) / ((agora - quando) / 1000) / 1048576);
                ultimo = total; quando = agora;
            }
            Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: pilVel.ler() }
            Row { id: linhaVel; anchors.centerIn: parent; spacing: 5
                Text { text: "⇅"; color: barra.corTexto; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: pilVel.mbs.toFixed(1).replace(".", ",")
                    color: barra.corTexto; font.pixelSize: 12; font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("carinaeos-monitor") }
        }

        // desligar
        Pilula {
            objectName: "pp-desligar"
            width: 38
            height: barra.altura - 6
            radius: 12
            C.Icon {
                anchors.centerIn: parent
                width: 18; height: 18
                source: "system-shutdown"
                isMask: true
                color: barra.corLilas
            }
            MouseArea { anchors.fill: parent; onClicked: Sistema.executar("aurora-wl --enviar desligar") }
        }
    }

    Timer { id: reservar; interval: 60; onTriggered: Sistema.reservar(barra, 1, barra.ligada ? barra.height : 0) }
    onWidthChanged: reservar.restart()
    onXChanged: reservar.restart()
    onYChanged: reservar.restart()

    Component.onCompleted: {
        Sistema.tornarPainel(barra, 1, ligada ? altura : 0);
        visible = true;
    }
}
