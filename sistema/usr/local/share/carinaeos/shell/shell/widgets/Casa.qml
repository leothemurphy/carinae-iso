import QtQuick
import QtQuick.Controls.Basic as QQC2
import CarinaeOS.Base
// Casa: o que se escolher do Home Assistant — sensores para ver, luzes e interruptores para ligar e
// desligar, cenas e botões para carregar, clima com + e −, som e TV para tocar/pausa. A roda do rato
// muda o brilho das luzes e os números. Usa a ligação da app Casa (o token fica no widgets-casa.py).
Item {
    id: casa
    property var w
    property var cartao
    readonly property string textoConfigurar: ligado ? "Escolher o que mostrar…" : ""
    function configurar() { cartao.editando = true; }
    readonly property string ajudante: w.ajudanteCasa
    readonly property var ids: cartao.dados.entidades || []
    property bool ligado: true
    property bool sabido: false
    property string nome: "Casa"
    property var estados: ({})          // id -> entidade
    property string erro: ""
    property var todas: []              // para escolher
    property string procura: ""
    // quantos azulejos por linha: os que cabem na largura (o widget pode ficar mais largo, puxando o canto)
    readonly property int colunas: Math.max(1, Math.floor((width + 8) / 150))
    readonly property real alturaGrelha: Math.ceil(ids.length / colunas) * 72 - 8
    readonly property real altura: cartao.editando ? 430
        : cabeca.height + 10 + (ids.length && ligado ? alturaGrelha : 62)

    // ---- os ícones do Home Assistant (os mesmos da app Casa) ----
    readonly property string pastaCasa: (Sistema.lerTexto("/usr/local/share/carinaeos/casa/mdi.json") ? "/usr/local/share/carinaeos/casa" : "/usr/share/carinaeos/casa")
    readonly property var mdi: { try { return JSON.parse(Sistema.lerTexto(pastaCasa + "/mdi.json") || "{}"); } catch (e) { return {}; } }
    FontLoader { id: fonteMdi; source: "file://" + casa.pastaCasa + "/mdi.ttf" }
    function ic(n) { const k = (n || "").replace("mdi:", ""); const c = mdi[k] || mdi["help-circle-outline"]; return c ? String.fromCodePoint(c) : ""; }

    function cmd(args, depois) {
        Sistema.correr("python3 " + w.aspas(ajudante) + " " + args.map(a => w.aspas(a)).join(" "), function (s) {
            let j = {};
            try { j = JSON.parse(s || "{}"); } catch (e) { j = { erro: "resposta" }; }
            depois(j);
        });
    }
    function atualizar() {
        if (!ids.length) {
            cmd(["estado"], function (j) { casa.ligado = !!j.ligado; casa.nome = j.nome || "Casa"; casa.sabido = true; });
            return;
        }
        cmd(["ver"].concat(ids), function (j) {
            casa.sabido = true;
            if (j.erro === "desligado" || j.erro === "sem-casa") { casa.ligado = false; return; }
            casa.ligado = true;
            if (j.erro) { casa.erro = "Sem resposta do Home Assistant"; return; }
            casa.erro = "";
            casa.nome = j.nome || "Casa";
            const m = {};
            for (const e of j.entidades || []) m[e.id] = e;
            casa.estados = m;
        });
    }
    Component.onCompleted: atualizar()
    onIdsChanged: atualizar()
    Timer { interval: 10000; running: casa.w.visible && casa.ligado && casa.ids.length > 0 && !casa.cartao.editando; repeat: true; onTriggered: casa.atualizar() }
    Timer { id: logo; interval: 700; onTriggered: casa.atualizar() }
    function mexer(e, args, provisorio) {
        if (provisorio) { const m = Object.assign({}, estados); m[e.id] = Object.assign({}, e, provisorio); estados = m; }
        cmd(args, function (j) { if (j.erro) casa.erro = "Não consegui: " + (j.texto || j.erro); logo.restart(); });
    }

    // ---- as regras do Home Assistant (as mesmas da app Casa) ----
    function ligadoE(e) {
        return !!e && ["on", "open", "opening", "closing", "playing", "buffering", "unlocked", "unlocking", "home", "heat", "cool",
                       "heat_cool", "auto", "dry", "fan_only", "cleaning", "armed_home", "armed_away", "armed_night", "triggered"].indexOf(e.estado) !== -1;
    }
    function carregar(e) { return ["scene", "script", "button", "input_button", "automation"].indexOf(e.dominio) !== -1; }
    function alternavel(e) {
        return ["light", "switch", "fan", "input_boolean", "lock", "cover", "media_player", "humidifier", "siren", "valve"].indexOf(e.dominio) !== -1 || carregar(e);
    }
    function num(v) { const n = parseFloat(v); if (isNaN(n) || String(v).trim() === "") return v; return (Math.round(n * 10) / 10).toLocaleString(Qt.locale("pt_PT")); }
    function iconeDe(e) {
        if (e.icone) return e.icone;
        const d = e.dominio, s = e.estado, on = ligadoE(e);
        switch (d) {
        case "light": return on ? "lightbulb" : "lightbulb-outline";
        case "switch": case "input_boolean": return on ? "toggle-switch-variant" : "toggle-switch-variant-off";
        case "fan": return on ? "fan" : "fan-off";
        case "cover": return e.classe === "garage" ? (on ? "garage-open" : "garage") : e.classe === "gate" ? (on ? "gate-open" : "gate") : (on ? "window-shutter-open" : "window-shutter");
        case "lock": return s === "unlocked" ? "lock-open-variant" : "lock";
        case "climate": return "thermostat";
        case "media_player": return e.classe === "tv" ? "television" : "speaker";
        case "sensor": return ({ temperature: "thermometer", humidity: "water-percent", power: "flash", energy: "lightning-bolt", battery: "battery",
                                 illuminance: "brightness-5", carbon_dioxide: "molecule-co2", pressure: "gauge", voltage: "sine-wave", current: "current-ac" })[e.classe] || "eye";
        case "binary_sensor": return ({ door: on ? "door-open" : "door-closed", window: on ? "window-open" : "window-closed",
                                        motion: on ? "motion-sensor" : "motion-sensor-off", occupancy: on ? "home-account" : "home-outline",
                                        moisture: on ? "water" : "water-off", smoke: on ? "smoke-detector-alert" : "smoke-detector",
                                        connectivity: on ? "check-network" : "close-network" })[e.classe] || (on ? "checkbox-marked-circle" : "radiobox-blank");
        case "scene": return "palette";
        case "script": return "script-text-play";
        case "automation": return "robot";
        case "button": case "input_button": return "gesture-tap-button";
        case "weather": return "weather-partly-cloudy";
        case "person": return on ? "account" : "account-arrow-right";
        case "vacuum": return "robot-vacuum";
        case "alarm_control_panel": return s === "disarmed" ? "shield-off" : "shield-home";
        case "humidifier": return "air-humidifier";
        case "input_number": case "number": return "ray-vertex";
        case "select": case "input_select": return "format-list-bulleted";
        case "sun": return s === "above_horizon" ? "white-balance-sunny" : "weather-night";
        case "siren": return "bullhorn";
        case "valve": return "valve";
        }
        return "help-circle-outline";
    }
    function estadoTexto(e) {
        if (!e) return "Não encontrado";
        if (e.dominio === "sensor" || e.dominio === "input_number" || e.dominio === "number") return num(e.estado) + (e.unidade ? " " + e.unidade : "");
        if (e.dominio === "weather") return (e.temperatura !== undefined ? num(e.temperatura) + "° " : "") + e.estado;
        if (e.dominio === "climate") return (e.temperatura !== undefined && e.temperatura !== "" ? num(e.temperatura) + "°" : "") + (e.alvo !== undefined && e.alvo !== "" ? " → " + num(e.alvo) + "°" : "");
        if (e.dominio === "media_player" && e.titulo_media) return e.titulo_media + (e.artista ? " · " + e.artista : "");
        if (e.dominio === "light" && e.estado === "on") return "Acesa" + (e.brilho > 0 ? " · " + e.brilho + "%" : "");
        if (e.dominio === "light" && e.estado === "off") return "Apagada";
        if (e.dominio === "cover") { const t = ({ open: "Aberta", closed: "Fechada", opening: "A abrir", closing: "A fechar" })[e.estado]; if (t) return t + (e.posicao > 0 && e.posicao < 100 ? " · " + e.posicao + "%" : ""); }
        if (e.dominio === "binary_sensor") {
            const on = e.estado === "on";
            const t = ({ door: on ? "Aberta" : "Fechada", window: on ? "Aberta" : "Fechada", motion: on ? "Movimento" : "Sem movimento",
                         occupancy: on ? "Ocupado" : "Livre", moisture: on ? "Molhado" : "Seco", smoke: on ? "Fumo!" : "Normal",
                         connectivity: on ? "Ligado" : "Desligado" })[e.classe];
            if (t) return t;
        }
        if (carregar(e)) return "Toque para ativar";
        return ({ on: "Ligado", off: "Desligado", open: "Aberto", closed: "Fechado", playing: "A tocar", paused: "Em pausa", idle: "Parado",
                  standby: "Em espera", locked: "Trancada", unlocked: "Destrancada", jammed: "Encravada", unavailable: "Indisponível",
                  unknown: "Desconhecido", home: "Em casa", not_home: "Fora", heat: "A aquecer", cool: "A arrefecer", auto: "Automático",
                  cleaning: "A limpar", docked: "Na base", returning: "A voltar à base", disarmed: "Desarmado", armed_home: "Armado (em casa)",
                  armed_away: "Armado (fora)", armed_night: "Armado (noite)", triggered: "Disparado!", above_horizon: "De dia",
                  below_horizon: "De noite" })[e.estado] || e.estado;
    }
    function tocar(e) {
        if (!alternavel(e) || e.estado === "unavailable") return;
        if (e.dominio === "lock") mexer(e, ["alternar", e.id, e.estado === "locked" ? "on" : "off"], { estado: e.estado === "locked" ? "unlocking" : "locking" });
        else if (carregar(e)) mexer(e, ["alternar", e.id], null);
        else if (e.dominio === "media_player") mexer(e, ["media", e.id, "pausa"], { estado: e.estado === "playing" ? "paused" : "playing" });
        else mexer(e, ["alternar", e.id], { estado: ligadoE(e) ? (e.dominio === "cover" ? "closing" : "off") : (e.dominio === "cover" ? "opening" : "on") });
    }
    function roda(e, mais) {
        if (e.dominio === "light") {
            const b = Math.max(1, Math.min(100, (e.estado === "on" ? (e.brilho > 0 ? e.brilho : 100) : 0) + (mais ? 10 : -10)));
            mexer(e, ["brilho", e.id, String(b)], { estado: "on", brilho: b });
        } else if (e.dominio === "input_number" || e.dominio === "number") {
            const v = Math.max(e.minimo !== undefined ? e.minimo : -1e9, Math.min(e.maximo !== undefined ? e.maximo : 1e9, parseFloat(e.estado) + (mais ? 1 : -1) * (e.passo || 1)));
            mexer(e, ["valor", e.id, String(v)], { estado: String(v) });
        } else if (e.dominio === "media_player") {
            const v = Math.max(0, Math.min(100, (e.volume || 0) + (mais ? 5 : -5)));
            mexer(e, ["valor", e.id, String(v)], { volume: v });
        } else if (e.dominio === "climate") clima(e, mais ? 0.5 : -0.5);
    }
    function clima(e, d) {
        const a = (parseFloat(e.alvo) || 20) + d;
        mexer(e, ["temperatura", e.id, String(a)], { alvo: a });
    }

    // ---- cabeçalho ----
    Item {
        id: cabeca
        width: parent.width; height: 26
        Text { id: casaIc; text: casa.ic("home-assistant"); font.family: fonteMdi.name; font.pixelSize: 20; color: "#41bdf5"; anchors.verticalCenter: parent.verticalCenter }
        Texto { anchors.left: casaIc.right; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: casa.nome; font.pixelSize: 14; font.weight: Font.DemiBold }
        Texto { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: casa.erro !== "" && !casa.cartao.editando
                width: parent.width * 0.55; horizontalAlignment: Text.AlignRight; text: casa.erro; font.pixelSize: 11; color: "#ffb4a8" }
    }
    // ---- sem ligação / sem nada escolhido ----
    Column {
        visible: casa.sabido && !casa.cartao.editando && (!casa.ligado || casa.ids.length === 0)
        anchors.top: cabeca.bottom; anchors.topMargin: 10
        width: parent.width; spacing: 8
        Texto { width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 13; opacity: 0.85
                text: casa.ligado ? "Escolha os sensores, luzes e interruptores que quer ver aqui." : "Ligue o Home Assistant na app Casa e volte aqui." }
        Botao { texto: casa.ligado ? "Escolher o que mostrar" : "Abrir a Casa"; ligado: true
                onClicado: casa.ligado ? casa.configurar() : Sistema.executar("carinaeos-casa") }
    }
    // ---- os aparelhos ----
    // com uma altura escolhida à mão, os azulejos que não cabem ficam a deslizar
    Flickable {
        visible: casa.ligado && !casa.cartao.editando && casa.ids.length > 0
        anchors.top: cabeca.bottom; anchors.topMargin: 10
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        contentHeight: casa.alturaGrelha
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: interactive
    Grid {
        id: grelhaCasa
        width: casa.width
        columns: casa.colunas; spacing: 8
        Repeater {
            model: casa.ids
            delegate: Rectangle {
                id: azulejo
                required property string modelData
                readonly property var e: casa.estados[modelData] || { id: modelData, dominio: modelData.split(".")[0], nome: modelData, estado: "…" }
                readonly property bool on: casa.ligadoE(e)
                readonly property bool podeTocar: casa.alternavel(e) && e.estado !== "unavailable"
                width: (grelhaCasa.width - (casa.colunas - 1) * 8) / casa.colunas; height: 64; radius: 16
                color: on ? Qt.rgba(1, 0.80, 0.35, 0.30) : toque.containsMouse && podeTocar ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                border.color: on ? Qt.rgba(1, 0.85, 0.5, 0.6) : Qt.rgba(1, 1, 1, 0.10)
                opacity: e.estado === "unavailable" ? 0.5 : 1
                Behavior on color { ColorAnimation { duration: 200 } }
                Text {
                    id: glifo
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    text: casa.ic(casa.iconeDe(azulejo.e)); font.family: fonteMdi.name; font.pixelSize: 24
                    color: azulejo.on ? "#ffd54f" : "white"
                }
                Column {
                    anchors.left: glifo.right; anchors.leftMargin: 8
                    anchors.right: maisMenos.visible ? maisMenos.left : parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    Texto { width: parent.width; text: azulejo.e.nome; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Texto { width: parent.width; text: casa.estadoTexto(azulejo.e); font.pixelSize: 12; opacity: 0.8 }
                }
                MouseArea { id: toque; anchors.fill: parent; hoverEnabled: true; onClicked: casa.tocar(azulejo.e)
                            cursorShape: azulejo.podeTocar ? Qt.PointingHandCursor : Qt.ArrowCursor }
                WheelHandler { onWheel: (ev) => casa.roda(azulejo.e, ev.angleDelta.y > 0) }
                Column {
                    id: maisMenos
                    visible: azulejo.e.dominio === "climate"
                    anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                    Botao { texto: "+"; height: 26; onClicado: casa.clima(azulejo.e, 0.5) }
                    Botao { texto: "−"; height: 26; onClicado: casa.clima(azulejo.e, -0.5) }
                }
            }
        }
    }
    }
    // ---- escolher o que mostrar ----
    Item {
        visible: casa.cartao.editando
        onVisibleChanged: if (visible) {
            casa.todas = []; procuraC.text = ""; casa.procura = ""; procuraC.focar();
            casa.cmd(["lista"], function (j) { casa.todas = j.entidades || []; if (j.erro) casa.erro = "Sem resposta do Home Assistant"; });
        }
        anchors.top: cabeca.bottom; anchors.topMargin: 8
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        Campo {
            id: procuraC
            w: casa.w
            width: parent.width
            placeholderText: "Procurar (sala, luz, temperatura…)"
            onTextChanged: casa.procura = text
            Keys.onEscapePressed: casa.cartao.editando = false
        }
        Texto {
            anchors.top: procuraC.bottom; anchors.topMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
            visible: casa.todas.length === 0; text: "A perguntar ao Home Assistant…"; font.pixelSize: 12; opacity: 0.7
        }
        ListView {
            id: listaEsc
            anchors.top: procuraC.bottom; anchors.topMargin: 6
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: pronto.top; anchors.bottomMargin: 6
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            model: {
                const p = casa.procura.trim().toLowerCase();
                const l = casa.todas.filter(e => !p || (e.nome + " " + e.id).toLowerCase().indexOf(p) >= 0);
                // os escolhidos primeiro
                return l.filter(e => casa.ids.indexOf(e.id) >= 0).concat(l.filter(e => casa.ids.indexOf(e.id) < 0)).slice(0, 300);
            }
            delegate: Rectangle {
                required property var modelData
                readonly property bool escolhido: casa.ids.indexOf(modelData.id) >= 0
                width: ListView.view.width - 10; height: 38; radius: 10
                color: escolhido ? Qt.rgba(0.49, 0.30, 1, 0.35) : linhaR.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                Text { id: gl; x: 8; anchors.verticalCenter: parent.verticalCenter; text: casa.ic(casa.iconeDe(modelData)); font.family: fonteMdi.name; font.pixelSize: 18; color: "white" }
                Column {
                    anchors.left: gl.right; anchors.leftMargin: 8; anchors.right: marca.left; anchors.verticalCenter: parent.verticalCenter
                    Texto { width: parent.width; text: modelData.nome; font.pixelSize: 12 }
                    Texto { width: parent.width; text: casa.estadoTexto(modelData) + "  ·  " + modelData.id; font.pixelSize: 10; opacity: 0.6 }
                }
                Texto { id: marca; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        text: parent.escolhido ? "✓" : ""; font.pixelSize: 16; font.bold: true }
                MouseArea {
                    id: linhaR; anchors.fill: parent; hoverEnabled: true
                    onClicked: {
                        const l = casa.ids.slice();
                        const i = l.indexOf(modelData.id);
                        if (i >= 0) l.splice(i, 1); else l.push(modelData.id);
                        casa.w.mudar(casa.cartao.dados.id, { entidades: l });
                    }
                }
            }
        }
        Botao { id: pronto; anchors.right: parent.right; anchors.bottom: parent.bottom; texto: "Pronto (" + casa.ids.length + ")"; ligado: true
                onClicado: casa.cartao.editando = false }
    }
}
