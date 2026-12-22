// CarinaeOS — Documentos, aspeto Carinae: UM painel (um Documentos inteiro). Feito pelo
// ferramentas/documentos-novo/fazer-carinae.py a partir do Finder.qml: não editar à mão.
// CarinaeOS — Documentos (Carinae Arquivos), aspeto Finder: barra lateral de cima a baixo com
// Favoritos/Locais/Etiquetas, barra de ferramentas unificada (voltar/avançar, nome da pasta, vistas
// Ícones/Lista/Colunas/Galeria, ações e pesquisa), abas só com mais de uma, barra de caminho e de estado,
// pré-visualização rápida com Espaço. Os botões da janela e os ícones são os do CarinaeOS.
// (O aspeto Windows 11 continua no Main.qml: ~/.config/carinaeos/arquivos-estilo = windows)
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window
import "file:///usr/local/share/carinaeos/comum/tema"

Item {
    id: janela
    // ---- o painel: o "arq" (o motor, um objeto Arquivos) e a janela onde está --------------------------
    property var arq: null
    property var win: null
    property var outro: null                   // o motor do outro painel (com dois painéis)
    property bool duplo: false
    property bool ativo: true                  // o painel onde se clicou por último (os atalhos são dele)
    property bool mostrarBotoes: true          // os botões da janela (só no painel da direita)
    property int semBorda: 0                   // a borda que não redimensiona a janela (a do meio)
    signal pedirDuplo()
    signal abrirNoOutro(string caminho)
    signal ativado()
    readonly property string modoEscolher: janela.arq.escolher.modo || ""
    readonly property bool maximizada: !!win && win.maximizada
    readonly property bool active: !!win && win.active
    function startSystemMove() { win.startSystemMove() }
    function startSystemResize(b) { win.startSystemResize(b) }
    function showNormal() { win.showNormal() }
    function showMaximized() { win.showMaximized() }
    function showMinimized() { win.showMinimized() }
    function close() { win.close() }
    // clicar em qualquer sítio deste painel faz dele o painel ativo
    PointHandler { acceptedButtons: Qt.AllButtons; onActiveChanged: if (active) janela.ativado() }

    // ---- cores (aspeto Finder, claro e escuro) --------------------------------------------------
    QtObject {
        id: t
        readonly property bool e: janela.arq.escuro
        readonly property color fundo: e ? Tema.c("#1e1e20") : Tema.c("#ffffff")
        readonly property color barra: e ? Tema.c("#262628") : Tema.c("#f7f7f8")
        readonly property color mica: barra
        readonly property color lateral: e ? Tema.c("#232325") : Tema.c("#f2f2f4")
        readonly property color linhaLateral: e ? Tema.c("#363639") : Tema.c("#e2e2e6")
        readonly property color painel: e ? Tema.c("#2b2b2e") : Tema.c("#e9e9ed")
        readonly property color linha: e ? Tema.c("#363639") : Tema.c("#e6e6e9")
        readonly property color moldura: e ? Tema.c("#48484c") : Tema.rgba(0, 0, 0, 0.16)
        readonly property color texto: e ? Tema.c("#f2f2f5") : Tema.c("#1d1d1f")
        readonly property color texto2: e ? Tema.c("#d1d1d6") : Tema.c("#3c3c43")
        readonly property color texto3: e ? Tema.c("#98989d") : Tema.c("#7c7c82")
        readonly property color hover: e ? Tema.rgba(1, 1, 1, 0.07) : Tema.rgba(0, 0, 0, 0.05)
        readonly property color carregado: e ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(0, 0, 0, 0.09)
        readonly property color acento: e ? Tema.c("#9b7bff") : Tema.c("#6d4ae0")
        readonly property color acentoTexto: Tema.c("#ffffff")
        readonly property color acentoAnel: e ? Tema.rgba(0.61, 0.48, 1, 0.6) : Tema.rgba(0.43, 0.29, 0.88, 0.5)
        readonly property color selecao: e ? Tema.rgba(0.61, 0.48, 1, 0.24) : Tema.rgba(0.43, 0.29, 0.88, 0.12)
        readonly property color selecaoHover: e ? Tema.rgba(0.61, 0.48, 1, 0.32) : Tema.rgba(0.43, 0.29, 0.88, 0.18)
        readonly property color selInativa: e ? Tema.c("#3c3c40") : Tema.c("#dedee3")
        readonly property color selIcone: e ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(0, 0, 0, 0.07)
        readonly property color navSel: e ? Tema.rgba(0.61, 0.48, 1, 0.18) : Tema.rgba(0.43, 0.29, 0.88, 0.10)
        readonly property color faixa: e ? Tema.rgba(1, 1, 1, 0.03) : Tema.c("#f7f7f8")
        readonly property color segFundo: e ? Tema.c("#333336") : Tema.c("#e8e8ec")
        readonly property color segAtivo: e ? Tema.c("#4a4a4e") : Tema.c("#ffffff")
        readonly property color abas: e ? Tema.c("#1b1b1d") : Tema.c("#ececef")
        readonly property color abaAtiva: e ? Tema.c("#2c2c2f") : Tema.c("#ffffff")
        readonly property color campo: e ? Tema.c("#333336") : Tema.c("#ebebef")
        readonly property color campoBorda: e ? Tema.rgba(1, 1, 1, 0.08) : Tema.rgba(0, 0, 0, 0.06)
        readonly property color menu: e ? Tema.c("#2a2a2d") : Tema.c("#ffffff")
        readonly property color menuBorda: e ? Tema.c("#45454a") : Tema.c("#d9d9de")
        readonly property color perigo: Tema.c("#e5484d")
        readonly property color verde: Tema.c("#1f9d55")
        readonly property string letra: "Inter"
    }

    // ---- estado da interface --------------------------------------------------------------------
    property bool painelDetalhes: false
    property int renomearIndice: -1
    property int ancora: -1                       // para Shift+clique
    property var detalhe: ({})
    property var expandidos: ({ computador: true, rede: true })
    property int larguraNav: 220
    // ---- aspeto Carinae: um clique num ficheiro mostra-o na metade da direita --------------------------
    property bool verAoClicar: true
    property bool verFechado: false            // fechado no ×: volta no próximo clique num ficheiro
    property var selVer: null
    Timer { id: relogioVer; interval: 420; onTriggered: janela.selVer = janela.selecionado }
    readonly property var itemVer: (!duplo && verAoClicar && !verFechado && emPasta && selVer && !selVer.pasta && modoEscolher === "") ? selVer : null
    function urlFicheiro(c) { return "file://" + c.split("/").map(encodeURIComponent).join("/") }
    function tipoVer(nome) {
        const n = (nome || "").toLowerCase();
        if (/\.pdf$/.test(n)) return "pdf";
        if (/\.(jpe?g|png|webp|gif|bmp|svg|avif|tiff?|ico)$/.test(n)) return "foto";
        if (/\.(mp4|mkv|webm|mov|avi|m4v|ogv|mp3|ogg|oga|flac|wav|m4a|opus|aac)$/.test(n)) return "video";
        if (/\.(txt|md|markdown|log|conf|cfg|ini|json|ya?ml|xml|csv|tsv|py|sh|bash|js|ts|qml|c|h|cpp|hpp|rs|go|java|html?|css|desktop|service|toml|gcode|srt)$/.test(n)) return "texto";
        return "";
    }
    // os sítios para «Mover para ›» e «Copiar para ›»: as suas pastas, as afixadas e os discos
    readonly property var destinos: {
        const r = [], nav = janela.arq.navLeve;
        for (let i = 0; i < nav.length; i++) {
            const m = nav[i];
            if (!m.caminho || m.caminho.startsWith("carinae:") || m.etiqueta || m.cofre || m.icone === "win:lixeira") continue;
            if (m.caminho === janela.arq.caminho) continue;
            r.push({ nome: m.nome, caminho: m.caminho });
        }
        return r;
    }
    readonly property bool emItens: janela.arq.pagina === "" || janela.arq.pagina === "galeria" || janela.arq.pagina === "pesquisa"
                                    || janela.arq.pagina === "entrada"
    property bool lateralVisivel: true
    property bool verHistorico: false          // Entrada: a lista do que saiu (de onde, para onde, quando)
    property string abaCofre: "ficheiros"      // Cofre: ficheiros | apps | web
    property bool lateralPedida: false         // num painel apertado a barra lateral só aparece se a pedirem
    onSelecionadoChanged: {
        verFechado = false;
        if (selecionado && !selecionado.pasta && !selVer) relogioVer.restart();
        else { relogioVer.stop(); selVer = selecionado; }
    }
    onItemVerChanged: if (itemVer && janela.arq.selecao.length === 1) janela.arq.detalhes(janela.arq.selecao[0])
    property var secoesFechadas: ({})
    property var colunas: ({ nome: 340, data: 180, tipo: 170, tamanho: 96, local: 240 })
    readonly property string modo: janela.arq.modo
    // a lista de itens em JavaScript, refeita só quando a pasta muda (e não a cada clique)
    readonly property var itensJs: janela.arq.lista
    // o tamanho dos ícones (zoom): muda à vista enquanto se arrasta e grava-se ao largar
    property int tamIcone: janela.arq.tamIcone
    function zoom(passo) {
        const v = Math.max(24, Math.min(160, tamIcone + passo));
        tamIcone = v; janela.arq.definirTamIcone(v);
        if (vista !== "icones") mudarVista("icones");
    }
    // a vista que se vê: ícones, lista, colunas ou fita (a "Galeria" do Finder)
    readonly property string vista: janela.arq.pagina === "galeria" ? "icones"
                                  : (modo === "detalhes" || modo === "lista") ? "lista"
                                  : modo === "colunas" ? (janela.arq.pagina === "" ? "colunas" : "lista")
                                  : modo === "fita" ? "fita" : "icones"
    readonly property bool focoNaVista: janela.active && vistaPasta.activeFocus
    signal mostrarNaColuna(int i)
    function mudarVista(v) {
        if (v === "icones") janela.arq.definirModo(modo === "medios" ? "medios" : "icones");
        else if (v === "lista") janela.arq.definirModo("detalhes");
        else janela.arq.definirModo(v);
    }
    function mostrarIndice(i) {
        if (vista === "lista") lista.positionViewAtIndex(i, ListView.Contain);
        else if (vista === "icones") grelha.positionViewAtIndex(i, GridView.Contain);
        else if (vista === "fita") fita.positionViewAtIndex(i, ListView.Contain);
        else mostrarNaColuna(i);
    }
    // a barra lateral do Finder: Favoritos, Locais e Etiquetas, a partir da navegação do motor
    readonly property var navFinder: {
        const fav = [], loc = [], etq = [], rede = [];
        let lixo = null;
        const nav = janela.arq.navLeve;
        for (let i = 0; i < nav.length; i++) {
            const m = nav[i];
            if (m.separador) continue;
            if (m.icone === "win:lixeira") lixo = m;
            else if (m.etiqueta) etq.push(m);
            else if (m.grupo === "rede") rede.push(m);
            else if (m.grupo) loc.push(m);
            else fav.push(m);
        }
        if (lixo) fav.push(lixo);
        const saida = [];
        const secao = (chave, nome, lista) => {
            if (!lista.length) return;
            saida.push({ cabecalho: nome, secao: chave });
            if (!secoesFechadas[chave]) for (let k = 0; k < lista.length; k++) saida.push(Object.assign({ secao: chave }, lista[k]));
        };
        secao("fav", "AS SUAS PASTAS", fav);
        secao("loc", "DISCOS", loc);
        secao("rede", "REDE", rede);
        secao("etq", "ETIQUETAS", etq);
        return saida;
    }
    function glifo(m) {
        if (m.cofre) return "cadeado";
        const ic = m.icone || "";
        const mapa = { "win:inicio": "relogio", "win:galeria": "fotos", "win:entrada": "entrada", "win:pasta-trabalho": "ecra",
                       "win:pasta-transferencias": "transferir", "win:pasta-documentos": "documento",
                       "win:pasta-imagens": "imagem", "win:pasta-musica": "musica", "win:pasta-videos": "filme",
                       "win:lixeira": "lixo", "win:computador": "computador", "win:rede": "globo",
                       "win:disco-rede": "servidor", "win:servidor": "servidor" };
        if (mapa[ic]) return mapa[ic];
        if (m.grupo === "computador" || ic.startsWith("win:disco")) return "disco";
        return "pasta";
    }
    readonly property bool emPasta: janela.arq.pagina === "" || janela.arq.pagina === "pesquisa" || janela.arq.pagina === "galeria"
                                    || janela.arq.pagina === "entrada"
    // a cor da marca «O que mudou?»: novo, alterado ou com outro nome
    function corMudanca(m) { return m === "novo" ? t.acento : m === "alterado" ? Tema.c("#e0a030") : t.texto3 }
    readonly property var selecionado: janela.arq.selecao.length === 1 ? janela.itensJs[janela.arq.selecao[0]] || null : null

    function selecionadoEm(i) { return janela.arq.selecao.indexOf(i) !== -1 }
    function clicar(i, mods) {
        if (mods & Qt.ShiftModifier && ancora >= 0) janela.arq.selecionarIntervalo(ancora, i);
        else if (mods & Qt.ControlModifier) { janela.arq.selecionar(i, true); ancora = i; }
        else { janela.arq.selecionar(i, false); ancora = i; }
        if (painelDetalhes) janela.arq.detalhes(i);
    }
    function abrirItem(i) { renomearIndice = -1; janela.arq.abrir(i) }
    function focarNomeEscolha() { campoNomeEscolha.focar() }
    // na janela de Abrir/Salvar: Enter na lista abre o ficheiro escolhido; Esc (com a lista ativa) cancela
    Shortcut { enabled: janela.ativo && janela.modoEscolher !== "" && vistaPasta.activeFocus && !rapida.visible && janela.renomearIndice < 0
               sequence: "Escape"; onActivated: janela.arq.escolherCancelar() }
    function apagar(permanente) {
        if (!janela.arq.selecao.length) return;
        // na Lixeira, eliminar é sempre de vez: pede confirmação
        if (permanente || janela.arq.naLixeira) confirmarApagar.open(); else janela.arq.apagarSelecao(false);
    }
    function mostrarDetalhesPainel() {
        if (!painelDetalhes) return;
        janela.arq.detalhes(janela.arq.selecao.length === 1 ? janela.arq.selecao[0] : -1);
    }
    function fmtCaminho(c) {
        return c.startsWith("carinae:") ? janela.arq.titulo : c;
    }

    // ---- separadores ---------------------------------------------------------------------------------
    ListModel { id: separadores }
    property int sepAtual: 0
    Component.onCompleted: separadores.append({ caminho: janela.arq.caminho, titulo: janela.arq.titulo, icone: janela.arq.iconeAtual })
    Connections {
        target: janela.arq
        function onCaminhoMudou() {
            if (separadores.count) {
                separadores.setProperty(janela.sepAtual, "caminho", janela.arq.caminho);
                separadores.setProperty(janela.sepAtual, "titulo", janela.arq.titulo);
                separadores.setProperty(janela.sepAtual, "icone", janela.arq.iconeAtual);
            }
            janela.renomearIndice = -1;
            janela.ancora = -1;
            campoPesquisa.text = "";
            endereco.editando = false;
            if (campoEndereco.activeFocus) vistaPasta.forceActiveFocus();
            janela.detalhe = {};
            if (janela.painelDetalhes) janela.arq.detalhes(-1);
        }
        function onAviso(texto) { aviso.mostrar(texto) }
        function onPedeCredenciais(alvo, titulo, utilizador) { credenciais.abrir(alvo, titulo, utilizador) }
        function onPedeRenomear() { if (janela.arq.selecao.length === 1) janela.renomearIndice = janela.arq.selecao[0] }
        function onDetalhesProntos(d) {
            janela.detalhe = d;
            if (propriedades.visible && propriedades.caminho === d.caminho) propriedades.dados = d;
        }
    }
    function novoSeparador(caminho) {
        separadores.append({ caminho: caminho || "carinae:inicio", titulo: "", icone: "" });
        irParaSeparador(separadores.count - 1);
    }
    function irParaSeparador(i) {
        if (i < 0 || i >= separadores.count) return;
        sepAtual = i;
        janela.arq.entrar(separadores.get(i).caminho);
    }
    function fecharSeparador(i) {
        if (separadores.count <= 1) { Qt.quit(); return; }
        separadores.remove(i);
        if (sepAtual >= separadores.count) sepAtual = separadores.count - 1;
        else if (i < sepAtual) sepAtual--;
        janela.arq.entrar(separadores.get(sepAtual).caminho);
    }

    // ---- atalhos de teclado (como no Explorador) ----------------------------------------------------
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+T"; onActivated: janela.novoSeparador("") }
    Shortcut { enabled: janela.ativo; sequence: "F6"; onActivated: janela.pedirDuplo() }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+W"; onActivated: janela.fecharSeparador(janela.sepAtual) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Tab"; onActivated: janela.irParaSeparador((janela.sepAtual + 1) % separadores.count) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+Tab"; onActivated: janela.irParaSeparador((janela.sepAtual - 1 + separadores.count) % separadores.count) }
    Shortcut { sequences: ["Alt+Left", "Backspace"]; enabled: janela.ativo && !campoEndereco.activeFocus && !campoPesquisa.activeFocus && janela.renomearIndice < 0
               onActivated: janela.arq.voltar() }
    Shortcut { enabled: janela.ativo; sequence: "Alt+Right"; onActivated: janela.arq.avancar() }
    Shortcut { enabled: janela.ativo; sequence: "Alt+Up"; onActivated: janela.arq.subir() }
    Shortcut { enabled: janela.ativo; sequence: "F5"; onActivated: janela.arq.recarregar() }
    Shortcut { enabled: janela.ativo; sequences: ["Ctrl+L", "Alt+D", "F4"]; onActivated: endereco.editar() }
    Shortcut { enabled: janela.ativo; sequences: ["Ctrl+F", "Ctrl+E", "F3"]; onActivated: { campoPesquisa.forceActiveFocus(); campoPesquisa.selectAll() } }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+N"; onActivated: janela.arq.novaPastaRenomear() }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+N"; onActivated: janela.arq.abrirNovaJanela ? janela.arq.abrirNovaJanela() : null }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+H"; onActivated: janela.arq.alternarOcultos() }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+C"; onActivated: janela.arq.copiarCaminho() }
    Shortcut { enabled: janela.ativo; sequence: "Alt+Return"; onActivated: propriedades.abrirPara(janela.arq.selecao.length === 1 ? janela.arq.selecao[0] : -1) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+6"; onActivated: janela.arq.definirModo("detalhes") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+2"; onActivated: janela.arq.definirModo("icones") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+3"; onActivated: janela.arq.definirModo("medios") }
    Shortcut { enabled: janela.ativo; sequences: ["Alt+P", "Ctrl+Shift+P"]; onActivated: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
    // as vistas como no Finder (Ctrl em vez de Cmd)
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+1"; onActivated: janela.mudarVista("icones") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+2"; onActivated: janela.mudarVista("lista") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+3"; onActivated: janela.mudarVista("colunas") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+4"; onActivated: janela.mudarVista("fita") }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Shift+G"; onActivated: endereco.editar() }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+Alt+S"; onActivated: janela.lateralVisivel = !janela.lateralVisivel }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+I"; onActivated: propriedades.abrirPara(janela.arq.selecao.length === 1 ? janela.arq.selecao[0] : -1) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+["; onActivated: janela.arq.voltar() }
    Shortcut { enabled: janela.ativo; sequences: ["Ctrl++", "Ctrl+="]; onActivated: janela.zoom(16) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+-"; onActivated: janela.zoom(-16) }
    Shortcut { enabled: janela.ativo; sequence: "Ctrl+]"; onActivated: janela.arq.avancar() }

    // ======================================================================================================
    // a janela: cantos redondos, barra lateral inteira à esquerda (aspeto Finder)
    // ======================================================================================================
    Rectangle {
        id: moldura
        anchors.fill: parent
        radius: janela.maximizada && !janela.duplo ? 0 : 10
        color: t.fundo
        border.width: janela.duplo && janela.ativo ? 2 : janela.maximizada ? 0 : 1
        border.color: janela.duplo && janela.ativo ? t.acento : t.moldura
        clip: true

        // ---- barra lateral, de cima a baixo (como no Finder) -----------------------------------------
        Rectangle {
            id: nav
            x: moldura.border.width; y: moldura.border.width
            width: !janela.lateralVisivel || (janela.duplo && janela.width < 760 && !janela.lateralPedida) ? 0
                   : janela.duplo ? Math.min(janela.larguraNav, 190) : janela.larguraNav
            height: parent.height - 2 * moldura.border.width
            visible: width > 0
            color: t.lateral
            topLeftRadius: moldura.radius; bottomLeftRadius: moldura.radius
            clip: true
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            // o espaço de cima arrasta a janela
            MouseArea {
                width: parent.width; height: 52
                acceptedButtons: Qt.LeftButton
                onPressed: { console.log("[documentos] arrastar (barra lateral)"); janela.startSystemMove() }
                onDoubleClicked: janela.maximizada ? janela.showNormal() : janela.showMaximized()
            }
            ListView {
                id: listaNav
                anchors.fill: parent
                anchors.topMargin: 52; anchors.bottomMargin: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: janela.navFinder
                ScrollBar.vertical: BarraRolar {}
                delegate: LinhaNav {}
            }
            // a pega para mudar a largura
            MouseArea {
                anchors.right: parent.right; width: 6; height: parent.height
                cursorShape: Qt.SizeHorCursor
                property real x0
                onPressed: (r) => x0 = r.x
                onPositionChanged: (r) => janela.larguraNav = Math.max(150, Math.min(380, janela.larguraNav + r.x - x0))
            }
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linhaLateral }
        }

        // ---- a parte da direita: barra de ferramentas, abas, conteúdo, caminho e estado ----------------
        ColumnLayout {
            id: area
            anchors.left: nav.right; anchors.right: parent.right
            anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.margins: moldura.border.width
            anchors.leftMargin: 0
            spacing: 0

            // ---- 1. barra de ferramentas unificada --------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: t.barra
                topRightRadius: moldura.radius
                topLeftRadius: nav.visible ? 0 : moldura.radius

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onPressed: { console.log("[documentos] arrastar (barra de ferramentas)"); janela.startSystemMove() }
                    onDoubleClicked: janela.maximizada ? janela.showNormal() : janela.showMaximized()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: (botoesJanela.visible ? botoesJanela.width : 0) + 16
                    spacing: 2

                    BotaoIco { nomeIco: "lateral"; dica: "Mostrar/ocultar a barra lateral (Ctrl+Alt+S)"
                               onClicado: { if (nav.width === 0 && janela.lateralVisivel) janela.lateralPedida = true; else janela.lateralVisivel = !janela.lateralVisivel } }
                    Item { width: 4 }
                    BotaoIco { nomeIco: "chevE"; ativo: janela.arq.podeVoltar; dica: "Voltar (Alt+Seta para a esquerda)"; onClicado: janela.arq.voltar() }
                    BotaoIco { nomeIco: "chevD"; ativo: janela.arq.podeAvancar; dica: "Avançar (Alt+Seta para a direita)"; onClicado: janela.arq.avancar() }
                    Item { width: 8 }

                    // o caminho em pílulas: clicar numa pílula vai para lá; clicar na da pasta atual ou no espaço
                    // livre deixa escrever o endereço; largar ficheiros numa pílula manda-os para lá
                    Item {
                        id: tituloPasta
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        Layout.minimumWidth: 80
                        clip: true
                        readonly property var todas: janela.arq.migalhas
                        // num caminho apertado ficam só as últimas pastas (a atual sempre)
                        readonly property int cabem: width < 240 ? 1 : width < 400 ? 2 : 4
                        readonly property var vistas: todas.length > cabem ? todas.slice(todas.length - cabem) : todas
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: 32; radius: 9
                            color: t.campo
                            border.width: 0.5; border.color: t.campoBorda
                        }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.IBeamCursor
                            property real px: 0
                            onPressed: (r) => { px = r.x; if (r.button === Qt.RightButton) menuCaminho.popup() }
                            onPositionChanged: (r) => { if (pressed && Math.abs(r.x - px) > 6) janela.startSystemMove() }
                            onClicked: (r) => { if (r.button === Qt.LeftButton) endereco.editar() }
                        }
                        Row {
                            id: linhaPilulas
                            x: 4; anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text { visible: tituloPasta.todas.length > tituloPasta.cabem; anchors.verticalCenter: parent.verticalCenter
                                   text: "…"; color: t.texto3; font.pixelSize: 13; leftPadding: 6; rightPadding: 4 }
                            Repeater {
                                model: tituloPasta.vistas
                                delegate: Row {
                                    id: pil
                                    required property var modelData
                                    required property int index
                                    readonly property bool ultima: index === tituloPasta.vistas.length - 1
                                    spacing: 2
                                    IcoF { visible: pil.index > 0; anchors.verticalCenter: parent.verticalCenter; nome: "chevD"; lado: 10; cor: t.texto3; espessura: 2 }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(220, txtPil.implicitWidth + 20); height: 24; radius: 6
                                        color: (largarPil.containsDrag || rPil.containsMouse) ? t.hover : pil.ultima ? t.abaAtiva : "transparent"
                                        border.width: largarPil.containsDrag ? 2 : 0; border.color: t.acento
                                        Text { id: txtPil; anchors.centerIn: parent; width: Math.min(implicitWidth, 198)
                                               text: pil.modelData.nome; elide: Text.ElideMiddle
                                               color: pil.ultima ? t.texto : t.texto2; font.pixelSize: 13
                                               font.weight: pil.ultima ? Font.DemiBold : Font.Normal }
                                        MouseArea { id: rPil; anchors.fill: parent; hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    onClicked: (r) => {
                                                        if (r.button === Qt.RightButton) menuCaminho.popup();
                                                        else if (pil.ultima) endereco.editar();
                                                        else janela.arq.entrar(pil.modelData.caminho);
                                                    } }
                                        DropArea {
                                            id: largarPil
                                            anchors.fill: parent
                                            enabled: !!pil.modelData.caminho && !pil.modelData.caminho.startsWith("carinae:")
                                            keys: ["text/uri-list"]
                                            onDropped: (d) => { janela.arq.largarPara(pil.modelData.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Item { width: 6 }

                    // as quatro vistas (Ícones, Lista, Colunas, Galeria)
                    Rectangle {
                        id: segmentos
                        visible: !janela.duplo
                        Layout.preferredWidth: 4 * 32 + 6; Layout.preferredHeight: 28
                        radius: 7
                        color: t.segFundo
                        opacity: janela.emPasta ? 1 : 0.4
                        Row {
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: [["icones", "icones", "Ícones (Ctrl+1)"], ["lista", "lista", "Lista (Ctrl+2)"],
                                        ["colunas", "colunas", "Colunas (Ctrl+3)"], ["fita", "galeria", "Galeria (Ctrl+4)"]]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool marcado: janela.vista === modelData[0]
                                    width: 32; height: 24; radius: 5
                                    color: marcado ? t.segAtivo : (rseg.containsMouse ? t.hover : "transparent")
                                    border.width: marcado && !t.e ? 0.5 : 0; border.color: Tema.rgba(0, 0, 0, 0.12)
                                    IcoF { anchors.centerIn: parent; nome: modelData[1]; lado: 16; cor: parent.marcado ? t.texto : t.texto2 }
                                    MouseArea { id: rseg; anchors.fill: parent; hoverEnabled: true; enabled: janela.emPasta
                                                onClicked: janela.mudarVista(modelData[0]) }
                                    DicaW { visible: rseg.containsMouse; text: modelData[2] }
                                }
                            }
                        }
                    }
                    Item { width: 6 }
                    BotaoIco { id: botaoOrdenar; visible: !janela.duplo; nomeIco: "ordenar"; seta: true; dica: "Ordenar"; ativo: janela.emPasta
                               onClicado: menuOrdenar.popup(botaoOrdenar, 0, botaoOrdenar.height + 4) }
                    BotaoIco { id: botaoNovo; visible: !janela.duplo; nomeIco: "novaPasta"; seta: true; dica: "Novo"; ativo: janela.emPasta && janela.arq.pagina === ""
                               onClicado: menuNovo.popup(botaoNovo, 0, botaoNovo.height + 4) }
                    Item { width: 2 }
                    BotaoIco { nomeIco: "doisPaineis"; marcado: janela.duplo; dica: janela.duplo ? "Um só painel (F6)" : "Dois painéis lado a lado (F6)"
                               visible: janela.modoEscolher === ""; onClicado: janela.pedirDuplo() }
                    BotaoIco { nomeIco: "olho"; marcado: janela.verAoClicar
                               dica: janela.verAoClicar ? "Ver o ficheiro ao clicar: ligado" : "Ver o ficheiro ao clicar: desligado"
                               visible: janela.modoEscolher === "" && !janela.duplo
                               onClicado: { janela.verAoClicar = !janela.verAoClicar; janela.verFechado = false } }
                    BotaoIco { id: botaoPontos; nomeIco: "acoes"; seta: true; dica: "Ações"
                               onClicado: menuMais.popup(botaoPontos, 0, botaoPontos.height + 4) }
                    Item { width: 6 }

                    // pesquisa
                    Rectangle {
                        Layout.preferredWidth: campoPesquisa.activeFocus || campoPesquisa.text ? Math.min(260, area.width * 0.26) : janela.duplo ? 110 : Math.min(180, area.width * 0.2)
                        Layout.preferredHeight: 28
                        radius: 7
                        color: t.campo
                        border.width: campoPesquisa.activeFocus ? 2 : 0.5
                        border.color: campoPesquisa.activeFocus ? t.acentoAnel : t.campoBorda
                        IcoF { id: lupa; x: 8; anchors.verticalCenter: parent.verticalCenter; nome: "pesquisa"; lado: 14; cor: t.texto3 }
                        TextInput {
                            id: campoPesquisa
                            anchors.left: lupa.right; anchors.leftMargin: 6
                            anchors.right: limparPesq.left; anchors.rightMargin: 4
                            anchors.top: parent.top; anchors.bottom: parent.bottom
                            verticalAlignment: TextInput.AlignVCenter
                            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
                            font.pixelSize: 13; font.family: t.letra
                            clip: true
                            onTextEdited: if (janela.arq.pagina === "") janela.arq.filtrar(text)
                            onAccepted: janela.arq.pesquisar(text)
                            Keys.onEscapePressed: { text = ""; janela.arq.filtrar(""); focus = false }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !parent.text
                                text: "Pesquisar"
                                color: t.texto3; font.pixelSize: 13
                                elide: Text.ElideRight; width: parent.width
                            }
                        }
                        Rectangle {
                            id: limparPesq
                            anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                            width: campoPesquisa.text ? 16 : 0; height: 16; radius: 8
                            visible: width > 0
                            color: t.texto3
                            IcoF { anchors.centerIn: parent; nome: "x"; lado: 10; cor: t.campo; espessura: 2.4 }
                            MouseArea { anchors.fill: parent; onClicked: { campoPesquisa.text = ""; janela.arq.filtrar("") } }
                        }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }

                // os botões da janela: as caixinhas do CarinaeOS, iguais às de todas as janelas (à direita)
                Row {
                    id: botoesJanela
                    visible: janela.mostrarBotoes
                    z: 20
                    anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    BotaoJanela { nomeIco: "minimizar"; onClicado: { console.log("[documentos] minimizar"); janela.showMinimized() } }
                    BotaoJanela { nomeIco: janela.maximizada ? "restaurar" : "maximizar"
                                  onClicado: { console.log("[documentos] maximizar"); janela.maximizada ? janela.showNormal() : janela.showMaximized() } }
                    BotaoJanela { nomeIco: "fechar"; fecho: true; onClicado: { console.log("[documentos] fechar"); janela.close() } }
                }

                // "Ir para a pasta" (Ctrl+L / Ctrl+Shift+G): um campo por cima da barra
                Rectangle {
                    id: endereco
                    property bool editando: false
                    function editar() {
                        editando = true;
                        campoEndereco.text = janela.fmtCaminho(janela.arq.caminho);
                        campoEndereco.forceActiveFocus();
                        campoEndereco.selectAll();
                    }
                    visible: editando
                    anchors.verticalCenter: parent.verticalCenter
                    x: tituloPasta.x + 10
                    width: Math.max(280, tituloPasta.width); height: 32
                    radius: 8
                    color: t.campo
                    border.width: 2; border.color: t.acentoAnel
                    z: 10
                    Text { id: irPara; x: 12; anchors.verticalCenter: parent.verticalCenter; text: "Ir para:"; color: t.texto3; font.pixelSize: 13 }
                    TextInput {
                        id: campoEndereco
                        anchors.left: irPara.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.top: parent.top; anchors.bottom: parent.bottom
                        verticalAlignment: TextInput.AlignVCenter
                        color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
                        font.pixelSize: 13; font.family: t.letra
                        clip: true
                        onAccepted: { endereco.editando = false; janela.arq.entrar(text) }
                        onActiveFocusChanged: if (!activeFocus) endereco.editando = false
                        Keys.onEscapePressed: { endereco.editando = false; focus = false }
                    }
                }
            }

            // ---- 2. abas (só aparecem com mais de uma, como no Finder) --------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                visible: janela.modoEscolher === ""
                color: t.abas
                Row {
                    id: linhaSeparadores
                    anchors.left: parent.left; anchors.right: parent.right; anchors.rightMargin: 34
                    height: parent.height
                    Repeater {
                        model: separadores
                        delegate: Rectangle {
                            id: sep
                            required property int index
                            required property string titulo
                            required property string icone
                            readonly property bool atual: index === janela.sepAtual
                            width: Math.min(210, linhaSeparadores.width / Math.max(1, separadores.count))
                            height: linhaSeparadores.height
                            color: atual ? t.abaAtiva : (ratoSep.containsMouse ? t.hover : "transparent")
                            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha; visible: !sep.atual }
                            MouseArea {
                                id: ratoSep
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onClicked: (r) => { if (r.button === Qt.MiddleButton) janela.fecharSeparador(sep.index); else janela.irParaSeparador(sep.index) }
                            }
                            Rectangle {   // o × à direita, sempre à vista
                                x: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                                width: 18; height: 18; radius: 4
                                visible: separadores.count > 1
                                color: ratoX.containsMouse ? t.hover : "transparent"
                                IcoF { anchors.centerIn: parent; nome: "x"; lado: 11; cor: t.texto2 }
                                MouseArea { id: ratoX; anchors.fill: parent; hoverEnabled: true; onClicked: janela.fecharSeparador(sep.index) }
                            }
                            Rectangle { visible: sep.atual; anchors.top: parent.top; width: parent.width; height: 2; color: t.acento }
                            Row {
                                x: 12; anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, parent.width - 42)
                                spacing: 6
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14; height: 14; sourceSize: Qt.size(28, 28)
                                    source: sep.icone ? "image://icones/" + sep.icone : ""
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, Math.min(210, linhaSeparadores.width / Math.max(1, separadores.count)) - 62)
                                    text: sep.titulo
                                    color: sep.atual ? t.texto : t.texto2; font.pixelSize: 12
                                    font.weight: sep.atual ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    id: maisAba
                    x: Math.min(parent.width - 30, separadores.count * Math.min(210, linhaSeparadores.width / Math.max(1, separadores.count)))
                    width: 30; height: parent.height
                    color: ratoMais.containsMouse ? t.hover : "transparent"
                    Rectangle { width: 1; height: parent.height; color: t.linha }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
                    IcoF { anchors.centerIn: parent; nome: "mais"; lado: 14; cor: t.texto2 }
                    MouseArea { id: ratoMais; anchors.fill: parent; hoverEnabled: true; onClicked: janela.novoSeparador("") }
                }
            }

            // ---- 3. conteúdo | pré-visualização ---------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: t.fundo

                Item {
                    id: conteudo
                    anchors.left: parent.left; anchors.right: janela.itemVer ? painelVer.left : painelDir.left
                    anchors.top: parent.top; anchors.bottom: parent.bottom
                    clip: true

                    // páginas especiais (Início, Este computador, Rede, servidor)
                    Loader {
                        anchors.fill: parent
                        active: !janela.emPasta
                        visible: active
                        sourceComponent: janela.arq.pagina === "inicio" ? paginaInicio
                                       : janela.arq.pagina === "computador" ? paginaComputador
                                       : janela.arq.pagina === "rede" ? paginaRede
                                       : janela.arq.pagina === "servidor" ? paginaServidor : null
                    }

                    // ===== COFRE ABERTO: visual próprio, tempo aberto, separadores e «Fechar o Cofre» =====
                    Rectangle {
                        id: faixaCofre
                        readonly property var c: janela.arq.cofre || ({})
                        readonly property bool mostrar: !!c.aqui && janela.modoEscolher === ""
                        property int minutos: 0
                        property int faltam: 0          // minutos até fechar sozinho (0 = não fecha sozinho)
                        function contar() {
                            minutos = c.desde ? Math.floor((Date.now() / 1000 - c.desde) / 60) : 0
                            faltam = c.fechaEm ? Math.max(1, Math.ceil((c.fechaEm - Date.now() / 1000) / 60)) : 0
                        }
                        onCChanged: contar()
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                        height: mostrar ? colCofre.implicitHeight + 20 : 0
                        visible: mostrar
                        color: t.e ? Tema.c("#2a2416") : Tema.c("#fff4d6")
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Tema.c("#d9a521") }
                        Timer { interval: 20000; repeat: true; triggeredOnStart: true; running: faixaCofre.mostrar
                                onTriggered: faixaCofre.contar() }
                        Column {
                            id: colCofre
                            x: 16; y: 10; width: parent.width - 32
                            spacing: 8
                            Item {
                                width: parent.width; height: Math.max(tituloCofre.implicitHeight, btFecharCofre.height)
                                Row {
                                    id: tituloCofre
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 10
                                    IcoF { nome: "cadeado"; lado: 22; cor: Tema.c("#d9a521"); anchors.verticalCenter: parent.verticalCenter }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text { text: "Cofre aberto"; color: t.e ? Tema.c("#f2c14e") : Tema.c("#7a5800")
                                               font.pixelSize: 15; font.weight: Font.Bold }
                                        Text { color: t.texto3; font.pixelSize: 12
                                               text: (faixaCofre.minutos < 1 ? "aberto agora" : "aberto há " + (faixaCofre.minutos < 60
                                                      ? faixaCofre.minutos + " min" : Math.floor(faixaCofre.minutos / 60) + " h " + (faixaCofre.minutos % 60) + " min"))
                                                     + ((faixaCofre.c.abertos || 0) > 0 ? "  ·  " + faixaCofre.c.abertos + " em uso" : "")
                                                     + (faixaCofre.faltam > 0 ? "  ·  fecha sozinho daqui a " + faixaCofre.faltam + " min" : "")
                                                     + "  ·  o que abrir aqui fecha e volta a trancar ao fechar o Cofre" }
                                    }
                                }
                                Rectangle {
                                    id: btFecharCofre
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    width: txtFecharCofre.implicitWidth + 28; height: 34; radius: 17
                                    color: maFecharCofre.pressed ? Qt.darker(Tema.c("#d9a521"), 1.2) : Tema.c("#d9a521")
                                    Text { id: txtFecharCofre; anchors.centerIn: parent; text: "Fechar o Cofre"
                                           color: "#1d1b24"; font.pixelSize: 13; font.weight: Font.Bold }
                                    MouseArea { id: maFecharCofre; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: janela.arq.fecharCofre() }
                                }
                            }
                            Flow {
                              width: parent.width; spacing: 18
                              Row {
                                spacing: 6
                                Repeater {
                                    model: [["ficheiros", "Ficheiros e pastas"], ["apps", "Apps"], ["web", "Páginas web"]]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool sel: janela.abaCofre === modelData[0]
                                        width: txtAba.implicitWidth + 24; height: 28; radius: 14
                                        color: sel ? Tema.c("#d9a521") : (maAba.containsMouse ? t.hover : "transparent")
                                        border.width: sel ? 0 : 1; border.color: t.e ? Tema.c("#5a4a20") : Tema.c("#e8cf8a")
                                        Text { id: txtAba; anchors.centerIn: parent; text: parent.modelData[1]
                                               color: parent.sel ? "#1d1b24" : t.texto; font.pixelSize: 12; font.weight: parent.sel ? Font.DemiBold : Font.Normal }
                                        MouseArea { id: maAba; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: janela.abaCofre = parent.modelData[0] }
                                    }
                                }
                              }
                              // fechar sozinho: Sim/Não e o tempo (conta desde que o Cofre abriu); bloquear o ecrã ou suspender fecha sempre
                              Row {
                                id: linhaSozinho
                                spacing: 6
                                readonly property bool sim: !!faixaCofre.c.fecharSozinho
                                Text { text: "Fechar sozinho"; color: t.texto2; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter
                                       MouseArea { id: maDicaSozinho; anchors.fill: parent; hoverEnabled: true }
                                       DicaW { visible: maDicaSozinho.containsMouse
                                               text: "Conta desde que o Cofre abriu. Bloquear o ecrã ou suspender o computador fecha-o sempre." } }
                                ChipCofre { texto: "Sim"; sel: linhaSozinho.sim; onClicado: janela.arq.cofreFecharSozinho(true) }
                                ChipCofre { texto: "Não"; sel: !linhaSozinho.sim; onClicado: janela.arq.cofreFecharSozinho(false) }
                                Item { width: 6; height: 1 }
                                Repeater {
                                    model: [[10, "10 min"], [30, "30 min"], [60, "1 h"]]
                                    delegate: ChipCofre {
                                        required property var modelData
                                        texto: modelData[1]; ativo: linhaSozinho.sim
                                        sel: linhaSozinho.sim && faixaCofre.c.minutos === modelData[0]
                                        onClicado: janela.arq.cofreMinutos(modelData[0])
                                    }
                                }
                              }
                            }
                        }
                        Connections { target: janela.arq; function onCaminhoMudou() { if (!(janela.arq.cofre || {}).aqui) janela.abaCofre = "ficheiros" } }
                    }
                    // Cofre → Apps (as trancadas no Cadeado) e Páginas web (nome + endereço, bloqueadas no Escudo)
                    Rectangle {
                        id: vistaCofre
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: faixaCofre.bottom; anchors.bottom: parent.bottom
                        visible: faixaCofre.mostrar && janela.abaCofre !== "ficheiros"
                        z: 5; color: t.fundo
                        readonly property bool apps: janela.abaCofre === "apps"
                        // ---- adicionar página ----
                        Rectangle {
                            id: formWeb
                            visible: !vistaCofre.apps
                            x: 16; y: 14; width: parent.width - 32; height: visible ? colForm.implicitHeight + 24 : 0
                            radius: 10; color: t.e ? Tema.c("#26231c") : Tema.c("#fffaf0")
                            border.width: 1; border.color: t.e ? Tema.c("#4a3f22") : Tema.c("#ecd9a8")
                            Column {
                                id: colForm
                                x: 12; y: 12; width: parent.width - 24; spacing: 8
                                Text { text: "Adicionar página ao Cofre"; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Text { width: parent.width; wrapMode: Text.WordWrap; color: t.texto3; font.pixelSize: 12
                                       text: "Fica logo bloqueada no Escudo de DNS para todo o computador e só abre aqui, no Cofre. Para voltar a abrir fora, tire-a do Cofre (pede a senha)." }
                                Row {
                                    width: parent.width; spacing: 8
                                    CampoW { id: campoNomeWeb; width: (parent.width - btAddWeb.width - 16) * 0.35; dica: "Nome (ex.: Banco)" }
                                    CampoW { id: campoUrlWeb; width: (parent.width - btAddWeb.width - 16) * 0.65; dica: "Endereço (ex.: www.meubanco.pt)"
                                             onAceite: btAddWeb.adicionar() }
                                    Rectangle {
                                        id: btAddWeb
                                        width: txtAddWeb.implicitWidth + 24; height: 32; radius: 16
                                        color: campoUrlWeb.text.trim() ? Tema.c("#d9a521") : (t.e ? "#3a3a3e" : "#d7d7dc")
                                        function adicionar() {
                                            if (!campoUrlWeb.text.trim()) return;
                                            janela.arq.cofreWebAdicionar(campoNomeWeb.text, campoUrlWeb.text);
                                            campoNomeWeb.text = ""; campoUrlWeb.text = "";
                                        }
                                        Text { id: txtAddWeb; anchors.centerIn: parent; text: "Adicionar e bloquear"; color: "#1d1b24"
                                               font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: btAddWeb.adicionar() }
                                    }
                                }
                            }
                        }
                        ListView {
                            id: listaCofre
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: rodapeCofre.top
                            anchors.top: formWeb.bottom; anchors.margins: 12
                            clip: true; spacing: 4
                            model: vistaCofre.visible ? (vistaCofre.apps ? janela.arq.cofreApps : janela.arq.cofreWeb) : []
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                            delegate: Rectangle {
                                id: lc
                                required property var modelData
                                required property int index
                                width: ListView.view.width; height: 54; radius: 8
                                color: maLc.containsMouse ? t.hover : "transparent"
                                MouseArea { id: maLc; anchors.fill: parent; hoverEnabled: true
                                            onDoubleClicked: vistaCofre.apps ? janela.arq.cofreAbrirApp(lc.modelData.id) : janela.arq.cofreWebAbrir(lc.index) }
                                Rectangle {
                                    id: icLc
                                    x: 10; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 8
                                    color: t.e ? Tema.c("#33302a") : Tema.c("#f3efe4")
                                    Image { anchors.centerIn: parent; width: 26; height: 26; sourceSize: Qt.size(52, 52); smooth: true
                                            visible: vistaCofre.apps && !!lc.modelData.imagem; source: vistaCofre.apps ? (lc.modelData.imagem || "") : "" }
                                    IcoF { anchors.centerIn: parent; visible: !vistaCofre.apps; nome: "globo"; lado: 20; cor: Tema.c("#d9a521") }
                                }
                                Column {
                                    anchors.left: icLc.right; anchors.leftMargin: 12; anchors.right: botoesLc.left; anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                    Text { width: parent.width; elide: Text.ElideRight; text: lc.modelData.nome || ""
                                           color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { width: parent.width; elide: lc.modelData.horarioTexto ? Text.ElideRight : Text.ElideMiddle
                                           color: lc.modelData.livreAgora ? Tema.c("#3fa86b") : t.texto3; font.pixelSize: 12
                                           text: vistaCofre.apps ? (lc.modelData.site ? lc.modelData.site : "App trancada: pede senha para abrir")
                                                 : lc.modelData.horarioTexto
                                                   ? (lc.modelData.livreAgora ? "Livre agora · " : "Bloqueada agora · ") + lc.modelData.horarioTexto + "   ·   " + lc.modelData.url
                                                   : lc.modelData.url + (lc.modelData.escudo !== false ? "   ·   bloqueada no Escudo" : "") }
                                }
                                Row {
                                    id: botoesLc
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    BotaoTexto { texto: "Abrir no Cofre"
                                                 onClicado: vistaCofre.apps ? janela.arq.cofreAbrirApp(lc.modelData.id) : janela.arq.cofreWebAbrir(lc.index) }
                                    BotaoTexto { visible: !vistaCofre.apps; texto: lc.modelData.horarioTexto ? "Horário" : "Horário…"
                                                 marcado: !!lc.modelData.horarioTexto; onClicado: dlgHorario.abrir(lc.index, lc.modelData) }
                                    BotaoTexto { visible: !vistaCofre.apps; texto: "Tirar do Cofre"; onClicado: janela.arq.cofreWebTirar(lc.index) }
                                }
                            }
                        }
                        Text {
                            anchors.centerIn: listaCofre; visible: listaCofre.count === 0
                            width: Math.min(parent.width - 60, 440); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                            color: t.texto3; font.pixelSize: 13
                            text: vistaCofre.apps ? "Ainda não há apps trancadas. Escolha em «Escolher apps trancadas…»."
                                                  : "Ainda não há páginas no Cofre. Adicione uma em cima."
                        }
                        // horário de acesso de uma página: nessas horas abre em qualquer navegador; fora delas, só no Cofre
                        DialogoW {
                            id: dlgHorario
                            property int indice: -1
                            property string nome: ""
                            property var dias: [0, 1, 2, 3, 4, 5, 6]
                            width: 440
                            function abrir(i, p) {
                                indice = i; nome = p.nome || ""
                                campoAbre.text = p.abre || "18:00"; campoFecha.text = p.fecha || "20:00"
                                dias = (p.dias && p.dias.length) ? p.dias.slice() : [0, 1, 2, 3, 4, 5, 6]
                                open()
                            }
                            function alternar(d) {
                                var n = dias.slice(), k = n.indexOf(d)
                                if (k >= 0) n.splice(k, 1); else n.push(d)
                                dias = n
                            }
                            contentItem: Column {
                                padding: 20; spacing: 14
                                Text { text: "Horário de acesso — " + dlgHorario.nome; color: t.texto; font.pixelSize: 15; font.weight: Font.DemiBold
                                       width: 400; elide: Text.ElideRight }
                                Text { width: 400; wrapMode: Text.WordWrap; color: t.texto3; font.pixelSize: 12
                                       text: "Nestas horas a página abre em qualquer navegador. Fora delas fica bloqueada no Escudo e só abre aqui, no Cofre." }
                                Row {
                                    spacing: 10
                                    Text { text: "Abre às"; color: t.texto; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    CampoW { id: campoAbre; width: 76; dica: "18:00" }
                                    Text { text: "fecha às"; color: t.texto; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                                    CampoW { id: campoFecha; width: 76; dica: "20:00" }
                                }
                                Row {
                                    spacing: 5
                                    Repeater {
                                        model: ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
                                        delegate: ChipCofre {
                                            required property var modelData
                                            required property int index
                                            texto: modelData; sel: dlgHorario.dias.indexOf(index) >= 0
                                            onClicado: dlgHorario.alternar(index)
                                        }
                                    }
                                }
                                Item {
                                    width: 400; height: 32
                                    BotaoW { texto: "Sem horário"; anchors.left: parent.left
                                             onClicado: { janela.arq.cofreWebHorario(dlgHorario.indice, "", "", []); dlgHorario.close() } }
                                    Row {
                                        anchors.right: parent.right; spacing: 8
                                        BotaoW { texto: "Cancelar"; onClicado: dlgHorario.close() }
                                        BotaoW { texto: "Guardar"; destaque: true
                                                 onClicado: { janela.arq.cofreWebHorario(dlgHorario.indice, campoAbre.text, campoFecha.text, dlgHorario.dias); dlgHorario.close() } }
                                    }
                                }
                            }
                        }
                        Item {
                            id: rodapeCofre
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: vistaCofre.apps ? 52 : 0; visible: vistaCofre.apps
                            Text { anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                   width: parent.width - btEscolherApps.width - 48; elide: Text.ElideRight
                                   color: t.texto3; font.pixelSize: 12
                                   text: "Abertas daqui, fecham com o Cofre. Por fora (Dock, lançador) pedem a senha e ficam abertas até as fechar." }
                            BotaoTexto { id: btEscolherApps; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                         texto: "Escolher apps trancadas…"; onClicado: janela.arq.cofreEscolherApps() }
                        }
                    }

                    // «O que mudou?» (numa pasta) e a explicação da Entrada: uma faixa por cima da lista
                    Rectangle {
                        id: faixaTempo
                        readonly property var m: janela.arq.mudancas || ({})
                        readonly property bool naEntrada: janela.arq.pagina === "entrada"
                        readonly property bool mostrar: janela.emPasta && janela.modoEscolher === "" && janela.arq.tempoLigado
                                                        && (naEntrada || (janela.arq.pagina === "" && (m.total || 0) > 0))
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: faixaCofre.bottom
                        // estreito (janela pequena ou pré-visualização aberta): os botões vão para baixo da lista
                        readonly property bool apertado: botoesTempo.width + 220 > width
                        height: !mostrar ? 0 : apertado ? colTempo.implicitHeight + botoesTempo.height + 20
                                                        : Math.max(colTempo.implicitHeight, botoesTempo.height) + 16
                        visible: mostrar
                        color: t.e ? Tema.rgba(0.61, 0.48, 1, 0.10) : Tema.rgba(0.43, 0.29, 0.88, 0.06)
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
                        Column {
                            id: colTempo
                            x: 16; y: 8
                            width: parent.width - 32          // a lista usa a largura toda; o título deixa lugar aos botões
                            spacing: 2
                            Text {
                                width: faixaTempo.apertado ? parent.width : parent.width - botoesTempo.width - 8; elide: Text.ElideRight
                                text: faixaTempo.naEntrada
                                      ? ((janela.arq.dadosPagina.total || 0) > 0
                                         ? "O que chegou e ainda não arrumou (" + (janela.arq.dadosPagina.fontes || []).map(f => f.nome).join(", ") + ")"
                                         : "Está tudo arrumado.")
                                      : (faixaTempo.m.texto || "")
                                color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold
                            }
                            Text {
                                width: faixaTempo.apertado ? parent.width : parent.width - botoesTempo.width - 8; elide: Text.ElideRight
                                visible: faixaTempo.naEntrada
                                text: "Abra, arraste para uma pasta ou apague como sempre. «Feito» tira daqui sem apagar nada."
                                color: t.texto3; font.pixelSize: 12
                            }
                            // «O que mudou?»: uma linha por ficheiro — nome, de onde/para onde, dia e hora
                            Flickable {
                                id: listaMud
                                readonly property var itens: faixaTempo.naEntrada ? [] : (faixaTempo.m.lista || [])
                                property bool tudo: false
                                visible: itens.length > 0
                                width: parent.width
                                height: Math.min(contentHeight, tudo ? 260 : 4 * 22)
                                contentHeight: colMud.implicitHeight
                                clip: true; boundsBehavior: Flickable.StopAtBounds
                                interactive: tudo
                                ScrollBar.vertical: ScrollBar { policy: listaMud.tudo && listaMud.contentHeight > listaMud.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
                                Connections { target: janela.arq; function onCaminhoMudou() { listaMud.tudo = false } }
                                Column {
                                    id: colMud
                                    width: listaMud.width - 12
                                    Repeater {
                                        model: listaMud.itens
                                        delegate: Row {
                                            id: lm
                                            required property var modelData
                                            height: 22; spacing: 8
                                            Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                                        color: lm.modelData.tipo === "saiu" ? Tema.c("#8a8a94") : janela.corMudanca(lm.modelData.tipo) }
                                            Text { text: lm.modelData.nome; color: t.texto; font.pixelSize: 12; font.weight: Font.DemiBold
                                                   elide: Text.ElideMiddle; width: Math.min(implicitWidth, colMud.width * 0.45)
                                                   anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: lm.modelData.texto; color: t.texto3; font.pixelSize: 12; elide: Text.ElideRight
                                                   width: colMud.width - 16 - Math.min(colMud.width * 0.45, 400) - 8
                                                   anchors.verticalCenter: parent.verticalCenter }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: !faixaTempo.naEntrada && (faixaTempo.m.lista || []).length > 4
                                text: listaMud.tudo ? "Mostrar menos" : "Ver todos (" + (faixaTempo.m.lista || []).length + ")"
                                color: t.acento; font.pixelSize: 12
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: listaMud.tudo = !listaMud.tudo }
                            }
                        }
                        Row {
                            id: botoesTempo
                            anchors.right: parent.right; anchors.rightMargin: 10
                            y: faixaTempo.apertado ? colTempo.y + colTempo.implicitHeight + 6 : 4
                            spacing: 4
                            BotaoTexto {
                                visible: !faixaTempo.naEntrada && ((faixaTempo.m.novos || 0) + (faixaTempo.m.alterados || 0) + (faixaTempo.m.renomeados || 0)) > 0
                                texto: faixaTempo.m.soMudancas ? "Mostrar tudo" : "Mostrar só estes"
                                onClicado: janela.arq.mostrarSoMudancas(!faixaTempo.m.soMudancas)
                            }
                            BotaoTexto {
                                visible: !faixaTempo.naEntrada
                                texto: "Marcar como visto"
                                onClicado: janela.arq.marcarVisto()
                            }
                            BotaoTexto {
                                visible: faixaTempo.naEntrada && janela.arq.selecao.length > 0
                                texto: "Feito (" + janela.arq.selecao.length + ")"
                                onClicado: janela.arq.entradaFeitoSelecao()
                            }
                            BotaoTexto {
                                visible: faixaTempo.naEntrada && (janela.arq.dadosPagina.total || 0) > 0 && !janela.verHistorico
                                texto: "Tudo feito"
                                onClicado: janela.arq.entradaTudoFeito()
                            }
                            BotaoTexto {
                                visible: faixaTempo.naEntrada
                                texto: janela.verHistorico ? "Voltar à Entrada" : "Histórico"
                                onClicado: janela.verHistorico = !janela.verHistorico
                            }
                        }
                    }

                    // Entrada → Histórico: o que saiu da Entrada, de onde veio, para onde foi, data e hora
                    Rectangle {
                        id: historicoEntrada
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: faixaTempo.bottom; anchors.bottom: parent.bottom
                        visible: janela.verHistorico && janela.arq.pagina === "entrada"
                        z: 5
                        color: t.fundo
                        onVisibleChanged: if (!visible && janela.arq.pagina !== "entrada") janela.verHistorico = false
                        Connections { target: janela.arq; function onCaminhoMudou() { if (janela.arq.pagina !== "entrada") janela.verHistorico = false } }
                        Text {
                            anchors.centerIn: parent
                            visible: listaHist.count === 0
                            text: "Ainda não saiu nada da Entrada.\nO que transferir, copiar, marcar como feito ou apagar fica registado aqui."
                            horizontalAlignment: Text.AlignHCenter
                            color: t.texto3; font.pixelSize: 13
                        }
                        ListView {
                            id: listaHist
                            anchors.fill: parent; anchors.margins: 8
                            clip: true
                            model: historicoEntrada.visible ? janela.arq.entradaHistorico : []
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                            section.property: "data"
                            section.delegate: Text {
                                required property string section
                                width: ListView.view.width; height: 30
                                leftPadding: 10; verticalAlignment: Text.AlignBottom; bottomPadding: 4
                                text: section; color: t.texto3; font.pixelSize: 12; font.weight: Font.DemiBold
                            }
                            footer: Item {
                                width: ListView.view.width; height: listaHist.count > 0 ? 44 : 0
                                BotaoTexto { visible: listaHist.count > 0; anchors.centerIn: parent; texto: "Limpar o histórico"
                                             onClicado: janela.arq.limparHistoricoEntrada() }
                            }
                            delegate: Rectangle {
                                id: lh
                                required property var modelData
                                width: ListView.view.width; height: 48; radius: 8
                                color: maH.containsMouse && lh.modelData.existe ? t.hover : "transparent"
                                Text {
                                    id: horaH
                                    x: 10; anchors.verticalCenter: parent.verticalCenter; width: 46
                                    text: lh.modelData.hora; color: t.texto3; font.pixelSize: 12
                                }
                                Column {
                                    anchors.left: horaH.right; anchors.right: acaoH.left; anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Text { width: parent.width; elide: Text.ElideMiddle; text: lh.modelData.nome
                                           color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { width: parent.width; elide: Text.ElideMiddle
                                           text: lh.modelData.para && lh.modelData.para !== lh.modelData.de
                                                 ? lh.modelData.de + "  →  " + lh.modelData.para : lh.modelData.de
                                           color: t.texto3; font.pixelSize: 12 }
                                }
                                Rectangle {
                                    id: acaoH
                                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: txtAcaoH.implicitWidth + 16; height: 22; radius: 11
                                    color: lh.modelData.acao === "Transferido" ? t.acento
                                         : lh.modelData.acao === "Copiado" ? Tema.c("#3b82c4")
                                         : (lh.modelData.acao || "").indexOf("Feito") === 0 ? Tema.c("#2f9e6a") : Tema.c("#8a8a94")
                                    Text { id: txtAcaoH; anchors.centerIn: parent; text: lh.modelData.acao
                                           color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
                                }
                                MouseArea {
                                    id: maH; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: lh.modelData.existe ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    // clicar leva ao sítio onde o ficheiro está agora (no outro painel, se houver dois)
                                    onClicked: {
                                        if (!lh.modelData.existe) return;
                                        const c = lh.modelData.caminho, pasta = c.substring(0, c.lastIndexOf("/")) || "/", nome = c.substring(c.lastIndexOf("/") + 1);
                                        const outro = janela.win && janela.win.duplo && janela.win.b && janela.win.b !== janela.arq ? janela.win.b : janela.arq;
                                        outro.entrar(pasta); outro.selecionarPorNome(nome);
                                    }
                                }
                            }
                        }
                    }

                    // a pasta: Ícones / Lista / Colunas / Galeria
                    Item {
                        id: vistaPasta
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: faixaTempo.bottom; anchors.bottom: parent.bottom
                        visible: janela.emPasta
                        focus: true

                        Keys.onPressed: (ev) => {
                            const n = janela.itensJs.length;
                            const atual = janela.arq.selecao.length ? janela.arq.selecao[janela.arq.selecao.length - 1] : -1;
                            const v = janela.vista;
                            const colunasGrelha = v === "icones" ? Math.max(1, Math.floor(grelha.width / grelha.cellWidth)) : 1;
                            let novo = -1;
                            if (ev.key === Qt.Key_Space && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                                if (atual >= 0) rapida.abrirPara(atual); ev.accepted = true; return;
                            }
                            if (v === "colunas" && ev.key === Qt.Key_Left) {
                                const nome = janela.arq.titulo;
                                if (vistaColunas.anteriores.length) { janela.arq.subir(); janela.arq.selecionarPorNome(nome); }
                                ev.accepted = true; return;
                            }
                            if (v === "colunas" && ev.key === Qt.Key_Right) {
                                if (janela.selecionado && janela.selecionado.pasta) { janela.arq.abrir(atual); if (janela.itensJs.length) janela.arq.selecionar(0, false); }
                                ev.accepted = true; return;
                            }
                            if (ev.key === Qt.Key_Down) {
                                if (ev.modifiers & Qt.ControlModifier) { if (janela.arq.selecao.length === 1) janela.abrirItem(atual); ev.accepted = true; return; }
                                novo = v === "fita" ? Math.min(n - 1, atual + 1) : Math.min(n - 1, atual + colunasGrelha);
                            }
                            else if (ev.key === Qt.Key_Up) {
                                if (ev.modifiers & Qt.ControlModifier) { janela.arq.subir(); ev.accepted = true; return; }
                                novo = v === "fita" ? Math.max(0, atual - 1) : Math.max(0, atual - colunasGrelha);
                            }
                            else if (ev.key === Qt.Key_Right && (v === "icones" || v === "fita")) novo = Math.min(n - 1, atual + 1);
                            else if (ev.key === Qt.Key_Left && (v === "icones" || v === "fita")) novo = Math.max(0, atual - 1);
                            else if (ev.key === Qt.Key_Home) novo = 0;
                            else if (ev.key === Qt.Key_End) novo = n - 1;
                            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                                // no Finder o Enter muda o nome; aqui fica como antes (abre) e o F2 muda o nome
                                if (janela.arq.selecao.length === 1) janela.abrirItem(atual); ev.accepted = true; return;
                            }
                            else if (ev.key === Qt.Key_Delete || (ev.key === Qt.Key_Backspace && ev.modifiers & Qt.ControlModifier)) {
                                janela.apagar(ev.modifiers & Qt.ShiftModifier); ev.accepted = true; return;
                            }
                            else if (ev.key === Qt.Key_F2) { if (janela.arq.selecao.length === 1) janela.renomearIndice = atual; ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Copy)) { janela.arq.copiarSelecao(false); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Cut)) { janela.arq.copiarSelecao(true); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.Paste)) { janela.arq.colar(); ev.accepted = true; return; }
                            else if (ev.matches(StandardKey.SelectAll)) { janela.arq.selecionarTudo(); ev.accepted = true; return; }
                            else if (ev.text && ev.text.length === 1 && ev.text > " " && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                                // escrever salta para o primeiro nome com essa letra
                                const l = ev.text.toLowerCase();
                                for (let k = 1; k <= n; k++) { const j = (atual + k) % n; if (janela.itensJs[j].nome.toLowerCase().startsWith(l)) { novo = j; break; } }
                            }
                            if (novo >= 0 && n) {
                                if (ev.modifiers & Qt.ShiftModifier && janela.ancora >= 0) janela.arq.selecionarIntervalo(janela.ancora, novo);
                                else { janela.arq.selecionar(novo, false); janela.ancora = novo; }
                                janela.mostrarIndice(novo);
                                janela.mostrarDetalhesPainel();
                                if (rapida.visible) rapida.abrirPara(novo);
                                ev.accepted = true;
                            }
                        }

                        // largar ficheiros vindos de fora (ou de outro separador)
                        DropArea {
                            anchors.fill: parent
                            keys: ["text/uri-list"]
                            onDropped: (d) => {
                                if (!d.hasUrls) return;
                                janela.arq.largarAqui(d.urls.map(u => u.toString()).join("\n"), d.source !== null && d.action === Qt.MoveAction);
                                d.acceptProposedAction();
                            }
                        }

                        // clique no vazio: tira a seleção; botão direito: menu do fundo; arrastar no vazio: um
                        // retângulo que seleciona os ficheiros que apanha (com Ctrl junta-os aos que já estavam).
                        // Fica por cima das vistas Lista e Ícones; um clique num ficheiro, no cabeçalho ou nas barras
                        // de rolar passa para baixo (mouse.accepted = false), e a roda do rato também.
                        MouseArea {
                            id: laco
                            anchors.fill: parent
                            z: 5
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            readonly property bool naLista: lista.visible
                            readonly property var vista: naLista ? lista : grelha
                            readonly property bool ativo: lista.visible || grelha.visible
                            property real cx0: 0; property real cy0: 0     // onde começou, nas coordenadas do conteúdo
                            property real mx: 0; property real my: 0       // onde está o rato (na vista)
                            property bool lacando: false
                            property var base: []
                            function conteudo(x, y) {   // de coordenadas deste MouseArea para as do conteúdo da vista
                                const v = vista;
                                return Qt.point(x - v.x + v.contentX - v.originX, y - v.y + v.contentY - v.originY);
                            }
                            function itemEm(x, y) {
                                const v = vista;
                                return v.indexAt(x - v.x + v.contentX, y - v.y + v.contentY);
                            }
                            function atualizar() {
                                const v = vista, a = laco.conteudo(mx, my);
                                const x1 = Math.min(cx0, a.x), x2 = Math.max(cx0, a.x), y1 = Math.min(cy0, a.y), y2 = Math.max(cy0, a.y);
                                const r = base.slice();
                                const n = janela.itensJs.length;
                                if (naLista) {
                                    const h = 24;
                                    for (let i = Math.max(0, Math.floor(y1 / h)); i < n && i * h < y2; i++) if (r.indexOf(i) === -1) r.push(i);
                                } else {
                                    const cols = Math.max(1, Math.floor(v.width / v.cellWidth));
                                    for (let i = 0; i < n; i++) {
                                        const ix = (i % cols) * v.cellWidth + 8, iy = Math.floor(i / cols) * v.cellHeight + 4;
                                        const iw = v.cellWidth - 16, ih = v.cellHeight - 8;
                                        if (ix < x2 && ix + iw > x1 && iy < y2 && iy + ih > y1 && r.indexOf(i) === -1) r.push(i);
                                    }
                                }
                                janela.arq.definirSelecao(r);
                            }
                            onPressed: (r) => {
                                const sobreItem = ativo && laco.itemEm(r.x, r.y) >= 0;
                                const noCabecalho = naLista && lista.visible && r.y < cabecalho.height;
                                const naBarra = r.x > width - 14 || (naLista && r.y > height - 14 && lista.contentWidth > lista.width);
                                if (sobreItem || noCabecalho || naBarra) { r.accepted = false; return; }
                                vistaPasta.forceActiveFocus();
                                janela.renomearIndice = -1;
                                const juntar = r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier);
                                base = juntar ? janela.arq.selecao.slice() : [];
                                if (!juntar) janela.arq.limparSelecao();
                                if (r.button === Qt.RightButton) { menuFundo.popup(); janela.mostrarDetalhesPainel(); return; }
                                const c = laco.conteudo(r.x, r.y);
                                cx0 = c.x; cy0 = c.y; mx = r.x; my = r.y;
                                lacando = false;
                                janela.mostrarDetalhesPainel();
                            }
                            onPositionChanged: (r) => {
                                if (!pressed || !ativo || !(r.buttons & Qt.LeftButton)) return;
                                mx = r.x; my = r.y;
                                const c = laco.conteudo(r.x, r.y);
                                if (!lacando && Math.abs(c.x - cx0) + Math.abs(c.y - cy0) < 6) return;
                                lacando = true;
                                laco.atualizar();
                            }
                            onReleased: { lacando = false; rolarLaco.stop() }
                            onCanceled: { lacando = false; rolarLaco.stop() }
                            // perto da borda de cima ou de baixo, a vista rola sozinha (para apanhar mais)
                            Timer {
                                id: rolarLaco
                                interval: 30; repeat: true
                                running: laco.lacando && (laco.my < laco.vista.y + 24 || laco.my > laco.vista.y + laco.vista.height - 24)
                                onTriggered: {
                                    const v = laco.vista;
                                    const passo = laco.my < v.y + 24 ? -14 : 14;
                                    const max = Math.max(v.originY, v.originY + v.contentHeight - v.height);
                                    v.contentY = Math.max(v.originY, Math.min(max, v.contentY + passo));
                                    laco.atualizar();
                                }
                            }
                            // o retângulo, desenhado nas coordenadas do conteúdo (acompanha quando a vista rola)
                            Rectangle {
                                visible: laco.lacando
                                readonly property real ox: laco.vista.x - laco.vista.contentX + laco.vista.originX
                                readonly property real oy: laco.vista.y - laco.vista.contentY + laco.vista.originY
                                readonly property point a: laco.lacando ? laco.conteudo(laco.mx, laco.my) : Qt.point(0, 0)
                                x: ox + Math.min(laco.cx0, a.x); y: oy + Math.min(laco.cy0, a.y)
                                width: Math.abs(a.x - laco.cx0); height: Math.abs(a.y - laco.cy0)
                                color: Qt.rgba(t.acento.r, t.acento.g, t.acento.b, 0.16)
                                border.width: 1; border.color: t.acento
                                radius: 2
                            }
                        }

                        // ---- Lista: cabeçalho e linhas às riscas ----
                        Rectangle {
                            id: cabecalho
                            visible: janela.vista === "lista"
                            width: parent.width; height: visible ? 28 : 0
                            color: t.fundo
                            z: 2
                            Row {
                                x: 12 - lista.contentX; height: parent.height
                                Coluna { chave: "nome"; texto: "Nome"; ordem: "nome" }
                                Coluna { visible: janela.arq.pagina === "pesquisa"; chave: "local"; texto: "Local"; ordem: "" }
                                Coluna { chave: "data"; texto: "Data de modificação"; ordem: "data" }
                                Coluna { chave: "tamanho"; texto: "Tamanho"; ordem: "tamanho"; direita: true }
                                Coluna { chave: "tipo"; texto: "Tipo"; ordem: "tipo" }
                            }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
                        }

                        // as riscas continuam por baixo das linhas, até ao fim da janela (como no Finder)
                        Column {
                            visible: lista.visible
                            y: cabecalho.height - (lista.contentY - lista.originY) % 48
                            width: parent.width
                            Repeater {
                                model: lista.visible ? Math.ceil(vistaPasta.height / 48) + 2 : 0
                                delegate: Item {
                                    width: parent ? parent.width : 0; height: 48
                                    Rectangle { x: 8; y: 24; width: parent.width - 16; height: 24; radius: 5; color: t.faixa }
                                }
                            }
                        }

                        ListView {
                            id: lista
                            visible: janela.vista === "lista"
                            anchors.fill: parent; anchors.topMargin: cabecalho.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: visible ? janela.itensJs : []
                            ScrollBar.vertical: BarraRolar {}
                            ScrollBar.horizontal: BarraRolar {}
                            contentWidth: Math.max(width, 24 + janela.colunas.nome + janela.colunas.data + janela.colunas.tipo + janela.colunas.tamanho
                                                   + (janela.arq.pagina === "pesquisa" ? janela.colunas.local : 0))
                            flickableDirection: Flickable.AutoFlickIfNeeded
                            delegate: LinhaDetalhes {}
                            footer: Item { height: 24 }
                        }

                        // ---- Ícones (e a página Galeria de fotos) ----
                        GridView {
                            id: grelha
                            visible: janela.vista === "icones"
                            anchors.fill: parent
                            anchors.leftMargin: 10; anchors.rightMargin: 10; anchors.topMargin: 10
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: visible ? janela.itensJs : []
                            readonly property bool fotos: janela.arq.pagina === "galeria"
                            readonly property int lado: fotos ? 160 : janela.tamIcone
                            // as células repartem a largura toda (o Finder alinha os ícones à grelha)
                            readonly property int minimo: fotos ? 176 : Math.max(84, janela.tamIcone + 44)
                            cellWidth: Math.floor((width - 1) / Math.max(1, Math.floor((width - 1) / minimo)))
                            cellHeight: fotos ? 176 : lado + 58
                            ScrollBar.vertical: BarraRolar {}
                            delegate: CelulaIcone {}
                            WheelHandler {
                                acceptedModifiers: Qt.ControlModifier
                                onWheel: (ev) => janela.zoom(ev.angleDelta.y > 0 ? 8 : -8)
                            }
                            footer: Item { height: 30 }
                        }

                        // ---- Colunas (as pastas de cima, a pasta atual e a seguinte) ----
                        Item {
                            id: vistaColunas
                            anchors.fill: parent
                            visible: janela.vista === "colunas"
                            readonly property var anteriores: visible ? janela.arq.migalhas.slice(0, -1).filter(m => !m.caminho.startsWith("carinae:")) : []
                            readonly property var filha: janela.selecionado && janela.selecionado.pasta ? janela.selecionado : null
                            readonly property var previa: janela.selecionado && !janela.selecionado.pasta ? janela.selecionado : null
                            ListView {
                                id: filaColunas
                                anchors.fill: parent
                                orientation: ListView.Horizontal
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: vistaColunas.visible ? vistaColunas.anteriores.length + 1 + (vistaColunas.filha || vistaColunas.previa ? 1 : 0) : 0
                                ScrollBar.horizontal: BarraRolar {}
                                onCountChanged: Qt.callLater(() => filaColunas.positionViewAtEnd())
                                delegate: Loader {
                                    id: col
                                    required property int index
                                    readonly property int k: index
                                    height: filaColunas.height
                                    sourceComponent: index < vistaColunas.anteriores.length ? colunaPasta
                                                   : index === vistaColunas.anteriores.length ? colunaAtual
                                                   : vistaColunas.filha ? colunaPasta : colunaPrevia
                                }
                            }
                        }

                        // ---- Galeria: a pré-visualização grande e a fita por baixo ----
                        Item {
                            id: vistaFita
                            anchors.fill: parent
                            visible: janela.vista === "fita"
                            readonly property int indiceAtual: janela.arq.selecao.length ? janela.arq.selecao[janela.arq.selecao.length - 1] : (janela.itensJs.length ? 0 : -1)
                            readonly property var atual: indiceAtual >= 0 && indiceAtual < janela.itensJs.length ? janela.itensJs[indiceAtual] : null
                            Item {
                                id: palco
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: nomeFita.top
                                anchors.margins: 20
                                Image {
                                    id: fotoFita
                                    anchors.fill: parent
                                    visible: !!vistaFita.atual && vistaFita.atual.miniatura && status === Image.Ready
                                    source: vistaFita.visible && vistaFita.atual && vistaFita.atual.miniatura ? "image://miniaturas/" + encodeURIComponent(vistaFita.atual.caminho) : ""
                                    sourceSize: Qt.size(900, 900)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }
                                Image {
                                    anchors.centerIn: parent
                                    width: Math.min(200, parent.height); height: width
                                    visible: !fotoFita.visible && !!vistaFita.atual
                                    sourceSize: Qt.size(256, 256)
                                    source: vistaFita.atual ? "image://icones/" + vistaFita.atual.icone : ""
                                }
                                MouseArea { anchors.fill: parent; onDoubleClicked: if (vistaFita.indiceAtual >= 0) janela.abrirItem(vistaFita.indiceAtual) }
                            }
                            Column {
                                id: nomeFita
                                anchors.bottom: fita.top; anchors.bottomMargin: 10
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 40
                                spacing: 2
                                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                                       text: vistaFita.atual ? vistaFita.atual.nome : ""; color: t.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                       text: vistaFita.atual ? [vistaFita.atual.tipo, vistaFita.atual.tamanho, vistaFita.atual.data].filter(x => !!x).join("  ·  ") : ""
                                       color: t.texto3; font.pixelSize: 12 }
                            }
                            ListView {
                                id: fita
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                height: 86
                                orientation: ListView.Horizontal
                                spacing: 4
                                leftMargin: 12; rightMargin: 12
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: vistaFita.visible ? janela.itensJs : []
                                ScrollBar.horizontal: BarraRolar {}
                                delegate: Rectangle {
                                    id: ft
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: ft.index === vistaFita.indiceAtual
                                    width: 72; height: 72; radius: 6
                                    y: 4
                                    color: sel ? t.selInativa : (rft.containsMouse ? t.hover : "transparent")
                                    border.width: sel ? 3 : 0; border.color: t.acento
                                    Image {
                                        id: mFt
                                        anchors.fill: parent; anchors.margins: 6
                                        visible: ft.modelData.miniatura && status === Image.Ready
                                        source: ft.modelData.miniatura ? "image://miniaturas/" + encodeURIComponent(ft.modelData.caminho) : ""
                                        sourceSize: Qt.size(128, 128)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    Image {
                                        anchors.fill: parent; anchors.margins: 10
                                        visible: !mFt.visible
                                        sourceSize: Qt.size(104, 104)
                                        asynchronous: true
                                        source: "image://icones/" + ft.modelData.icone
                                    }
                                    MouseArea {
                                        id: rft
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onPressed: (r) => {
                                            vistaPasta.forceActiveFocus();
                                            if (r.button === Qt.RightButton) { if (!janela.selecionadoEm(ft.index)) janela.clicar(ft.index, 0); menuItem.indice = ft.index; menuItem.popup(); return; }
                                            janela.clicar(ft.index, r.modifiers);
                                        }
                                        onDoubleClicked: janela.abrirItem(ft.index)
                                    }
                                }
                            }
                        }

                        // vazio / a procurar
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 90
                            visible: janela.itensJs.length === 0 && janela.vista !== "colunas"
                            text: janela.arq.pagina === "pesquisa" ? (janela.arq.dadosPagina.aProcurar ? "A procurar…" : "Nenhum item corresponde à pesquisa.")
                                : janela.arq.pagina === "galeria" ? "A juntar as fotos e os vídeos…" : "Esta pasta está vazia."
                            color: t.texto3; font.pixelSize: 13
                        }
                    }
                }

                // pré-visualização à direita (Ctrl+Shift+P ou Alt+P)
                Rectangle {
                    id: painelDir
                    anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: janela.painelDetalhes && !janela.itemVer ? 280 : 0
                    visible: width > 0
                    color: t.fundo
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Rectangle { width: 1; height: parent.height; color: t.linha }
                    PainelDetalhes { anchors.fill: parent; anchors.leftMargin: 1 }
                }

                // ver o ficheiro: a metade da direita (um clique num ficheiro)
                PainelVer {
                    id: painelVer
                    anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                    width: janela.itemVer ? Math.round(parent.width / 2) : 0
                    visible: !!janela.itemVer
                }
            }

            // ---- 4. barra de caminho (no aspeto Carinae o caminho está nas pílulas, em cima) -----------------
            Rectangle {
                Layout.fillWidth: true
                visible: false
                Layout.preferredHeight: 0
                color: t.fundo
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Flickable {
                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                    contentWidth: linhaCaminho.width
                    contentX: Math.max(0, linhaCaminho.width - width)
                    clip: true
                    interactive: contentWidth > width
                    Row {
                        id: linhaCaminho
                        height: 26
                        spacing: 0
                        Repeater {
                            model: janela.arq.migalhas
                            delegate: Row {
                                required property var modelData
                                required property int index
                                height: 26
                                IcoF { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; nome: "chevD"; lado: 10; cor: t.texto3; espessura: 2 }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: rowMig.implicitWidth + 10; height: 20; radius: 4
                                    color: ratoMig.containsMouse ? t.hover : "transparent"
                                    Row {
                                        id: rowMig
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Image { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; sourceSize: Qt.size(28, 28)
                                                source: modelData.icone ? "image://icones/" + modelData.icone : "" }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.nome; color: t.texto2; font.pixelSize: 11 }
                                    }
                                    MouseArea { id: ratoMig; anchors.fill: parent; hoverEnabled: true; onClicked: janela.arq.entrar(modelData.caminho) }
                                    DropArea {
                                        anchors.fill: parent
                                        enabled: !modelData.caminho.startsWith("carinae:")
                                        keys: ["text/uri-list"]
                                        onDropped: (d) => { janela.arq.largarPara(modelData.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---- 4b. janela de Abrir/Salvar: nome, tipo de ficheiro, Cancelar e Abrir/Salvar ----------------
            Rectangle {
                id: barraEscolher
                visible: janela.modoEscolher !== ""
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? 56 : 0
                color: t.barra
                property bool substituir: false     // "já existe": o botão passa a "Substituir"
                property string erro: ""
                readonly property bool salvar: janela.modoEscolher === "salvar"
                readonly property var filtros: janela.arq.escolher.filtros || []
                function confirmar() {
                    if (substituir) { janela.arq.escolherSubstituir(campoNomeEscolha.text); return; }
                    const r = janela.arq.escolherConfirmar(campoNomeEscolha.text);
                    if (r === "existe") { substituir = true; erro = janela.modoEscolher === "salvar-varios"
                                          ? "Já existem ficheiros com estes nomes nesta pasta. Substituir?"
                                          : "Já existe um ficheiro com este nome. Substituir?"; }
                    else if (r === "entrou") erro = "";
                    else erro = r;
                }
                Connections {
                    target: janela.arq
                    function onEscolhaPedida(nome) { campoNomeEscolha.text = nome }
                    function onCaminhoMudou() { barraEscolher.substituir = false; barraEscolher.erro = "" }
                }
                Component.onCompleted: if (salvar) { campoNomeEscolha.text = janela.arq.escolher.nome || ""; Qt.callLater(janela.focarNomeEscolha) }
                Rectangle { width: parent.width; height: 1; color: t.linha }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                    spacing: 10
                    Text { visible: barraEscolher.salvar; text: "Nome:"; color: t.texto2; font.pixelSize: 13 }
                    CampoW {
                        id: campoNomeEscolha
                        visible: barraEscolher.salvar
                        Layout.preferredWidth: 320; Layout.fillWidth: false
                        onAceite: barraEscolher.confirmar()
                        onTextChanged: { barraEscolher.substituir = false; barraEscolher.erro = "" }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: barraEscolher.erro
                        color: barraEscolher.substituir ? t.texto : t.perigo
                        font.pixelSize: 12; elide: Text.ElideRight
                    }
                    BotaoW {
                        visible: barraEscolher.filtros.length > 1
                        texto: (barraEscolher.filtros[janela.arq.filtroEscolha] || ["Todos os ficheiros"])[0] + "  ▾"
                        onClicado: menuFiltros.popup()
                        // a lista dos tipos (um Popup simples: só muda quando se clica num deles)
                        Popup {
                            id: menuFiltros
                            y: -implicitHeight - 4
                            padding: 5
                            width: Math.max(220, parent.width)
                            function popup() { open() }
                            background: Rectangle { radius: 8; color: t.menu; border.width: 0.5; border.color: t.menuBorda }
                            contentItem: Column {
                                Repeater {
                                    model: barraEscolher.filtros
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        width: menuFiltros.width - 10; height: 26; radius: 4
                                        color: rf.containsMouse ? t.acento : "transparent"
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter; x: 10
                                            text: (index === janela.arq.filtroEscolha ? "✓  " : "    ") + modelData[0]
                                            color: rf.containsMouse ? t.acentoTexto : t.texto; font.pixelSize: 13
                                        }
                                        MouseArea { id: rf; anchors.fill: parent; hoverEnabled: true
                                                    onClicked: { janela.arq.definirFiltroEscolha(index); menuFiltros.close() } }
                                    }
                                }
                            }
                        }
                    }
                    BotaoW { texto: "Cancelar"; onClicado: janela.arq.escolherCancelar() }
                    BotaoW {
                        destaque: true
                        texto: barraEscolher.substituir ? "Substituir"
                             : (janela.arq.escolher.botao || (janela.modoEscolher === "abrir" ? (janela.arq.escolher.pastas ? "Escolher" : "Abrir") : "Salvar"))
                        onClicado: barraEscolher.confirmar()
                    }
                }
            }

            // ---- 5. barra de estado --------------------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                color: t.fundo
                bottomRightRadius: moldura.radius
                bottomLeftRadius: nav.visible ? 0 : moldura.radius
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 180
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: janela.arq.infoSelecao ? janela.arq.infoSelecao : (janela.emPasta ? janela.arq.resumo : "")
                    color: t.texto3; font.pixelSize: 11
                }
                // tamanho dos ícones (zoom): clicar ou arrastar na régua; Ctrl+mais/menos; Ctrl+roda
                Row {
                    visible: janela.vista === "icones" && janela.arq.pagina !== "galeria"
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    IcoF { anchors.verticalCenter: parent.verticalCenter; nome: "icones"; lado: 10; cor: t.texto3
                           MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: janela.zoom(-16) } }
                    Item {
                        id: regua
                        anchors.verticalCenter: parent.verticalCenter
                        width: 80; height: 16
                        readonly property real frac: (janela.tamIcone - 24) / (160 - 24)
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: t.segFundo }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6 + regua.frac * (parent.width - 12); height: 4; radius: 2; color: t.acento }
                        Rectangle {
                            width: 13; height: 13; radius: 6.5
                            anchors.verticalCenter: parent.verticalCenter
                            x: regua.frac * (parent.width - width)
                            color: t.e ? Tema.c("#d8d8dc") : Tema.c("#ffffff"); border.width: 0.5; border.color: Tema.rgba(0, 0, 0, 0.3)
                        }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -4
                            preventStealing: true
                            function por(px) {
                                const f = Math.max(0, Math.min(1, (px - 4) / regua.width));
                                janela.tamIcone = Math.round((24 + f * (160 - 24)) / 4) * 4;
                            }
                            onPressed: (r) => por(r.x)
                            onPositionChanged: (r) => por(r.x)
                            onReleased: janela.arq.definirTamIcone(janela.tamIcone)
                        }
                    }
                    IcoF { anchors.verticalCenter: parent.verticalCenter; nome: "icones"; lado: 14; cor: t.texto3
                           MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: janela.zoom(16) } }
                }
            }
        }

        // as bordas para redimensionar (a janela não tem moldura do sistema)
        Repeater {
            model: janela.maximizada ? [] : ([
                { b: Qt.LeftEdge, x: 0, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor },
                { b: Qt.RightEdge, x: -5, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor },
                { b: Qt.TopEdge, x: 8, y: 0, w: -16, h: 4, c: Qt.SizeVerCursor },
                { b: Qt.BottomEdge, x: 8, y: -5, w: -16, h: 5, c: Qt.SizeVerCursor },
                { b: Qt.LeftEdge | Qt.TopEdge, x: 0, y: 0, w: 8, h: 8, c: Qt.SizeFDiagCursor },
                { b: Qt.RightEdge | Qt.BottomEdge, x: -8, y: -8, w: 8, h: 8, c: Qt.SizeFDiagCursor },
                { b: Qt.RightEdge | Qt.TopEdge, x: -8, y: 0, w: 8, h: 8, c: Qt.SizeBDiagCursor },
                { b: Qt.LeftEdge | Qt.BottomEdge, x: 0, y: -8, w: 8, h: 8, c: Qt.SizeBDiagCursor }
            ]).filter(e => !(e.b & janela.semBorda))
            delegate: MouseArea {
                required property var modelData
                x: modelData.x < 0 ? moldura.width + modelData.x : modelData.x
                y: modelData.y < 0 ? moldura.height + modelData.y : modelData.y
                width: modelData.w <= 0 ? moldura.width + modelData.w : modelData.w
                height: modelData.h <= 0 ? moldura.height + modelData.h : modelData.h
                cursorShape: modelData.c
                onPressed: janela.startSystemResize(modelData.b)
            }
        }
    }

    // ======================================================================================================
    // componentes
    // ======================================================================================================
    // os botões da janela: caixinhas claras, iguais às da Gravidade em todas as janelas do CarinaeOS
    // (minimizar —, maximizar □, repor ⧉, fechar ×; o fechar fica vermelho debaixo do rato)
    component BotaoJanela: Item {
        id: bj
        property string texto: ""
        property string nomeIco: ""
        property bool perigo: false
        property bool fecho: false
        signal clicado()
        width: 32; height: 34
        readonly property string tipo: (perigo || fecho || texto === "✕" || nomeIco === "fechar") ? "fechar"
                                     : (texto === "—" || nomeIco === "minimizar") ? "min"
                                     : (texto === "❐" || nomeIco === "restaurar") ? "repor" : "max"
        readonly property bool vermelho: tipo === "fechar" && (mbj.containsMouse || mbj.pressed)
        readonly property color tinta: vermelho ? Tema.c("#ffffff") : Tema.c("#1a1a1f")
        Rectangle {
            anchors.centerIn: parent
            width: 28; height: 20; radius: 5
            opacity: bj.Window.active || mbj.containsMouse ? 1 : 0.62
            border.width: 1
            border.color: Tema.rgba(0, 0, 0, 0.35)
            gradient: Gradient {
                GradientStop { position: 0; color: bj.vermelho ? (mbj.pressed ? Tema.c("#c73838") : Tema.c("#ed5454"))
                                                              : mbj.pressed ? Tema.c("#cccccc") : mbj.containsMouse ? Tema.c("#ffffff") : Tema.c("#f7f7f7") }
                GradientStop { position: 1; color: bj.vermelho ? (mbj.pressed ? Tema.c("#9e292e") : Tema.c("#cc292e"))
                                                              : mbj.pressed ? Tema.c("#b3b3b3") : mbj.containsMouse ? Tema.c("#e6e6e6") : Tema.c("#d6d6d8") }
            }
            Rectangle { visible: bj.tipo === "min"; anchors.centerIn: parent; width: 10; height: 1.5; radius: 0.75; color: bj.tinta }
            Rectangle { visible: bj.tipo === "max"; anchors.centerIn: parent; width: 9; height: 9; color: "transparent"; border.width: 1.5; border.color: bj.tinta }
            Item {
                visible: bj.tipo === "repor"; anchors.centerIn: parent; width: 10; height: 10
                Rectangle { x: 2.5; y: 0; width: 7.5; height: 1.5; color: bj.tinta }
                Rectangle { x: 8.5; y: 0; width: 1.5; height: 7.5; color: bj.tinta }
                Rectangle { x: 0; y: 2.5; width: 7.5; height: 7.5; color: "transparent"; border.width: 1.5; border.color: bj.tinta }
            }
            Item {
                visible: bj.tipo === "fechar"; anchors.centerIn: parent; width: 12; height: 12
                Rectangle { anchors.centerIn: parent; width: 12; height: 1.6; radius: 0.8; rotation: 45; antialiasing: true; color: bj.tinta }
                Rectangle { anchors.centerIn: parent; width: 12; height: 1.6; radius: 0.8; rotation: -45; antialiasing: true; color: bj.tinta }
            }
        }
        MouseArea { id: mbj; anchors.fill: parent; hoverEnabled: true; onClicked: bj.clicado() }
    }

    // ícones de linha do aspeto Finder (desenhados aqui; símbolos nossos, não os da Apple)
    component IcoF: Image {
        id: icof
        property string nome: ""
        property color cor: t.texto
        property real espessura: 1.6
        property int lado: 16
        width: lado; height: lado
        sourceSize: Qt.size(lado * 2, lado * 2)
        smooth: true
        readonly property var caminhos: ({
            "relogio": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM12 7.5V12l3 2",
            "fotos": "M4 6.5A2.5 2.5 0 0 1 6.5 4h11A2.5 2.5 0 0 1 20 6.5v11a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 17.5zM4 16l4.5-4.5 4 4 2.5-2.5L20 18M15.5 9a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "ecra": "M3.5 5h17v11.5h-17zM9 20h6M12 16.5V20",
            "transferir": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM12 7.5v8.5M8.5 12.5 12 16l3.5-3.5",
            "documento": "M14 3.5H7.5A1.5 1.5 0 0 0 6 5v14a1.5 1.5 0 0 0 1.5 1.5h9A1.5 1.5 0 0 0 18 19V7.5zM14 3.5v4h4M9 12h6M9 15.5h6",
            "imagem": "M4 5h16v14H4zM4 15.5l4-4 3.5 3.5 2.5-2.5 6 6M15.5 9a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "musica": "M9 17.5V6l10-2v11.5M9 17.5a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0zM19 15.5a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0z",
            "filme": "M4 5h16v14H4zM8 5v14M16 5v14M4 9.5h4M4 14.5h4M16 9.5h4M16 14.5h4",
            "lixo": "M5 7h14M10 7V4.5h4V7M6.5 7l1 13h9l1-13M10 11v5.5M14 11v5.5",
            "computador": "M5 5.5h14a1 1 0 0 1 1 1V15H4V6.5a1 1 0 0 1 1-1zM2.5 18.5h19",
            "globo": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM3.5 12h17M12 3.5c2.3 2.4 3.5 5.2 3.5 8.5s-1.2 6.1-3.5 8.5c-2.3-2.4-3.5-5.2-3.5-8.5s1.2-6.1 3.5-8.5z",
            "servidor": "M4.5 4.5h15v6h-15zM4.5 13.5h15v6h-15zM8 7.5h.01M8 16.5h.01",
            "disco": "M3.5 13.5 6 6h12l2.5 7.5V18a1 1 0 0 1-1 1h-15a1 1 0 0 1-1-1zM3.5 13.5h17M16.5 16.2h.01",
            "pasta": "M3.5 7V6a1.5 1.5 0 0 1 1.5-1.5h4l2 2h8A1.5 1.5 0 0 1 20.5 8v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18z",
            "novaPasta": "M3.5 7V6a1.5 1.5 0 0 1 1.5-1.5h4l2 2h8A1.5 1.5 0 0 1 20.5 8v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18zM12 10v6M9 13h6",
            "cadeado": "M7.5 11V8a4.5 4.5 0 0 1 9 0v3M6 11h12v9.5H6z",
            "casa": "M4 11.5 12 4.5l8 7M6.5 9.5V19.5h11V9.5M10 19.5v-5h4v5",
            "chevE": "M14.5 5.5 8 12l6.5 6.5",
            "chevD": "M9.5 5.5 16 12l-6.5 6.5",
            "chevBaixo": "M6 9.5l6 6 6-6",
            "chevCima": "M6 14.5l6-6 6 6",
            "lateral": "M4 5h16v14H4zM9.5 5v14M5.8 8.5h1.9M5.8 11h1.9",
            "icones": "M4.5 4.5h6v6h-6zM13.5 4.5h6v6h-6zM4.5 13.5h6v6h-6zM13.5 13.5h6v6h-6z",
            "lista": "M4.5 6h.01M4.5 12h.01M4.5 18h.01M8.5 6h11M8.5 12h11M8.5 18h11",
            "colunas": "M3.5 5h17v14h-17zM9.2 5v14M14.8 5v14",
            "galeria": "M3.5 4.5h17v10h-17zM3.5 18.5h3M8.5 18.5h3M13.5 18.5h3M18.5 18.5h2",
            "entrada": "M4 13.5h4.5l1.5 2.5h4l1.5-2.5H20M4 13.5 6.5 5.5h11l2.5 8v5H4zM12 8v4.5M10 10.5l2 2 2-2",
            "acoes": "M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17zM8.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0zM12.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0zM16.6 12a.6.6 0 1 1-1.2 0 .6.6 0 0 1 1.2 0z",
            "etiqueta": "M3.5 12.2V4.5a1 1 0 0 1 1-1h7.7l8.3 8.3-8.7 8.7zM8.5 8a.5.5 0 1 1-1 0 .5.5 0 0 1 1 0z",
            "pesquisa": "M10.5 17a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13zM15.3 15.3l4.7 4.7",
            "mais": "M12 5v14M5 12h14",
            "ordenar": "M4.5 4.5h6v6h-6zM13.5 4.5h6v6h-6zM4.5 13.5h6v6h-6zM13.5 13.5h6v6h-6z",
            "x": "M7 7l10 10M17 7 7 17",
            "ejetar": "M12 5l7 8H5zM5 18.5h14",
            "partilhar": "M12 15V3.5M8 7.5l4-4 4 4M7 10.5H5.5v10h13v-10H17",
            "cortar": "M7.5 19.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM16.5 19.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM9.3 15.3L17 4.5M14.7 15.3L7 4.5",
            "copiar": "M9.5 8h8a1.5 1.5 0 0 1 1.5 1.5v9a1.5 1.5 0 0 1-1.5 1.5h-8A1.5 1.5 0 0 1 8 18.5v-9A1.5 1.5 0 0 1 9.5 8zM5 16V5.5A1.5 1.5 0 0 1 6.5 4H15",
            "colar": "M9 3.5h6a1 1 0 0 1 1 1V6H8V4.5a1 1 0 0 1 1-1zM8 5H6.5A1.5 1.5 0 0 0 5 6.5v12A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5v-12A1.5 1.5 0 0 0 17.5 5H16",
            "renomear": "M4.5 19.5h4l10.3-10.3a2 2 0 0 0 0-2.8l-1.2-1.2a2 2 0 0 0-2.8 0L4.5 15.5zM13.5 6.5l4 4",
            "doisPaineis": "M3.5 5h17v14h-17zM12 5v14",
            "olho": "M2.5 12s3.5-6.5 9.5-6.5 9.5 6.5 9.5 6.5-3.5 6.5-9.5 6.5S2.5 12 2.5 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
            "setaDir": "M5 12h14M13 6l6 6-6 6",
            "setaEsq": "M19 12H5M11 6l-6 6 6 6",
            "menos": "M5 12h14"
        })
        source: {
            const d = caminhos[nome];
            if (!d) return "";
            const svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" + cor
                      + "' stroke-width='" + espessura + "' stroke-linecap='round' stroke-linejoin='round'><path d='" + d + "'/></svg>";
            return "data:image/svg+xml;utf8," + encodeURIComponent(svg);
        }
    }

    // botão da barra de ferramentas (ícone, com setinha opcional)
    component BotaoIco: Rectangle {
        id: bi
        property string nomeIco
        property bool ativo: true
        property bool marcado: false
        property bool seta: false
        property string dica: ""
        property int lado: 30
        property int ladoIco: 17
        property color corIco: t.texto2
        signal clicado()
        Layout.preferredWidth: width; Layout.preferredHeight: lado
        width: seta ? lado + 12 : lado; height: lado; radius: 6
        color: !ativo ? "transparent" : rbi.pressed ? t.carregado : (rbi.containsMouse || marcado) ? t.hover : "transparent"
        opacity: ativo ? 1 : 0.35
        Row {
            anchors.centerIn: parent
            spacing: 2
            IcoF { anchors.verticalCenter: parent.verticalCenter; nome: bi.nomeIco; lado: bi.ladoIco; cor: bi.corIco }
            IcoF { visible: bi.seta; anchors.verticalCenter: parent.verticalCenter; nome: "chevBaixo"; lado: 9; cor: t.texto3; espessura: 2.4 }
        }
        MouseArea { id: rbi; anchors.fill: parent; hoverEnabled: true; enabled: bi.ativo
                    onClicked: { console.log("[documentos] botão", bi.nomeIco); bi.clicado() } }
        DicaW { visible: rbi.containsMouse && bi.dica !== ""; text: bi.dica }
    }

    // botão de texto (usado nas páginas Início/Rede e nos diálogos)
    component BotaoTexto: Rectangle {
        id: bt
        property string nomeIco
        property string texto
        property bool seta: false
        property bool ativo: true
        property bool marcado: false
        property color corIco: t.texto
        signal clicado()
        Layout.preferredHeight: 30
        width: linhaBt.implicitWidth + 20; height: 30
        Layout.preferredWidth: width
        radius: 6
        color: !ativo ? "transparent" : rbt.pressed ? t.carregado : (rbt.containsMouse || marcado) ? t.hover : "transparent"
        opacity: ativo ? 1 : 0.38
        Row {
            id: linhaBt
            anchors.centerIn: parent
            spacing: 8
            Ico { anchors.verticalCenter: parent.verticalCenter; nome: bt.nomeIco; lado: 16; cor: bt.corIco }
            Text { anchors.verticalCenter: parent.verticalCenter; text: bt.texto; color: t.texto; font.pixelSize: 13 }
            Ico { visible: bt.seta; anchors.verticalCenter: parent.verticalCenter; nome: "setaBaixo"; lado: 11; cor: t.texto2 }
        }
        MouseArea { id: rbt; anchors.fill: parent; hoverEnabled: true; enabled: bt.ativo; onClicked: bt.clicado() }
    }

    component ChipCofre: Rectangle {
        id: chip
        property string texto
        property bool sel: false
        property bool ativo: true
        signal clicado()
        width: txtChip.implicitWidth + 20; height: 26; radius: 13
        opacity: ativo ? 1 : 0.4
        color: sel ? Tema.c("#d9a521") : (maChip.containsMouse && ativo ? t.hover : "transparent")
        border.width: sel ? 0 : 1; border.color: t.e ? Tema.c("#5a4a20") : Tema.c("#e8cf8a")
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Text { id: txtChip; anchors.centerIn: parent; text: chip.texto; font.pixelSize: 12
               color: chip.sel ? "#1d1b24" : t.texto; font.weight: chip.sel ? Font.DemiBold : Font.Normal }
        MouseArea { id: maChip; anchors.fill: parent; hoverEnabled: true; enabled: chip.ativo
                    cursorShape: Qt.PointingHandCursor; onClicked: chip.clicado() }
    }

    component DicaW: ToolTip {
        id: dicaw
        delay: 700
        contentItem: Text { text: dicaw.text; color: t.texto; font.pixelSize: 12; font.family: t.letra }
        background: Rectangle { radius: 5; color: t.menu; border.width: 0.5; border.color: t.menuBorda }
    }

    component Divisor: Rectangle {
        Layout.preferredWidth: 1; Layout.preferredHeight: 20
        Layout.leftMargin: 6; Layout.rightMargin: 6
        color: t.linha
    }

    // barra de rolagem fina, que alarga debaixo do rato
    component BarraRolar: ScrollBar {
        id: br
        policy: ScrollBar.AsNeeded
        hoverEnabled: true
        padding: 3
        minimumSize: 0.06
        contentItem: Rectangle {
            implicitWidth: br.hovered || br.pressed ? 8 : 5
            implicitHeight: br.hovered || br.pressed ? 8 : 5
            radius: 4
            color: t.e ? Tema.rgba(1, 1, 1, br.pressed ? 0.6 : 0.4) : Tema.rgba(0, 0, 0, br.pressed ? 0.55 : 0.35)
            opacity: br.size >= 1 ? 0 : (br.active || br.hovered ? 1 : 0)
            Behavior on opacity { NumberAnimation { duration: 250 } }
            Behavior on implicitWidth { NumberAnimation { duration: 120 } }
        }
        background: Rectangle {
            implicitWidth: 14; implicitHeight: 14
            color: t.e ? Tema.rgba(1, 1, 1, 0.04) : Tema.rgba(0, 0, 0, 0.03)
            opacity: (br.hovered || br.pressed) && br.size < 1 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    // uma coluna do cabeçalho da Lista (clique ordena; a borda direita muda a largura)
    component Coluna: Item {
        id: col
        property string chave
        property string texto
        property string ordem
        property bool direita: false
        readonly property bool ativa: ordem !== "" && janela.arq.ordem === ordem
        width: visible ? janela.colunas[chave] : 0
        height: parent.height
        Rectangle { anchors.fill: parent; color: rcol.pressed ? t.hover : "transparent" }
        Text {
            id: txtCol
            anchors.verticalCenter: parent.verticalCenter
            x: col.direita ? parent.width - width - 22 : 8
            text: col.texto; color: col.ativa ? t.texto : t.texto2
            font.pixelSize: 11; font.weight: col.ativa ? Font.DemiBold : Font.Normal
        }
        IcoF {
            visible: col.ativa
            anchors.verticalCenter: parent.verticalCenter
            x: col.direita ? parent.width - 18 : Math.min(parent.width - 18, txtCol.x + txtCol.width + 6)
            nome: janela.arq.crescente ? "chevCima" : "chevBaixo"; lado: 10; cor: t.texto3; espessura: 2.2
        }
        MouseArea { id: rcol; anchors.fill: parent; enabled: col.ordem !== ""; onClicked: janela.arq.ordenar(col.ordem) }
        Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: t.linha }
        MouseArea {
            anchors.right: parent.right; anchors.rightMargin: -3; width: 7; height: parent.height
            cursorShape: Qt.SizeHorCursor
            property real x0
            onPressed: (r) => x0 = r.x
            onPositionChanged: (r) => {
                const c = Object.assign({}, janela.colunas);
                c[col.chave] = Math.max(60, c[col.chave] + r.x - x0);
                janela.colunas = c;
            }
        }
    }

    // uma linha da barra lateral: título de secção (Favoritos, Locais, Etiquetas) ou um lugar
    component LinhaNav: Item {
        id: ln
        required property var modelData
        required property int index
        readonly property bool titulo: !!modelData.cabecalho
        readonly property bool atual: !titulo && !!modelData.caminho && modelData.caminho === janela.arq.caminho
        readonly property string corEtq: modelData.etiqueta && modelData.icone ? "#" + modelData.icone.split(":")[1] : ""
        readonly property bool comBarra: !titulo && modelData.uso !== undefined && modelData.uso >= 0
        width: ListView.view.width
        height: titulo ? (index === 0 ? 28 : 38) : comBarra ? 46 : 32

        // título da secção: clicar esconde/mostra (a setinha aparece debaixo do rato)
        Item {
            visible: ln.titulo
            anchors.fill: parent
            Text {
                x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 7
                text: ln.modelData.cabecalho || ""
                color: t.texto3; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.6
            }
            IcoF {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                visible: rtit.containsMouse
                nome: janela.secoesFechadas[ln.modelData.secao] ? "chevD" : "chevBaixo"; lado: 11; cor: t.texto3; espessura: 2.2
            }
            MouseArea {
                id: rtit
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { const s = Object.assign({}, janela.secoesFechadas); s[ln.modelData.secao] = !s[ln.modelData.secao]; janela.secoesFechadas = s }
            }
        }

        Rectangle {
            visible: !ln.titulo
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; anchors.topMargin: 1; anchors.bottomMargin: 1
            radius: 8
            color: ln.atual || largarNav.containsDrag ? t.navSel : rln.containsMouse ? t.hover : "transparent"
            border.width: largarNav.containsDrag ? 2 : 0; border.color: t.acento
        }
        DropArea {
            id: largarNav
            anchors.fill: parent
            enabled: !ln.titulo && !!ln.modelData.caminho && !ln.modelData.caminho.startsWith("carinae:")
            keys: ["text/uri-list"]
            onDropped: (d) => { janela.arq.largarPara(ln.modelData.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        // o símbolo: de linha, na cor de acento (as etiquetas são uma bolinha da cor delas)
        IcoF {
            id: icNav
            visible: !ln.titulo && !ln.corEtq
            x: 20; anchors.verticalCenter: parent.verticalCenter
            nome: janela.glifo(ln.modelData); lado: 17
            cor: t.acento
            opacity: ln.modelData.rede && !ln.modelData.ligado ? 0.5 : 1
        }
        Rectangle {
            visible: !ln.titulo && !!ln.corEtq
            x: 23; anchors.verticalCenter: parent.verticalCenter
            width: 11; height: 11; radius: 5.5
            color: ln.corEtq || "transparent"
            border.width: 0.5; border.color: Tema.rgba(0, 0, 0, 0.2)
        }
        Text {
            visible: !ln.titulo
            anchors.left: parent.left; anchors.leftMargin: 46
            anchors.right: ln.comBarra && !!ln.modelData.usoCurto ? txtCurto.left : parent.right
            anchors.rightMargin: ln.comBarra && !!ln.modelData.usoCurto ? 8 : 16
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: ln.comBarra ? -7 : 0
            text: ln.modelData.nome || ""
            color: ln.modelData.rede && !ln.modelData.ligado ? t.texto3 : t.texto
            font.pixelSize: 13; font.weight: ln.atual ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
        }
        // o Cofre aberto
        Rectangle {
            visible: !ln.titulo && !!ln.modelData.cofreAberto
            anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
            width: txtCofreAb.implicitWidth + 12; height: 18; radius: 9
            color: Tema.c("#d9a521")
            Text { id: txtCofreAb; anchors.centerIn: parent; text: "aberto"; color: "#1d1b24"; font.pixelSize: 10; font.weight: Font.DemiBold }
        }
        // a Entrada: quantos ficheiros estão à espera
        Rectangle {
            visible: !ln.titulo && (ln.modelData.contagem || 0) > 0
            anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(20, txtContagem.implicitWidth + 10); height: 18; radius: 9
            color: t.acento
            Text { id: txtContagem; anchors.centerIn: parent; text: (ln.modelData.contagem || 0) > 99 ? "99+" : (ln.modelData.contagem || 0)
                   color: t.acentoTexto; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
        // as partilhas de rede: um ponto verde (ligada) ou cinzento (desligada)
        Rectangle {
            visible: !ln.titulo && !!ln.modelData.rede
            anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: ln.comBarra ? -6 : 0
            width: 7; height: 7; radius: 3.5
            color: ln.modelData.ligado ? t.verde : t.texto3
        }
        // 16/12: «212 / 480 GB» à direita do nome, como o mosaico do disco
        Text {
            id: txtCurto
            visible: ln.comBarra && !!ln.modelData.usoCurto
            anchors.right: parent.right; anchors.rightMargin: ln.modelData.rede ? 34 : 20
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -7
            text: ln.modelData.usoCurto || ""
            color: t.texto2; font.pixelSize: 11
        }
        // o espaço do disco (discos, pens, discos juntos e partilhas de rede): uma barra por baixo do nome
        Rectangle {
            visible: ln.comBarra
            anchors.left: parent.left; anchors.leftMargin: 46
            anchors.right: parent.right; anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 10
            height: 6; radius: 3
            color: t.e ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(0, 0, 0, 0.09)
            Rectangle {
                height: parent.height; radius: 3
                width: Math.max(parent.height, parent.width * Math.min(1, ln.modelData.uso || 0))
                color: (ln.modelData.uso || 0) > 0.9 ? "#e0566b" : t.acento
            }
        }
        // debaixo do rato: quanto há livre (ex.: «35,2 GB livres de 220 GB»)
        DicaW { visible: ln.comBarra && rln.containsMouse && !!ln.modelData.usoTexto; text: ln.modelData.usoTexto || "" }
        MouseArea {
            id: rln
            anchors.fill: parent
            enabled: !ln.titulo
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (r) => {
                const m = ln.modelData;
                if (r.button === Qt.RightButton) { menuNav.alvo = m; menuNav.popup(); return; }
                if (r.button === Qt.MiddleButton && m.caminho) { janela.novoSeparador(m.caminho); return; }
                if (m.acao === "novaEtiqueta") { novaEtiqueta.abrirNova(); return; }
                if (m.cofre) janela.arq.abrirCofre();
                else if (m.rede && !m.ligado) janela.arq.ligarRede(m.redeIndice);
                else if (m.caminho) janela.arq.entrar(m.caminho);
            }
        }
    }

    // uma linha da vista Lista
    component LinhaDetalhes: Item {
        id: ld
        required property var modelData
        required property int index
        readonly property bool sel: janela.selecionadoEm(index)
        readonly property bool forte: sel && janela.focoNaVista
        width: ListView.view.contentWidth
        height: 24
        Rectangle {
            x: 8; width: parent.width - 16; height: parent.height
            radius: 5
            color: ld.sel ? (ld.forte ? t.acento : t.selInativa) : (largar.containsDrag || rld.containsMouse ? t.hover : "transparent")
            border.width: largar.containsDrag ? 2 : 0; border.color: t.acento
        }
        Row {
            x: 12; height: parent.height
            Item {
                width: janela.colunas.nome; height: parent.height
                Image {
                    id: icLd
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16; sourceSize: Qt.size(32, 32)
                    asynchronous: true
                    source: "image://icones/" + ld.modelData.icone
                    opacity: ld.modelData.nome.startsWith(".") ? 0.55 : 1
                }
                Image {
                    visible: ld.modelData.trancado
                    anchors.right: icLd.right; anchors.bottom: icLd.bottom; anchors.margins: -3
                    width: 10; height: 10; source: "image://icones/cadeado"
                }
                Rectangle {   // «O que mudou?»
                    visible: !!ld.modelData.mudanca && janela.arq.pagina !== "entrada"
                    x: 0; anchors.verticalCenter: parent.verticalCenter
                    width: 5; height: 5; radius: 2.5
                    color: janela.corMudanca(ld.modelData.mudanca)
                }
                Text {
                    id: nomeLd
                    visible: janela.renomearIndice !== ld.index
                    anchors.left: icLd.right; anchors.leftMargin: 7; anchors.right: bolasLd.left; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: ld.modelData.nome
                    color: ld.forte ? t.acentoTexto : t.texto; font.pixelSize: 13
                    elide: Text.ElideMiddle
                }
                Etiquetas { id: bolasLd; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                            lista: ld.modelData.etiquetas || [] }
                CampoRenomear {
                    visible: janela.renomearIndice === ld.index
                    anchors.left: icLd.right; anchors.leftMargin: 4; anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    indice: ld.index; nomeOriginal: ld.modelData.nome
                }
            }
            CelulaTexto { visible: janela.arq.pagina === "pesquisa"; largura: janela.colunas.local; texto: ld.modelData.local || ""; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.data; texto: ld.modelData.data; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.tamanho; texto: ld.modelData.tamanho || "--"; direita: true; forte: ld.forte }
            CelulaTexto { largura: janela.colunas.tipo; texto: ld.modelData.tipo; forte: ld.forte }
        }
        DropArea {
            id: largar
            anchors.fill: parent
            enabled: ld.modelData.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { janela.arq.largarEm(ld.index, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rld
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point inicio
            property bool arrastou: false
            onPressed: (r) => {
                vistaPasta.forceActiveFocus();
                inicio = Qt.point(r.x, r.y); arrastou = false;
                if (r.button === Qt.RightButton) {
                    if (!ld.sel) janela.clicar(ld.index, 0);
                    menuItem.indice = ld.index; menuItem.popup(); return;
                }
                if (!ld.sel || r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) janela.clicar(ld.index, r.modifiers);
            }
            onReleased: (r) => { if (!arrastou && r.button === Qt.LeftButton && !(r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) && janela.arq.selecao.length > 1) janela.clicar(ld.index, 0) }
            onPositionChanged: (r) => {
                if (pressed && !arrastou && Math.abs(r.x - inicio.x) + Math.abs(r.y - inicio.y) > 12) {
                    arrastou = true;
                    arrasto.comecar(ld.modelData.icone);
                }
            }
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) janela.abrirItem(ld.index) }
        }
    }

    component CelulaTexto: Item {
        property real largura
        property string texto
        property bool direita: false
        property bool forte: false
        width: visible ? largura : 0; height: parent.height
        Text {
            anchors.left: parent.left; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: parent.direita ? Text.AlignRight : Text.AlignLeft
            text: parent.texto; color: parent.forte ? t.acentoTexto : t.texto3; font.pixelSize: 13
            elide: Text.ElideRight
        }
    }

    // as bolinhas das etiquetas de um item
    component Etiquetas: Row {
        property var lista: []
        spacing: -3
        Repeater {
            model: parent.lista
            delegate: Rectangle {
                required property var modelData
                width: 10; height: 10; radius: 5
                color: modelData && modelData.icone && modelData.icone.startsWith("etq:") ? "#" + modelData.icone.split(":")[1] : Tema.c("#95a5a6")
                border.width: 1; border.color: t.fundo
            }
        }
    }

    // célula da vista Ícones (e da página Galeria): fundo cinzento atrás do ícone, nome numa pílula azul
    component CelulaIcone: Item {
        id: ci
        required property var modelData
        required property int index
        readonly property bool sel: janela.selecionadoEm(index)
        readonly property bool forte: sel && janela.focoNaVista
        readonly property bool fotos: janela.arq.pagina === "galeria"
        width: GridView.view.cellWidth; height: GridView.view.cellHeight
        Rectangle {   // o realce do ícone
            anchors.horizontalCenter: caixa.horizontalCenter; anchors.verticalCenter: caixa.verticalCenter
            width: caixa.width + 12; height: caixa.height + 12
            radius: 7
            color: ci.sel || largarC.containsDrag ? t.selIcone : rci.containsMouse ? t.hover : "transparent"
            border.width: largarC.containsDrag ? 2 : 0; border.color: t.acento
        }
        Item {
            id: caixa
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: grelha.lado; height: grelha.lado
            Image {
                id: miniatura
                anchors.fill: parent
                visible: ci.modelData.miniatura && status === Image.Ready
                source: ci.modelData.miniatura ? "image://miniaturas/" + encodeURIComponent(ci.modelData.caminho) : ""
                sourceSize: Qt.size(220, 220)
                fillMode: ci.fotos ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                asynchronous: true
                cache: true
            }
            Rectangle {   // moldura branca das fotos (como as miniaturas do Finder)
                visible: miniatura.visible && !ci.fotos
                x: (parent.width - miniatura.paintedWidth) / 2 - 2; y: (parent.height - miniatura.paintedHeight) / 2 - 2
                width: miniatura.paintedWidth + 4; height: miniatura.paintedHeight + 4
                color: "transparent"; border.width: 2; border.color: t.e ? Tema.c("#3a3a3c") : Tema.c("#ffffff")
                Rectangle { anchors.fill: parent; anchors.margins: -1; color: "transparent"; border.width: 1; border.color: Tema.rgba(0, 0, 0, 0.15) }
            }
            Image {
                anchors.fill: parent
                visible: !miniatura.visible
                sourceSize: Qt.size(192, 192)
                asynchronous: true
                source: "image://icones/" + ci.modelData.icone
                opacity: ci.modelData.nome.startsWith(".") ? 0.55 : 1
            }
            Image {
                visible: ci.modelData.trancado
                anchors.right: parent.right; anchors.bottom: parent.bottom
                width: parent.width / 3; height: width; source: "image://icones/cadeado"
            }
            Rectangle {   // «O que mudou?»: novo, alterado ou com outro nome
                visible: !!ci.modelData.mudanca && janela.arq.pagina !== "entrada"
                x: -3; y: -3; width: 12; height: 12; radius: 6
                color: janela.corMudanca(ci.modelData.mudanca)
                border.width: 2; border.color: t.fundo
            }
            Rectangle {   // vídeo: o "play" por cima
                visible: ci.modelData.video && miniatura.visible
                anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: Tema.rgba(0, 0, 0, 0.55)
                Ico { anchors.centerIn: parent; nome: "avancar"; lado: 14; cor: Tema.c("#ffffff") }
            }
        }
        // o nome: em duas linhas no máximo, numa pílula azul quando selecionado
        Rectangle {
            visible: !ci.fotos && janela.renomearIndice !== ci.index
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: caixa.bottom; anchors.topMargin: 9
            width: Math.min(parent.width - 8, nomeCi.contentWidth + 10); height: nomeCi.contentHeight + 3
            radius: 4
            color: ci.sel ? (ci.forte ? t.acento : t.selInativa) : rci.containsMouse ? t.hover : "transparent"
            Text {
                id: nomeCi
                anchors.centerIn: parent
                width: ci.width - 18
                horizontalAlignment: Text.AlignHCenter
                text: ci.modelData.nome
                color: ci.forte ? t.acentoTexto : t.texto; font.pixelSize: 12
                wrapMode: Text.WrapAnywhere; maximumLineCount: ci.sel ? 4 : 2; elide: Text.ElideMiddle
            }
        }
        Etiquetas {
            visible: !ci.fotos
            anchors.top: caixa.bottom; anchors.topMargin: -2; anchors.right: caixa.right
            lista: ci.modelData.etiquetas || []
        }
        CampoRenomear {
            visible: janela.renomearIndice === ci.index
            anchors.top: caixa.bottom; anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 8
            indice: ci.index; nomeOriginal: ci.modelData.nome
        }
        DropArea {
            id: largarC
            anchors.fill: parent
            enabled: ci.modelData.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { janela.arq.largarEm(ci.index, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rci
            anchors.fill: parent; anchors.margins: 3
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point inicio
            property bool arrastou: false
            onPressed: (r) => {
                vistaPasta.forceActiveFocus();
                inicio = Qt.point(r.x, r.y); arrastou = false;
                if (r.button === Qt.RightButton) {
                    if (!ci.sel) janela.clicar(ci.index, 0);
                    menuItem.indice = ci.index; menuItem.popup(); return;
                }
                if (!ci.sel || r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) janela.clicar(ci.index, r.modifiers);
            }
            onReleased: (r) => { if (!arrastou && r.button === Qt.LeftButton && !(r.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) && janela.arq.selecao.length > 1) janela.clicar(ci.index, 0) }
            onPositionChanged: (r) => {
                if (pressed && !arrastou && Math.abs(r.x - inicio.x) + Math.abs(r.y - inicio.y) > 12) {
                    arrastou = true;
                    arrasto.comecar(ci.modelData.icone);
                }
            }
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) janela.abrirItem(ci.index) }
        }
    }

    // ---- vista Colunas -------------------------------------------------------------------------------
    // uma linha de uma coluna
    component LinhaColuna: Item {
        id: lc
        property var dados: ({})
        property bool marcado: false       // é a pasta aberta na coluna seguinte
        property bool forte: false
        property bool renomear: false
        property int indice: -1
        signal premido(var r)
        signal duplo()
        width: ListView.view ? ListView.view.width : 200
        height: 24
        Rectangle {
            x: 6; width: parent.width - 12; height: parent.height; radius: 5
            color: lc.marcado ? (lc.forte ? t.acento : t.selInativa) : (largarLc.containsDrag || rlc.containsMouse ? t.hover : "transparent")
            border.width: largarLc.containsDrag ? 2 : 0; border.color: t.acento
        }
        Image {
            id: icLc
            x: 14; anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; sourceSize: Qt.size(32, 32)
            asynchronous: true
            source: lc.dados.icone ? "image://icones/" + lc.dados.icone : ""
        }
        Text {
            visible: !lc.renomear
            anchors.left: icLc.right; anchors.leftMargin: 7; anchors.right: setaLc.left; anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: lc.dados.nome || ""
            color: lc.marcado && lc.forte ? t.acentoTexto : t.texto; font.pixelSize: 13
            elide: Text.ElideMiddle
        }
        CampoRenomear {
            visible: lc.renomear
            anchors.left: icLc.right; anchors.leftMargin: 4; anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            indice: lc.indice; nomeOriginal: lc.dados.nome || ""
        }
        IcoF {
            id: setaLc
            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
            visible: !!lc.dados.pasta
            nome: "chevD"; lado: 10; espessura: 2.4
            cor: lc.marcado && lc.forte ? t.acentoTexto : t.texto3
        }
        DropArea {
            id: largarLc
            anchors.fill: parent
            enabled: !!lc.dados.pasta
            keys: ["text/uri-list"]
            onDropped: (d) => { janela.arq.largarPara(lc.dados.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rlc
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (r) => lc.premido(r)
            onDoubleClicked: (r) => { if (r.button === Qt.LeftButton) lc.duplo() }
        }
    }

    // coluna de uma pasta que não é a atual (as de cima, ou a pasta selecionada à direita)
    Component {
        id: colunaPasta
        Rectangle {
            id: cp
            readonly property int k: parent ? parent.k : 0
            readonly property bool filha: k > vistaColunas.anteriores.length
            readonly property string pasta: filha ? (vistaColunas.filha ? vistaColunas.filha.caminho : "") : (vistaColunas.anteriores[k] ? vistaColunas.anteriores[k].caminho : "")
            readonly property string seguinte: filha ? "" : (k + 1 < vistaColunas.anteriores.length ? vistaColunas.anteriores[k + 1].caminho : janela.arq.caminho)
            width: 230; height: parent ? parent.height : 0
            color: t.fundo
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
            ListView {
                anchors.fill: parent; anchors.topMargin: 4; anchors.rightMargin: 1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: { janela.arq.ocultos; janela.arq.caminho; return cp.pasta ? janela.arq.listarPasta(cp.pasta) : [] }
                ScrollBar.vertical: BarraRolar {}
                delegate: LinhaColuna {
                    required property var modelData
                    dados: modelData
                    marcado: !cp.filha && modelData.caminho === cp.seguinte
                    forte: false
                    onPremido: (r) => {
                        vistaPasta.forceActiveFocus();
                        // entra na pasta desta coluna e seleciona o item (assim o resto continua a funcionar)
                        const nome = modelData.nome;
                        janela.arq.entrar(cp.pasta);
                        janela.arq.selecionarPorNome(nome);
                        if (r.button === Qt.RightButton && janela.arq.selecao.length === 1) { menuItem.indice = janela.arq.selecao[0]; menuItem.popup(); }
                    }
                    onDuplo: if (!modelData.pasta && janela.arq.selecao.length === 1) janela.abrirItem(janela.arq.selecao[0])
                }
            }
            MouseArea {   // clicar no vazio da coluna: volta a essa pasta
                z: -1
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (r) => { vistaPasta.forceActiveFocus(); janela.arq.entrar(cp.pasta); if (r.button === Qt.RightButton) menuFundo.popup() }
            }
        }
    }

    // a coluna da pasta atual: é a lista "a sério" (seleção, menus, arrastar, mudar o nome)
    Component {
        id: colunaAtual
        Rectangle {
            width: 250; height: parent ? parent.height : 0
            color: t.fundo
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: t.linha }
            ListView {
                id: listaCol
                anchors.fill: parent; anchors.topMargin: 4; anchors.rightMargin: 1
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: janela.itensJs
                ScrollBar.vertical: BarraRolar {}
                Connections {
                    target: janela
                    function onMostrarNaColuna(i) { listaCol.positionViewAtIndex(i, ListView.Contain) }
                }
                delegate: LinhaColuna {
                    id: lcA
                    required property var modelData
                    required property int index
                    dados: modelData
                    indice: index
                    marcado: janela.selecionadoEm(index)
                    forte: janela.focoNaVista
                    renomear: janela.renomearIndice === index
                    onPremido: (r) => {
                        vistaPasta.forceActiveFocus();
                        if (r.button === Qt.RightButton) {
                            if (!marcado) janela.clicar(index, 0);
                            menuItem.indice = index; menuItem.popup(); return;
                        }
                        janela.clicar(index, r.modifiers);
                    }
                    onDuplo: janela.abrirItem(index)
                }
            }
            MouseArea {
                z: -1
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (r) => { vistaPasta.forceActiveFocus(); janela.arq.limparSelecao(); if (r.button === Qt.RightButton) menuFundo.popup() }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: 40
                visible: janela.itensJs.length === 0
                text: "Vazia"; color: t.texto3; font.pixelSize: 12
            }
        }
    }

    // a última coluna quando se seleciona um ficheiro: a pré-visualização e os dados
    Component {
        id: colunaPrevia
        Item {
            readonly property var it: vistaColunas.previa || ({})
            width: Math.max(280, filaColunas.width - (vistaColunas.anteriores.length * 230 + 250))
            height: parent ? parent.height : 0
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 320)
                spacing: 10
                Item {
                    width: parent.width; height: Math.min(260, width)
                    Image {
                        id: fotoPrev
                        anchors.fill: parent
                        visible: !!it.miniatura && status === Image.Ready
                        source: it.miniatura ? "image://miniaturas/" + encodeURIComponent(it.caminho) : ""
                        sourceSize: Qt.size(520, 520)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 128; height: 128; sourceSize: Qt.size(256, 256)
                        visible: !fotoPrev.visible
                        source: it.icone ? "image://icones/" + it.icone : ""
                    }
                }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere
                       text: it.nome || ""; color: t.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter
                       text: [it.tipo, it.tamanho].filter(x => !!x).join(" — "); color: t.texto3; font.pixelSize: 12 }
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text { text: "Informações"; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                Row {
                    width: parent.width
                    Text { width: parent.width / 2; text: "Modificado"; color: t.texto3; font.pixelSize: 12 }
                    Text { width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: it.data || ""; color: t.texto; font.pixelSize: 12 }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: txtMaisInfo.implicitWidth + 24; height: 26; radius: 6
                    color: rMaisInfo.containsMouse ? t.hover : t.segFundo
                    Text { id: txtMaisInfo; anchors.centerIn: parent; text: "Mais…"; color: t.texto; font.pixelSize: 12 }
                    MouseArea { id: rMaisInfo; anchors.fill: parent; hoverEnabled: true
                                onClicked: propriedades.abrirPara(janela.arq.selecao.length === 1 ? janela.arq.selecao[0] : -1) }
                }
            }
        }
    }

    // ---- pré-visualização rápida (Espaço) ---------------------------------------------------------------
    Popup {
        id: rapida
        property int indice: -1
        readonly property var it: indice >= 0 && indice < janela.itensJs.length ? janela.itensJs[indice] : null
        readonly property bool imagem: !!it && !it.pasta && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?)$/i.test(it.nome)
        readonly property bool texto: !!it && !it.pasta && /\.(txt|md|markdown|py|js|ts|json|qml|c|h|cpp|hpp|sh|conf|ini|cfg|log|csv|xml|html?|css|desktop|service|ya?ml|toml|rs|go|java|lua|rb|pl|sql)$/i.test(it.nome)
        property string conteudo: ""
        function abrirCaminho(cam) {
            dados = {};
            caminho = cam;
            janela.arq.detalhesCaminho(cam);
            open();
        }
        function abrirPara(i) {
            indice = i;
            rapida.conteudo = "";   // (12/12: «conteudo» sozinho é o id de outro elemento)
            if (texto) {
                const x = new XMLHttpRequest();
                x.onreadystatechange = function() {
                    if (x.readyState === XMLHttpRequest.DONE) rapida.conteudo = (x.responseText || "").substring(0, 60000);
                };
                try { x.open("GET", "file://" + it.caminho.split("/").map(encodeURIComponent).join("/")); x.send(); } catch (e) {}
            }
            if (!visible) open();
            caixaRapida.forceActiveFocus();
        }
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(janela.width - 80, 900); height: Math.min(janela.height - 80, 680)
        padding: 0
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onClosed: vistaPasta.forceActiveFocus()
        enter: Transition { NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 140; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
        background: Rectangle { radius: 12; color: t.e ? Tema.c("#2a2a2c") : Tema.c("#f4f4f6"); border.width: 0.5; border.color: t.menuBorda }
        contentItem: Item {
            id: caixaRapida
            focus: true
            Keys.onPressed: (ev) => {
                if (ev.key === Qt.Key_Space || ev.key === Qt.Key_Escape) { rapida.close(); ev.accepted = true; return; }
                const n = janela.itensJs.length;
                let novo = -1;
                if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) novo = Math.min(n - 1, rapida.indice + 1);
                else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) novo = Math.max(0, rapida.indice - 1);
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { const i = rapida.indice; rapida.close(); janela.abrirItem(i); ev.accepted = true; return; }
                if (novo >= 0) { janela.arq.selecionar(novo, false); janela.ancora = novo; janela.mostrarIndice(novo); rapida.abrirPara(novo); ev.accepted = true; }
            }
            // barra de cima: fechar, nome, abrir
            Item {
                id: topoRapida
                width: parent.width; height: 44
                Rectangle {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26; radius: 13
                    color: rFechaR.containsMouse ? t.hover : "transparent"
                    IcoF { anchors.centerIn: parent; nome: "x"; lado: 14; cor: t.texto2; espessura: 2 }
                    MouseArea { id: rFechaR; anchors.fill: parent; hoverEnabled: true; onClicked: rapida.close() }
                }
                Text {
                    anchors.centerIn: parent; width: parent.width - 260
                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                    text: rapida.it ? rapida.it.nome : ""; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold
                }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    width: txtAbrirR.implicitWidth + 24; height: 26; radius: 6
                    color: rAbrirR.containsMouse ? t.hover : t.segFundo
                    Text { id: txtAbrirR; anchors.centerIn: parent; text: "Abrir"; color: t.texto; font.pixelSize: 12 }
                    MouseArea { id: rAbrirR; anchors.fill: parent; hoverEnabled: true
                                onClicked: { const i = rapida.indice; rapida.close(); janela.abrirItem(i) } }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
            }
            Item {
                anchors.top: topoRapida.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 16
                Image {
                    id: fotoRapida
                    anchors.fill: parent
                    visible: rapida.visible && rapida.imagem && status === Image.Ready
                    source: rapida.visible && rapida.imagem ? "file://" + rapida.it.caminho.split("/").map(encodeURIComponent).join("/") : ""
                    sourceSize: Qt.size(1600, 1600)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                }
                Image {   // vídeos e imagens que o Qt não abre: a miniatura
                    id: miniRapida
                    anchors.fill: parent
                    visible: rapida.visible && !fotoRapida.visible && !!rapida.it && rapida.it.miniatura && status === Image.Ready
                    source: rapida.visible && rapida.it && rapida.it.miniatura && !rapida.imagem ? "image://miniaturas/" + encodeURIComponent(rapida.it.caminho) : ""
                    sourceSize: Qt.size(900, 900)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Flickable {
                    anchors.fill: parent
                    visible: rapida.texto && rapida.conteudo !== ""
                    contentHeight: txtRapida.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BarraRolar {}
                    Rectangle { width: parent.width; height: Math.max(txtRapida.height, parent.height); radius: 6; color: t.fundo }
                    Text {
                        id: txtRapida
                        x: 14; width: parent.width - 28; topPadding: 12; bottomPadding: 12
                        text: rapida.conteudo
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        color: t.texto; font.family: "monospace"; font.pixelSize: 12
                    }
                }
                Column {   // o resto: ícone grande e os dados
                    anchors.centerIn: parent
                    visible: !fotoRapida.visible && !miniRapida.visible && !(rapida.texto && rapida.conteudo !== "")
                    spacing: 12
                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 160; height: 160; sourceSize: Qt.size(320, 320)
                        source: rapida.it ? "image://icones/" + rapida.it.icone : ""
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: rapida.it ? rapida.it.nome : ""
                           color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter
                           text: rapida.it ? [rapida.it.tipo, rapida.it.tamanho, "Modificado: " + rapida.it.data].filter(x => !!x).join("\n") : ""
                           horizontalAlignment: Text.AlignHCenter; color: t.texto3; font.pixelSize: 12; lineHeight: 1.3 }
                }
            }
        }
    }

    // mudar o nome no sítio (F2): seleciona o nome sem a extensão, como no Windows
    component CampoRenomear: Rectangle {
        id: cr
        property int indice
        property string nomeOriginal
        height: 26; radius: 3
        color: t.campo
        border.width: 1; border.color: t.acento
        onVisibleChanged: if (visible) {
            entrada.text = nomeOriginal;
            entrada.forceActiveFocus();
            const p = nomeOriginal.lastIndexOf(".");
            entrada.select(0, p > 0 ? p : nomeOriginal.length);
        }
        TextInput {
            id: entrada
            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
            verticalAlignment: TextInput.AlignVCenter
            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
            font.pixelSize: 13; font.family: t.letra
            clip: true
            onAccepted: {
                const i = cr.indice, novo = text, antigo = cr.nomeOriginal;
                janela.renomearIndice = -1;
                vistaPasta.forceActiveFocus();
                if (novo !== antigo && novo.trim()) janela.arq.renomear(i, novo);
            }
            Keys.onEscapePressed: { janela.renomearIndice = -1; vistaPasta.forceActiveFocus() }
            onActiveFocusChanged: if (!activeFocus && typeof janela !== "undefined" && janela.renomearIndice === cr.indice) {
                const i = cr.indice, novo = text, antigo = cr.nomeOriginal;
                janela.renomearIndice = -1;
                if (novo !== antigo && novo.trim()) janela.arq.renomear(i, novo);
            }
        }
    }

    // arrastar ficheiros (para outras pastas, outros separadores ou outros programas)
    Item {
        id: arrasto
        width: 72; height: 72
        visible: false
        property string icone: ""
        property int quantos: 1
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        // a imagem que acompanha o rato: o ícone e, com vários itens, quantos são (desenhada no janela.arq.py)
        Drag.imageSource: icone ? "image://arrasto/" + encodeURIComponent(icone + "|" + quantos) : ""
        Drag.hotSpot.x: 20; Drag.hotSpot.y: 20
        function comecar(ic) {
            icone = ic;
            quantos = Math.max(1, janela.arq.selecao.length);
            const u = janela.arq.urlsDaSelecao();
            if (!u) return;
            Drag.mimeData = { "text/uri-list": u.split("\n").join("\r\n") + "\r\n", "text/plain": u };
            Drag.active = true;
            Drag.active = false;
        }
    }

    // ---- páginas especiais ---------------------------------------------------------------------------
    Component {
        id: paginaInicio
        Flickable {
            contentHeight: colInicio.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colInicio
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Acesso rápido" }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: janela.arq.dadosPagina.rapido || []
                        delegate: Mosaico { required property var modelData; dados: modelData; sub: "Armazenado localmente"; fixado: true }
                    }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Recentes" }
                Rectangle {
                    width: parent.width; height: 32; color: "transparent"
                    Row {
                        x: 10; height: parent.height
                        Text { width: Math.max(220, colInicio.width * 0.42); anchors.verticalCenter: parent.verticalCenter; text: "Nome"; color: t.texto2; font.pixelSize: 12 }
                        Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Data de modificação"; color: t.texto2; font.pixelSize: 12 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Localização do ficheiro"; color: t.texto2; font.pixelSize: 12 }
                    }
                }
                Repeater {
                    model: janela.arq.dadosPagina.recentes || []
                    delegate: Rectangle {
                        required property var modelData
                        width: colInicio.width; height: 34; radius: 4
                        color: rRec.containsMouse ? t.hover : "transparent"
                        Row {
                            x: 10; height: parent.height
                            Item {
                                width: Math.max(220, colInicio.width * 0.42); height: parent.height
                                Image { id: icRec; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; sourceSize: Qt.size(40, 40)
                                        source: "image://icones/" + modelData.icone }
                                Text { anchors.left: icRec.right; anchors.leftMargin: 10; anchors.right: parent.right; anchors.rightMargin: 10
                                       anchors.verticalCenter: parent.verticalCenter; text: modelData.nome; color: t.texto; font.pixelSize: 13; elide: Text.ElideRight }
                            }
                            Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: modelData.data; color: t.texto3; font.pixelSize: 13 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.caminho.substring(0, modelData.caminho.lastIndexOf("/")).replace(janela.arq.casa, "~")
                                   color: t.texto3; font.pixelSize: 13; elide: Text.ElideMiddle; width: colInicio.width * 0.4 }
                        }
                        MouseArea { id: rRec; anchors.fill: parent; hoverEnabled: true
                                    onDoubleClicked: Qt.openUrlExternally("file://" + modelData.caminho) }
                    }
                }
                Text { visible: !(janela.arq.dadosPagina.recentes || []).length; x: 10; text: "Os ficheiros que abrir aparecem aqui."; color: t.texto3; font.pixelSize: 13 }
            }
        }
    }

    Component {
        id: paginaComputador
        Flickable {
            contentHeight: colComp.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: menuComputador.popup() }
            Column {
                id: colComp
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Pastas" }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater { model: janela.arq.dadosPagina.pastas || []
                               delegate: Mosaico { required property var modelData; dados: modelData; sub: "" } }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Dispositivos e unidades" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: janela.arq.dadosPagina.unidades || []; delegate: MosaicoUnidade {} }
                }
                Item { width: 1; height: 8 }
                TituloSecao { texto: "Localizações de rede" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: janela.arq.dadosPagina.redes || []; delegate: MosaicoRede {} }
                    BotaoAdicionarRede {}
                }
            }
        }
    }

    Component {
        id: paginaRede
        Flickable {
            contentHeight: colRede.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colRede
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Localizações de rede guardadas" }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater { model: janela.arq.dadosPagina.redes || []; delegate: MosaicoRede {} }
                    BotaoAdicionarRede {}
                }
                Item { width: 1; height: 8 }
                Row {
                    spacing: 12
                    TituloSecao { texto: "Computadores na rede" }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !!janela.arq.dadosPagina.aProcurar; text: "A procurar…"; color: t.texto3; font.pixelSize: 12 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; visible: !janela.arq.dadosPagina.aProcurar
                        text: "Procurar outra vez"; color: t.acento; font.pixelSize: 12
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: janela.arq.procurarRede() }
                    }
                }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: janela.arq.dadosPagina.servidores || []
                        delegate: MosaicoGrande {
                            required property var modelData
                            icone: "win:servidor"; titulo: modelData.nome; sub: modelData.ip || modelData.host
                            onAbrir: janela.arq.explorarServidor(modelData.host, "", "", "")
                        }
                    }
                }
                Text {
                    visible: !janela.arq.dadosPagina.aProcurar && !(janela.arq.dadosPagina.servidores || []).length
                    width: parent.width; wrapMode: Text.Wrap
                    text: "Não encontrei computadores com pastas partilhadas. Se souber o nome ou o IP, escreva \\\\servidor na barra de endereço, ou use \"Mapear unidade de rede\"."
                    color: t.texto3; font.pixelSize: 13
                }
            }
        }
    }

    Component {
        id: paginaServidor
        Flickable {
            contentHeight: colServ.height + 40
            clip: true
            ScrollBar.vertical: BarraRolar {}
            Column {
                id: colServ
                x: 24; y: 16
                width: parent.width - 48
                spacing: 10
                TituloSecao { texto: "Pastas partilhadas em \\\\" + (janela.arq.dadosPagina.host || "") }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: janela.arq.dadosPagina.partilhas || []
                        delegate: MosaicoGrande {
                            required property var modelData
                            icone: "win:pasta-rede"; titulo: modelData.nome; sub: modelData.comentario
                            onAbrir: janela.arq.abrirPartilha(janela.arq.dadosPagina.host, modelData.nome)
                            onMenu: { mapear.abrir("\\\\" + janela.arq.dadosPagina.host + "\\" + modelData.nome) }
                        }
                    }
                }
            }
        }
    }

    component TituloSecao: Row {
        property string texto
        spacing: 6
        Ico { anchors.verticalCenter: parent.verticalCenter; nome: "setaBaixo"; lado: 12; cor: t.texto2 }
        Text { text: parent.texto; color: t.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
    }

    // mosaico de pasta (Acesso rápido / Pastas)
    component Mosaico: Rectangle {
        id: mo
        property var dados
        property string sub: ""
        property bool fixado: false
        width: 150; height: 132; radius: 6
        color: rmo.pressed ? t.carregado : rmo.containsMouse ? t.hover : "transparent"
        Image { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 64; height: 64; sourceSize: Qt.size(128, 128)
                source: "image://icones/" + mo.dados.icone }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 84; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter
               text: mo.dados.nome; color: t.texto; font.pixelSize: 13; elide: Text.ElideRight }
        Row {
            visible: mo.sub !== ""
            anchors.horizontalCenter: parent.horizontalCenter; y: 104; spacing: 4
            Text { text: mo.sub; color: t.texto3; font.pixelSize: 11 }
            Ico { visible: mo.fixado; nome: "fixar"; lado: 11; cor: t.texto3; anchors.verticalCenter: parent.verticalCenter }
        }
        DropArea {
            anchors.fill: parent; keys: ["text/uri-list"]
            onDropped: (d) => { janela.arq.largarPara(mo.dados.caminho, d.urls.map(u => u.toString()).join("\n"), d.source !== null); d.acceptProposedAction() }
        }
        MouseArea {
            id: rmo; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: (r) => {
                if (r.button === Qt.RightButton) { menuNav.alvo = { caminho: mo.dados.caminho, nome: mo.dados.nome, fixado: mo.fixado, removivel: true }; menuNav.popup(); }
                else if (r.button === Qt.MiddleButton) janela.novoSeparador(mo.dados.caminho);
            }
            onDoubleClicked: janela.arq.entrar(mo.dados.caminho)
        }
    }

    // mosaico de unidade com a barra do espaço usado (Este computador)
    component MosaicoUnidade: Rectangle {
        id: mu
        required property var modelData
        width: 300; height: 76; radius: 6
        color: rmu.pressed ? t.carregado : rmu.containsMouse ? t.hover : "transparent"
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 52; sourceSize: Qt.size(104, 104)
                source: "image://icones/" + mu.modelData.icone; opacity: mu.modelData.montado ? 1 : 0.6 }
        Column {
            x: 72; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 84
            spacing: 5
            Text { width: parent.width; elide: Text.ElideRight; color: t.texto; font.pixelSize: 13
                   text: mu.modelData.nome + (mu.modelData.ponto && mu.modelData.ponto !== "/" ? "" : "") + "  (" + (mu.modelData.ponto || mu.modelData.dispositivo) + ")" }
            Rectangle {
                visible: mu.modelData.montado
                width: parent.width; height: 12
                color: t.e ? Tema.c("#3a3a3a") : Tema.c("#e6e6e6")
                border.width: 1; border.color: t.e ? Tema.c("#4a4a4a") : Tema.c("#bcbcbc")
                Rectangle {
                    x: 1; y: 1; height: parent.height - 2
                    width: Math.max(0, (parent.width - 2) * mu.modelData.usado)
                    color: mu.modelData.usado > 0.9 ? Tema.c("#da3b01") : (t.e ? Tema.c("#26a0da") : Tema.c("#26a0da"))
                }
            }
            Text { color: t.texto3; font.pixelSize: 12; text: mu.modelData.texto }
        }
        MouseArea {
            id: rmu; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (r) => { if (r.button === Qt.RightButton) { menuUnidade.alvo = mu.modelData; menuUnidade.popup() } }
            onDoubleClicked: janela.arq.abrirUnidade(mu.modelData.dispositivo)
        }
    }

    component MosaicoRede: MosaicoGrande {
        id: mr
        required property var modelData
        required property int index
        icone: "win:disco-rede"
        titulo: modelData.nome
        sub: modelData.ligado ? "Ligada" : "Desligada — clique para ligar"
        esbatido: !modelData.ligado
        onAbrir: modelData.ligado ? janela.arq.entrar(modelData.caminho) : janela.arq.ligarRede(index)
        onMenu: { menuRede.indice = index; menuRede.dados = modelData; menuRede.popup() }
    }

    component MosaicoGrande: Rectangle {
        id: mg
        property string icone
        property string titulo
        property string sub
        property bool esbatido: false
        signal abrir()
        signal menu()
        width: 300; height: 64; radius: 6
        color: rmg.pressed ? t.carregado : rmg.containsMouse ? t.hover : "transparent"
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; sourceSize: Qt.size(88, 88)
                source: "image://icones/" + mg.icone; opacity: mg.esbatido ? 0.55 : 1 }
        Column {
            x: 64; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 74; spacing: 3
            Text { width: parent.width; elide: Text.ElideRight; text: mg.titulo; color: t.texto; font.pixelSize: 13 }
            Text { width: parent.width; elide: Text.ElideRight; text: mg.sub; color: t.texto3; font.pixelSize: 12; visible: text !== "" }
        }
        MouseArea {
            id: rmg; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (r) => { if (r.button === Qt.RightButton) mg.menu() }
            onDoubleClicked: mg.abrir()
        }
    }

    component BotaoAdicionarRede: Rectangle {
        width: 300; height: 64; radius: 6
        color: rbar.containsMouse ? t.hover : "transparent"
        border.width: 1; border.color: t.linha
        Row {
            anchors.centerIn: parent; spacing: 10
            Ico { anchors.verticalCenter: parent.verticalCenter; nome: "mais"; lado: 16; cor: t.acento }
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Mapear unidade de rede"; color: t.texto; font.pixelSize: 13 }
        }
        MouseArea { id: rbar; anchors.fill: parent; hoverEnabled: true; onClicked: mapear.abrir("") }
    }

    // ---- painel de detalhes -------------------------------------------------------------------------
    component PainelDetalhes: Item {
        clip: true
        readonly property var d: janela.detalhe || ({})
        Flickable {
            anchors.fill: parent
            contentHeight: colDet.height + 30
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: colDet
                x: 18; y: 18; width: parent.width - 36
                spacing: 14
                Item {
                    width: parent.width; height: 170
                    Image {
                        id: fotoDet
                        anchors.fill: parent
                        visible: status === Image.Ready && !!d.caminho && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?)$/i.test(d.caminho || "")
                        source: visible || (d.caminho && /\.(jpe?g|png|webp|gif|bmp|avif|svg|tiff?|mp4|mkv|webm|mov)$/i.test(d.caminho)) ? "image://miniaturas/" + encodeURIComponent(d.caminho) : ""
                        sourceSize: Qt.size(300, 300)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Image {
                        anchors.centerIn: parent; width: 112; height: 112; sourceSize: Qt.size(224, 224)
                        visible: !fotoDet.visible
                        source: d.icone ? "image://icones/" + d.icone : "image://icones/" + janela.arq.iconeAtual
                    }
                }
                Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: d.nome || janela.arq.titulo; color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
                Rectangle { width: parent.width; height: 1; color: t.linha }
                Text { text: "Detalhes"; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
                Repeater {
                    model: d.caminho ? [["Tipo", d.tipo], ["Tamanho", d.tamanho], ["Conteúdo", d.conteudo], ["Localização", d.local],
                                        ["Data de modificação", d.modificado], ["Data de criação", d.criado], ["Dono", d.dono]] : []
                    delegate: Column {
                        required property var modelData
                        visible: !!modelData[1]
                        width: colDet.width; spacing: 2
                        Text { text: modelData[0]; color: t.texto3; font.pixelSize: 12 }
                        Text { width: parent.width; wrapMode: Text.WrapAnywhere; text: modelData[1] || ""; color: t.texto; font.pixelSize: 13 }
                    }
                }
                Text { visible: !d.caminho; width: parent.width; wrapMode: Text.Wrap; text: "Selecione um ficheiro para ver os detalhes."; color: t.texto3; font.pixelSize: 13 }
            }
        }
    }

    // ======================================================================================================
    // aspeto Carinae: ver o ficheiro na metade da direita (um clique)
    // ======================================================================================================
    component PainelVer: Rectangle {
        id: pv
        color: t.fundo
        readonly property var it: janela.itemVer
        readonly property string tipo: it ? janela.tipoVer(it.nome) : ""
        readonly property var d: (janela.detalhe && it && janela.detalhe.caminho === it.caminho) ? janela.detalhe : ({})
        property real zoom: 1
        property string textoVer: ""
        function anfitriao(u) { return (u || "").replace(/^[a-z]+:\/\//i, "").split("/")[0] }
        function ampliar(f) {
            if (tipo === "pdf" && carregador.item) carregador.item.ampliar(f);
            else zoom = Math.max(0.2, Math.min(8, zoom * f));
        }
        function lerTexto() {
            textoVer = "";
            if (tipo !== "texto" || !it) return;
            if (it.tamanhoNum > 1048576) { textoVer = "Este ficheiro é grande demais para ver aqui (" + it.tamanho + "). Use «Abrir»."; return; }
            const alvo = it.caminho;
            const x = new XMLHttpRequest();
            x.onreadystatechange = function() {
                if (x.readyState === XMLHttpRequest.DONE && pv.it && pv.it.caminho === alvo) pv.textoVer = x.responseText || "";
            };
            x.open("GET", janela.urlFicheiro(alvo));
            x.send();
        }
        onItChanged: { zoom = 1; lerTexto() }

        Rectangle { z: 5; width: 1; height: parent.height; color: t.linha }

        // cabeçalho: o ficheiro, o zoom, Abrir e fechar
        Rectangle {
            id: cabVer
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 1
            height: 56
            color: t.barra
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: t.linha }
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10
                spacing: 8
                Image {
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                    sourceSize: Qt.size(60, 60)
                    source: pv.it ? "image://icones/" + pv.it.icone : ""
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { width: parent.width; text: pv.it ? pv.it.nome : ""; color: t.texto; font.pixelSize: 14; font.weight: Font.Bold; elide: Text.ElideMiddle }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        color: t.texto3; font.pixelSize: 12
                        text: {
                            if (!pv.it) return "";
                            let partes = [];
                            if (pv.tipo === "pdf" && carregador.item && carregador.item.paginas > 0)
                                partes.push("Página " + carregador.item.pagina + " de " + carregador.item.paginas);
                            if (pv.it.tamanho) partes.push(pv.it.tamanho);
                            if (pv.d.origem) partes.push("veio de " + pv.anfitriao(pv.d.origem));
                            else partes.push(pv.it.data);
                            return partes.join("  ·  ");
                        }
                    }
                }
                BotaoIco { visible: pv.tipo === "pdf" || pv.tipo === "foto"; nomeIco: "menos"; dica: "Diminuir"; onClicado: pv.ampliar(1 / 1.25) }
                Text {
                    visible: pv.tipo === "pdf" || pv.tipo === "foto"
                    Layout.preferredWidth: 42; horizontalAlignment: Text.AlignHCenter
                    text: Math.round(100 * (pv.tipo === "pdf" && carregador.item ? carregador.item.escala : pv.zoom)) + "%"
                    color: t.texto2; font.pixelSize: 12
                }
                BotaoIco { visible: pv.tipo === "pdf" || pv.tipo === "foto"; nomeIco: "mais"; dica: "Aumentar"; onClicado: pv.ampliar(1.25) }
                Rectangle {
                    Layout.preferredWidth: txtAbrir.implicitWidth + 28; Layout.preferredHeight: 30
                    radius: 15
                    color: rAbrir.pressed ? Qt.darker(t.acento, 1.15) : t.acento
                    Text { id: txtAbrir; anchors.centerIn: parent; text: "Abrir"; color: t.acentoTexto; font.pixelSize: 13; font.weight: Font.DemiBold }
                    MouseArea { id: rAbrir; anchors.fill: parent; onClicked: if (janela.arq.selecao.length === 1) janela.abrirItem(janela.arq.selecao[0]) }
                }
                BotaoIco { nomeIco: "x"; dica: "Fechar a vista (volta no próximo clique)"; onClicado: janela.verFechado = true }
            }
        }

        // o ficheiro
        Item {
            id: corpoVer
            anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 1
            anchors.top: cabVer.bottom; anchors.bottom: passaporte.top
            clip: true

            // foto (a roda do rato com Ctrl aproxima)
            Rectangle { anchors.fill: parent; visible: pv.tipo === "foto"; color: t.e ? "#121018" : "#efecf6" }
            Flickable {
                id: flFoto
                anchors.fill: parent
                visible: pv.tipo === "foto"
                contentWidth: Math.max(width, foto.paintedWidth * pv.zoom)
                contentHeight: Math.max(height, foto.paintedHeight * pv.zoom)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Image {
                    id: foto
                    width: flFoto.width - 32; height: flFoto.height - 32
                    x: (flFoto.contentWidth - width) / 2; y: (flFoto.contentHeight - height) / 2
                    scale: pv.zoom
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                    sourceSize: Qt.size(1600, 1600)
                    source: pv.tipo === "foto" && pv.it ? janela.urlFicheiro(pv.it.caminho) : ""
                }
                WheelHandler {
                    acceptedModifiers: Qt.ControlModifier
                    onWheel: (ev) => pv.ampliar(ev.angleDelta.y > 0 ? 1.15 : 1 / 1.15)
                }
            }

            // PDF (para ler) e vídeo (a tocar): cada um no seu ficheiro, para que falte um módulo não estrague a janela
            Loader {
                id: carregador
                anchors.fill: parent
                active: pv.tipo === "pdf" || pv.tipo === "video"
                source: pv.tipo === "pdf" ? "VerPdf.qml" : pv.tipo === "video" ? "VerVideo.qml" : ""
                onStatusChanged: if (status === Loader.Error) console.log("[documentos] ver ao lado: falta o módulo para", pv.tipo)
            }
            Binding { target: carregador.item; property: "ficheiro"; value: pv.it ? pv.it.caminho : ""; when: carregador.status === Loader.Ready }
            Binding { target: carregador.item; property: "escuro"; value: t.e; when: carregador.status === Loader.Ready }
            Column {
                anchors.centerIn: parent
                width: parent.width - 60
                spacing: 8
                visible: carregador.status === Loader.Error
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                       text: pv.tipo === "pdf" ? "Para ler PDF aqui falta um pacote" : "Para ver vídeos aqui falta um pacote"
                       color: t.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                       text: "sudo apt install " + (pv.tipo === "pdf" ? "qml6-module-qtquick-pdf" : "qml6-module-qtmultimedia")
                       color: t.texto3; font.pixelSize: 12; font.family: "monospace" }
            }

            // texto
            Flickable {
                id: flTexto
                anchors.fill: parent
                visible: pv.tipo === "texto"
                contentHeight: txtVer.paintedHeight + 32
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BarraRolar {}
                TextEdit {
                    id: txtVer
                    x: 18; y: 16; width: flTexto.width - 36
                    readOnly: true; selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    text: pv.textoVer
                    color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
                    font.family: "monospace"; font.pixelSize: 13
                }
            }

            // o resto: o ícone grande e o tipo
            Column {
                anchors.centerIn: parent
                spacing: 12
                visible: pv.tipo === ""
                Image { anchors.horizontalCenter: parent.horizontalCenter; width: 128; height: 128; sourceSize: Qt.size(256, 256)
                        source: pv.it ? "image://icones/" + pv.it.icone : "" }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pv.it ? pv.it.tipo : ""; color: t.texto2; font.pixelSize: 13 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Sem pré-visualização. Use «Abrir»."; color: t.texto3; font.pixelSize: 12 }
            }
        }

        // o Passaporte: de onde veio e as datas
        Rectangle {
            id: passaporte
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.leftMargin: 1
            height: 40
            color: t.barra
            Rectangle { width: parent.width; height: 1; color: t.linha }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 14; width: parent.width - 28
                spacing: 12
                clip: true
                Text { text: "PASSAPORTE"; color: t.acento; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 0.8; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 100
                    elide: Text.ElideRight
                    color: t.texto2; font.pixelSize: 12
                    text: {
                        const p = [];
                        if (pv.d.origem) p.push("Descarregado de " + pv.anfitriao(pv.d.origemPagina || pv.d.origem));
                        if (pv.d.modificado) p.push("modificado " + pv.d.modificado);
                        if (pv.d.acedido) p.push("último uso " + pv.d.acedido);
                        if (pv.d.local) p.push(pv.d.local);
                        return p.length ? p.join("   ·   ") : (pv.it ? pv.it.data : "");
                    }
                }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton
                        onClicked: if (janela.arq.selecao.length === 1) propriedades.abrirPara(janela.arq.selecao[0]) }
        }
    }

    // ======================================================================================================
    // menus (ao estilo do Windows 11: cantos redondos, ícones à esquerda, atalhos à direita)
    // ======================================================================================================
    component MenuW: Menu {
        id: mw
        topPadding: 5; bottomPadding: 5
        delegate: ItemMenuW {}
        background: Rectangle {
            implicitWidth: 250
            radius: 8
            color: t.menu
            border.width: 0.5; border.color: t.menuBorda
        }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 80 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }
    }
    // itens ao jeito do Finder: texto simples, visto à esquerda, realce azul de ponta a ponta
    component ItemMenuW: MenuItem {
        id: imw
        property string ico: ""
        property string atalho: ""
        readonly property bool aceso: imw.highlighted && imw.enabled
        implicitHeight: visible ? 24 : 0
        leftPadding: 24; rightPadding: 14
        contentItem: RowLayout {
            spacing: 10
            Text { Layout.fillWidth: true; text: imw.text; color: imw.aceso ? t.acentoTexto : imw.enabled ? t.texto : t.texto3; font.pixelSize: 13; elide: Text.ElideRight }
            Text { text: imw.atalho; color: imw.aceso ? t.acentoTexto : t.texto3; font.pixelSize: 12; visible: text !== "" }
        }
        indicator: Item {
            x: 8; y: (imw.height - 12) / 2; width: 12; height: 12
            Ico { anchors.fill: parent; visible: imw.checkable && imw.checked; nome: "visto"; lado: 12; cor: imw.aceso ? t.acentoTexto : t.texto; espessura: 2.2 }
        }
        arrow: IcoF { x: imw.width - 22; y: (imw.height - 10) / 2; visible: !!imw.subMenu; nome: "chevD"; lado: 10; espessura: 2.2; cor: imw.aceso ? t.acentoTexto : t.texto2 }
        background: Rectangle {
            x: 5; width: imw.width - 10; height: imw.height; radius: 4
            color: imw.aceso ? t.acento : "transparent"
        }
    }
    component SepW: MenuSeparator {
        topPadding: 5; bottomPadding: 5; leftPadding: 12; rightPadding: 12
        contentItem: Rectangle { implicitHeight: 1; color: t.linha }
    }

    // etiquetas pela barra de ferramentas (para o item selecionado)
    MenuW {
        id: menuEtqBarra
        Repeater {
            model: janela.arq.etiquetas
            delegate: ItemMenuW { required property var modelData; required property int index
                                  text: "●  " + modelData.nome
                                  onTriggered: if (janela.arq.selecao.length === 1) janela.arq.etiquetar(janela.arq.selecao[0], index) }
        }
        SepW {}
        ItemMenuW { text: "Nova etiqueta…"; onTriggered: novaEtiqueta.abrirNova() }
        ItemMenuW { text: "Tirar as etiquetas"; enabled: janela.arq.selecao.length === 1
                    onTriggered: janela.arq.removerEtiquetasDoItem(janela.arq.selecao[0]) }
    }

    // botão direito no nome da pasta: as pastas de cima (como o Cmd+clique no título do Finder)
    MenuW {
        id: menuCaminho
        Repeater {
            model: janela.arq.migalhas.slice().reverse()
            delegate: ItemMenuW { required property var modelData
                                  text: modelData.nome; onTriggered: janela.arq.entrar(modelData.caminho) }
        }
        SepW {}
        ItemMenuW { text: "Ir para a pasta…"; atalho: "Ctrl+Shift+G"; onTriggered: endereco.editar() }
        ItemMenuW { text: "Copiar caminho"; atalho: "Ctrl+Shift+C"; onTriggered: janela.arq.copiarCaminho() }
    }

    MenuW {
        id: menuNovo
        ItemMenuW { text: "Pasta"; ico: "pasta"; atalho: "Ctrl+Shift+N"; onTriggered: janela.arq.novaPastaRenomear() }
        SepW {}
        ItemMenuW { text: "Documento de texto"; ico: "ficheiro"; onTriggered: janela.arq.novoFicheiro("texto") }
        ItemMenuW { text: "Documento Markdown"; ico: "ficheiro"; onTriggered: janela.arq.novoFicheiro("markdown") }
        ItemMenuW { text: "Script de terminal"; ico: "terminal"; onTriggered: janela.arq.novoFicheiro("script") }
    }

    MenuW {
        id: menuOrdenar
        ItemMenuW { text: "Nome"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "nome"; onTriggered: if (janela.arq.ordem !== "nome") janela.arq.ordenar("nome") }
        ItemMenuW { text: "Data de modificação"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "data"; onTriggered: if (janela.arq.ordem !== "data") janela.arq.ordenar("data") }
        ItemMenuW { text: "Tipo"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "tipo"; onTriggered: if (janela.arq.ordem !== "tipo") janela.arq.ordenar("tipo") }
        ItemMenuW { text: "Tamanho"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "tamanho"; onTriggered: if (janela.arq.ordem !== "tamanho") janela.arq.ordenar("tamanho") }
        SepW {}
        ItemMenuW { text: "Ascendente"; checkable: true; checked: janela.arq.crescente; onTriggered: if (!janela.arq.crescente) janela.arq.ordenar(janela.arq.ordem) }
        ItemMenuW { text: "Descendente"; checkable: true; checked: !janela.arq.crescente; onTriggered: if (janela.arq.crescente) janela.arq.ordenar(janela.arq.ordem) }
    }

    MenuW {
        id: menuVer
        ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
        ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
        ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
        ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
        SepW {}
        ItemMenuW { text: "Ícones pequenos"; checkable: true; checked: janela.modo === "medios"; onTriggered: janela.arq.definirModo(janela.modo === "medios" ? "icones" : "medios") }
        ItemMenuW { text: "Barra lateral"; checkable: true; checked: janela.lateralVisivel; atalho: "Ctrl+Alt+S"; onTriggered: janela.lateralVisivel = !janela.lateralVisivel }
        ItemMenuW { text: "Mostrar o que mudou nas pastas e a Entrada"; checkable: true; checked: janela.arq.tempoLigado; onTriggered: janela.arq.ligarTempo(!janela.arq.tempoLigado) }
        SepW {}
        ItemMenuW { text: "Pré-visualização"; checkable: true; checked: janela.painelDetalhes; atalho: "Ctrl+Shift+P"
                    onTriggered: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
        ItemMenuW { text: "Itens ocultos"; checkable: true; checked: janela.arq.ocultos; atalho: "Ctrl+H"; onTriggered: janela.arq.alternarOcultos() }
        SepW {}
        ItemMenuW { text: janela.arq.escuro ? "Modo claro" : "Modo escuro"; ico: janela.arq.escuro ? "sol" : "lua"; onTriggered: janela.arq.alternarTema() }
    }

    MenuW {
        id: menuMais
        MenuW {
            title: "Ver"
            ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
            ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
            ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
            ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
            SepW {}
            ItemMenuW { text: "Barra lateral"; checkable: true; checked: janela.lateralVisivel; atalho: "Ctrl+Alt+S"; onTriggered: janela.lateralVisivel = !janela.lateralVisivel }
            ItemMenuW { text: "Mostrar o que mudou nas pastas e a Entrada"; checkable: true; checked: janela.arq.tempoLigado; onTriggered: janela.arq.ligarTempo(!janela.arq.tempoLigado) }
            ItemMenuW { text: "Pré-visualização"; checkable: true; checked: janela.painelDetalhes; atalho: "Ctrl+Shift+P"
                        onTriggered: { janela.painelDetalhes = !janela.painelDetalhes; janela.mostrarDetalhesPainel() } }
            ItemMenuW { text: "Itens ocultos"; checkable: true; checked: janela.arq.ocultos; atalho: "Ctrl+H"; onTriggered: janela.arq.alternarOcultos() }
            SepW {}
            ItemMenuW { text: janela.arq.escuro ? "Modo claro" : "Modo escuro"; onTriggered: janela.arq.alternarTema() }
        }
        ItemMenuW { text: "Novo separador"; atalho: "Ctrl+T"; onTriggered: janela.novoSeparador(janela.arq.caminho) }
        ItemMenuW { text: "Ir para a pasta…"; atalho: "Ctrl+Shift+G"; onTriggered: endereco.editar() }
        SepW {}
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Desligar unidade de rede"; ico: "desligar"; enabled: janela.arq.redes.length > 0; onTriggered: janela.arq.entrar("carinae:rede") }
        SepW {}
        ItemMenuW { text: "Selecionar tudo"; ico: "visto"; atalho: "Ctrl+A"; onTriggered: janela.arq.selecionarTudo() }
        ItemMenuW { text: "Selecionar nenhum"; ico: "fechar"; onTriggered: janela.arq.limparSelecao() }
        ItemMenuW { text: "Inverter seleção"; ico: "atualizar"; onTriggered: janela.arq.inverterSelecao() }
        SepW {}
        ItemMenuW { text: "Copiar caminho"; ico: "copiar"; atalho: "Ctrl+Shift+C"; onTriggered: janela.arq.copiarCaminho() }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; onTriggered: janela.arq.abrirTerminal("") }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; enabled: janela.arq.pagina === ""; onTriggered: janela.arq.fixar(janela.arq.caminho) }
        SepW {}
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; atalho: "Alt+Enter"; enabled: janela.arq.pagina === ""; onTriggered: propriedades.abrirPara(-1) }
    }

    // menu de um item
    MenuW {
        id: menuItem
        property int indice: -1
        readonly property var it: indice >= 0 && indice < janela.itensJs.length ? janela.itensJs[indice] : null
        readonly property bool pasta: !!it && it.pasta
        readonly property bool arquivo: !!it && /\.(zip|tar|tgz|gz|xz|bz2|zst|7z|rar)$/i.test(it.nome)
        readonly property bool imagem: !!it && !it.pasta && /\.(jpe?g|png|webp|bmp)$/i.test(it.nome)
        ItemMenuW { text: "Restaurar"; ico: "voltar"; visible: janela.arq.naLixeira; onTriggered: janela.arq.restaurarSelecao() }
        ItemMenuW { text: "Abrir"; ico: "abrir"; atalho: "Enter"; onTriggered: janela.abrirItem(menuItem.indice) }
        ItemMenuW { text: "Pré-visualização rápida"; atalho: "Espaço"; visible: !menuItem.pasta; onTriggered: rapida.abrirPara(menuItem.indice) }
        ItemMenuW { text: "Mudar o nome"; atalho: "F2"; visible: janela.emItens; onTriggered: janela.renomearIndice = menuItem.indice }
        ItemMenuW { text: "Mover para a Lixeira"; atalho: "Delete"; visible: !janela.arq.naLixeira; onTriggered: janela.apagar(false) }
        SepW {}
        ItemMenuW { text: "Cortar"; ico: "cortar"; atalho: "Ctrl+X"; onTriggered: janela.arq.copiarSelecao(true) }
        ItemMenuW { text: "Copiar"; ico: "copiar"; atalho: "Ctrl+C"; onTriggered: janela.arq.copiarSelecao(false) }
        ItemMenuW { text: "Colar dentro da pasta"; ico: "colar"; visible: menuItem.pasta && janela.arq.podeColar && janela.arq.pagina === ""
                    onTriggered: janela.arq.colarEm(menuItem.it.caminho) }
        MenuW {
            title: "Mover para"
            enabled: janela.emItens
            ItemMenuW { text: "O outro painel"; visible: janela.duplo && !!janela.outro && janela.outro.pagina === ""
                        onTriggered: janela.arq.enviarSelecaoPara(janela.outro.caminho, true) }
            Repeater {
                model: janela.destinos
                delegate: ItemMenuW { required property var modelData; text: modelData.nome
                                      onTriggered: janela.arq.enviarSelecaoPara(modelData.caminho, true) }
            }
        }
        MenuW {
            title: "Copiar para"
            enabled: janela.emItens
            ItemMenuW { text: "O outro painel"; visible: janela.duplo && !!janela.outro && janela.outro.pagina === ""
                        onTriggered: janela.arq.enviarSelecaoPara(janela.outro.caminho, false) }
            Repeater {
                model: janela.destinos
                delegate: ItemMenuW { required property var modelData; text: modelData.nome
                                      onTriggered: janela.arq.enviarSelecaoPara(modelData.caminho, false) }
            }
        }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; visible: menuItem.pasta; onTriggered: janela.novoSeparador(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir no outro painel"; visible: menuItem.pasta && janela.modoEscolher === ""; onTriggered: janela.abrirNoOutro(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir com…"; ico: "partilhar"; visible: !menuItem.pasta; onTriggered: abrirCom.abrirPara(menuItem.indice) }
        ItemMenuW { text: "Entregar por QR (telemóvel)…"; ico: "partilhar"; visible: !menuItem.pasta && !janela.arq.naLixeira && !!entrega
                    onTriggered: entregaQr.abrir(janela.arq.ficheirosSelecionados()) }
        ItemMenuW { text: "Feito: tirar da Entrada (não apaga)"; ico: "abrir"; visible: janela.arq.pagina === "entrada"
                    onTriggered: janela.arq.entradaFeitoSelecao() }
        ItemMenuW { text: "Abrir a localização do ficheiro"; ico: "pasta"; visible: janela.arq.pagina === "pesquisa" || janela.arq.pagina === "galeria" || janela.arq.pagina === "entrada"
                    onTriggered: { const c = menuItem.it.caminho; janela.arq.entrar(c.substring(0, c.lastIndexOf("/")) || "/"); janela.arq.selecionarPorNome(c.substring(c.lastIndexOf("/") + 1)) } }
        SepW {}
        ItemMenuW { text: "Compactar para arquivo ZIP"; ico: "zip"; visible: janela.arq.pagina === ""; onTriggered: janela.arq.comprimir() }
        ItemMenuW { text: "Compactar para…  (7Z, TAR, com senha)"; ico: "zip"; visible: janela.arq.pagina === ""; onTriggered: janela.arq.compactarCom() }
        ItemMenuW { text: "Extrair tudo…"; ico: "zip"; visible: menuItem.arquivo; onTriggered: janela.arq.extrair(menuItem.indice) }
        ItemMenuW { text: "Usar como papel de parede"; ico: "ver"; visible: menuItem.imagem; onTriggered: janela.arq.aplicarPapel(menuItem.it.caminho) }
        ItemMenuW { text: "Usar como fundo da tela de entrada"; ico: "cadeado"; visible: menuItem.imagem; onTriggered: janela.arq.fundoEntrada(menuItem.it.caminho) }
        ItemMenuW { text: "Ver o conteúdo"; ico: "abrir"; visible: menuItem.arquivo; onTriggered: janela.arq.verCompactado(menuItem.it.caminho) }
        ItemMenuW { text: "Copiar como caminho"; ico: "copiar"; atalho: "Ctrl+Shift+C"; onTriggered: janela.arq.copiarCaminho() }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; visible: menuItem.pasta; onTriggered: janela.arq.fixar(menuItem.it.caminho) }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; visible: menuItem.pasta; onTriggered: janela.arq.abrirTerminal(menuItem.it.caminho) }
        MenuW {
            title: "Etiquetar"
            enabled: janela.emItens
            Repeater {
                model: janela.arq.etiquetas
                delegate: ItemMenuW { required property var modelData; required property int index
                                      text: modelData.nome; ico: "etiqueta"; onTriggered: janela.arq.etiquetar(menuItem.indice, index) }
            }
            SepW {}
            ItemMenuW { text: "Nova etiqueta…"; ico: "mais"; onTriggered: novaEtiqueta.abrirNova() }
            ItemMenuW { text: "Tirar as etiquetas"; ico: "fechar"; onTriggered: janela.arq.removerEtiquetasDoItem(menuItem.indice) }
        }
        ItemMenuW { text: menuItem.it && menuItem.it.trancado ? "Desbloquear" : "Bloquear com senha"; ico: "cadeado"; visible: janela.emItens
                    onTriggered: janela.arq.bloquear(menuItem.indice, !(menuItem.it && menuItem.it.trancado)) }
        ItemMenuW { text: "Criar atalho"; ico: "ligar"; visible: janela.arq.pagina === ""; onTriggered: janela.arq.criarAtalho(menuItem.indice) }
        SepW {}
        ItemMenuW { text: "Eliminar permanentemente"; ico: "eliminar"; atalho: "Shift+Del"; onTriggered: janela.apagar(true) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; atalho: "Alt+Enter"; onTriggered: propriedades.abrirPara(menuItem.indice) }
    }

    // menu do fundo da pasta
    MenuW {
        id: menuFundo
        MenuW {
            title: "Ver"
            ItemMenuW { text: "Ícones"; checkable: true; checked: janela.vista === "icones"; atalho: "Ctrl+1"; onTriggered: janela.mudarVista("icones") }
            ItemMenuW { text: "Lista"; checkable: true; checked: janela.vista === "lista"; atalho: "Ctrl+2"; onTriggered: janela.mudarVista("lista") }
            ItemMenuW { text: "Colunas"; checkable: true; checked: janela.vista === "colunas"; atalho: "Ctrl+3"; onTriggered: janela.mudarVista("colunas") }
            ItemMenuW { text: "Galeria"; checkable: true; checked: janela.vista === "fita"; atalho: "Ctrl+4"; onTriggered: janela.mudarVista("fita") }
        }
        MenuW {
            title: "Ordenar por"
            ItemMenuW { text: "Nome"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "nome"; onTriggered: if (janela.arq.ordem !== "nome") janela.arq.ordenar("nome") }
            ItemMenuW { text: "Data de modificação"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "data"; onTriggered: if (janela.arq.ordem !== "data") janela.arq.ordenar("data") }
            ItemMenuW { text: "Tipo"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "tipo"; onTriggered: if (janela.arq.ordem !== "tipo") janela.arq.ordenar("tipo") }
            ItemMenuW { text: "Tamanho"; checkable: true; autoExclusive: true; checked: janela.arq.ordem === "tamanho"; onTriggered: if (janela.arq.ordem !== "tamanho") janela.arq.ordenar("tamanho") }
        }
        ItemMenuW { text: "Atualizar"; ico: "atualizar"; atalho: "F5"; onTriggered: janela.arq.recarregar() }
        ItemMenuW { text: "Esvaziar a Lixeira"; ico: "eliminar"; visible: janela.arq.naLixeira; onTriggered: esvaziar.open() }
        SepW {}
        ItemMenuW { text: "Colar"; ico: "colar"; atalho: "Ctrl+V"; enabled: janela.arq.podeColar && janela.arq.pagina === ""; onTriggered: janela.arq.colar() }
        MenuW {
            title: "Novo"
            enabled: janela.arq.pagina === ""
            ItemMenuW { text: "Pasta"; ico: "pasta"; onTriggered: janela.arq.novaPastaRenomear() }
            ItemMenuW { text: "Documento de texto"; ico: "ficheiro"; onTriggered: janela.arq.novoFicheiro("texto") }
            ItemMenuW { text: "Script de terminal"; ico: "terminal"; onTriggered: janela.arq.novoFicheiro("script") }
        }
        SepW {}
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; onTriggered: janela.arq.abrirTerminal("") }
        ItemMenuW { text: "Afixar no Acesso rápido"; ico: "fixar"; enabled: janela.arq.pagina === ""; onTriggered: janela.arq.fixar(janela.arq.caminho) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; enabled: janela.arq.pagina === ""; onTriggered: propriedades.abrirPara(-1) }
    }

    // menu do painel de navegação / dos mosaicos
    MenuW {
        id: menuNav
        property var alvo: ({})
        ItemMenuW { text: "Abrir"; ico: "abrir"; enabled: !!menuNav.alvo.caminho
                    onTriggered: menuNav.alvo.cofre ? janela.arq.abrirCofre() : janela.arq.entrar(menuNav.alvo.caminho) }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; enabled: !!menuNav.alvo.caminho; onTriggered: janela.novoSeparador(menuNav.alvo.caminho) }
        ItemMenuW { text: "Desafixar do Acesso rápido"; ico: "fixar"; visible: !!menuNav.alvo.removivel; onTriggered: janela.arq.desafixar(menuNav.alvo.caminho) }
        ItemMenuW { text: "Desligar"; ico: "desligar"; visible: !!menuNav.alvo.rede && !!menuNav.alvo.ligado; onTriggered: janela.arq.desligarRede(menuNav.alvo.redeIndice) }
        ItemMenuW { text: "Remover esta localização"; ico: "eliminar"; visible: !!menuNav.alvo.rede; onTriggered: janela.arq.removerRede(menuNav.alvo.redeIndice) }
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; visible: menuNav.alvo.grupo === "rede" && menuNav.alvo.nivel === 0; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Mudar o nome ou a cor…"; ico: "renomear"; visible: !!menuNav.alvo.etiqueta; onTriggered: novaEtiqueta.abrirEditar(menuNav.alvo.etqIndice) }
        ItemMenuW { text: "Apagar etiqueta"; ico: "eliminar"; visible: !!menuNav.alvo.etiqueta && !menuNav.alvo.padrao; onTriggered: janela.arq.removerEtiqueta(menuNav.alvo.etqIndice) }
        ItemMenuW { text: "Nova etiqueta…"; ico: "mais"; visible: !!menuNav.alvo.etiqueta; onTriggered: novaEtiqueta.abrirNova() }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; enabled: !!menuNav.alvo.caminho && !menuNav.alvo.caminho.startsWith("carinae:")
                    onTriggered: janela.arq.abrirTerminal(menuNav.alvo.caminho) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; visible: !menuNav.alvo.etiqueta
                    enabled: !!menuNav.alvo.caminho && !menuNav.alvo.caminho.startsWith("carinae:")
                    onTriggered: propriedades.abrirCaminho(menuNav.alvo.caminho) }
    }

    MenuW {
        id: menuUnidade
        property var alvo: ({})
        ItemMenuW { text: "Abrir"; ico: "abrir"; onTriggered: janela.arq.abrirUnidade(menuUnidade.alvo.dispositivo) }
        ItemMenuW { text: "Abrir num novo separador"; ico: "mais"; enabled: !!menuUnidade.alvo.montado; onTriggered: janela.novoSeparador(menuUnidade.alvo.ponto) }
        ItemMenuW { text: "Ejetar"; ico: "ejetar"; visible: !!menuUnidade.alvo.usb && !!menuUnidade.alvo.montado; onTriggered: janela.arq.ejetarUnidade(menuUnidade.alvo.dispositivo) }
        ItemMenuW { text: "Abrir no Terminal"; ico: "terminal"; enabled: !!menuUnidade.alvo.montado; onTriggered: janela.arq.abrirTerminal(menuUnidade.alvo.ponto) }
        ItemMenuW { text: "Propriedades"; ico: "propriedades"; enabled: !!menuUnidade.alvo.montado; onTriggered: propriedades.abrirCaminho(menuUnidade.alvo.ponto) }
    }

    MenuW {
        id: menuComputador
        ItemMenuW { text: "Mapear unidade de rede"; ico: "rede"; onTriggered: mapear.abrir("") }
        ItemMenuW { text: "Atualizar"; ico: "atualizar"; onTriggered: janela.arq.recarregar() }
    }

    MenuW {
        id: menuRede
        property int indice: -1
        property var dados: ({})
        ItemMenuW { text: menuRede.dados.ligado ? "Abrir" : "Ligar"; ico: "ligar"
                    onTriggered: menuRede.dados.ligado ? janela.arq.entrar(menuRede.dados.caminho) : janela.arq.ligarRede(menuRede.indice) }
        ItemMenuW { text: "Desligar"; ico: "desligar"; enabled: !!menuRede.dados.ligado; onTriggered: janela.arq.desligarRede(menuRede.indice) }
        ItemMenuW { text: "Ligar com outras credenciais…"; ico: "cadeado"
                    onTriggered: credenciais.abrir("rede:" + menuRede.indice, "Ligar a " + menuRede.dados.nome, "") }
        SepW {}
        ItemMenuW { text: "Remover"; ico: "eliminar"; onTriggered: janela.arq.removerRede(menuRede.indice) }
    }

    // ======================================================================================================
    // diálogos
    // ======================================================================================================
    component DialogoW: Popup {
        id: dw
        property string titulo
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 0
        width: 480
        Overlay.modal: Rectangle { color: Tema.rgba(0, 0, 0, 0.35) }
        background: Rectangle { radius: 8; color: t.e ? Tema.c("#202020") : Tema.c("#f3f3f3"); border.width: 1; border.color: t.menuBorda }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 160; easing.type: Easing.OutCubic } }
    }
    component BotaoW: Rectangle {
        // 17/12: o Enter carrega no botão principal, mas só dentro de uma janelinha de confirmação
        property bool semEnter: false
        function naJanelinha() {
            for (let p = parent; p; p = p.parent) if (String(p).indexOf("QQuickPopupItem") === 0) return true;
            return false;
        }
        Shortcut { sequences: ["Return", "Enter"]; autoRepeat: false
                   enabled: bw.visible && bw.enabled && bw.ativo && !bw.semEnter && bw.destaque && bw.naJanelinha() && !(bw.Window.activeFocusItem && bw.Window.activeFocusItem.echoMode !== undefined); onActivated: bw.clicado() }
        id: bw
        property string texto
        property bool destaque: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(110, tbw.implicitWidth + 30); implicitHeight: 32
        Layout.preferredWidth: implicitWidth; Layout.preferredHeight: 32
        radius: 4
        opacity: ativo ? 1 : 0.45
        color: destaque ? (rbw.pressed ? Qt.darker(t.acento, 1.15) : rbw.containsMouse ? Qt.lighter(t.acento, 1.08) : t.acento)
                        : (rbw.containsMouse ? (t.e ? Tema.c("#3a3a3a") : Tema.c("#f0f0f0")) : (t.e ? Tema.c("#2d2d2d") : Tema.c("#fbfbfb")))
        border.width: destaque ? 0 : 1; border.color: t.e ? Tema.c("#3f3f3f") : Tema.c("#d6d6d6")
        Text { id: tbw; anchors.centerIn: parent; text: bw.texto; color: bw.destaque ? t.acentoTexto : t.texto; font.pixelSize: 13 }
        MouseArea { id: rbw; anchors.fill: parent; hoverEnabled: true; enabled: bw.ativo; onClicked: bw.clicado() }
    }
    component CampoW: Rectangle {
        id: cw
        property alias text: tiw.text
        property string dica: ""
        property bool senha: false
        signal aceite()
        implicitHeight: 32
        Layout.fillWidth: true; Layout.preferredHeight: 32
        radius: 4
        color: t.campo
        border.width: 1; border.color: tiw.activeFocus ? t.acento : t.campoBorda
        Rectangle { visible: tiw.activeFocus; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 2; height: 2; radius: 1; color: t.acento }
        function focar() { tiw.forceActiveFocus(); tiw.selectAll() }
        TextInput {
            id: tiw
            activeFocusOnTab: true          // 17/12: o Tab passa de campo em campo
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            echoMode: cw.senha ? TextInput.Password : TextInput.Normal
            color: t.texto; selectionColor: t.acento; selectedTextColor: t.acentoTexto
            font.pixelSize: 13; font.family: t.letra
            clip: true
            onAccepted: cw.aceite()
            Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text; text: cw.dica; color: t.texto3; font.pixelSize: 13 }
        }
    }
    component CaixaW: Row {
        id: cxw
        property string texto
        property bool marcada: false
        spacing: 10
        Rectangle {
            width: 20; height: 20; radius: 4
            color: cxw.marcada ? t.acento : "transparent"
            border.width: cxw.marcada ? 0 : 1; border.color: t.texto3
            Ico { anchors.centerIn: parent; visible: cxw.marcada; nome: "visto"; lado: 14; cor: t.acentoTexto; espessura: 2 }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: cxw.texto; color: t.texto; font.pixelSize: 13 }
        TapHandler { onTapped: cxw.marcada = !cxw.marcada }
    }

    // "Mapear unidade de rede" (SMB)
    DialogoW {
        id: mapear
        function abrir(pasta) {
            campoPastaRede.text = pasta || "";
            campoNomeRede.text = "";
            campoUtilizador.text = ""; campoSenha.text = ""; campoDominio.text = "";
            outrasCred.marcada = false;
            religar.marcada = true;
            open();
            campoPastaRede.focar();
        }
        function concluir() {
            if (!campoPastaRede.text.trim()) return;
            janela.arq.mapearRede(campoPastaRede.text, outrasCred.marcada ? campoUtilizador.text : "", outrasCred.marcada ? campoSenha.text : "",
                                outrasCred.marcada ? campoDominio.text : "", campoNomeRede.text, religar.marcada);
            close();
        }
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            RowLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24
                spacing: 12
                Image { Layout.preferredWidth: 32; Layout.preferredHeight: 32; sourceSize: Qt.size(64, 64); source: "image://icones/win:disco-rede" }
                Text { Layout.fillWidth: true; text: "Mapear unidade de rede"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Que pasta de rede quer mapear? Indique o servidor e a pasta partilhada (SMB / Windows)."
                   color: t.texto2; font.pixelSize: 13 }
            GridLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true
                columns: 2; columnSpacing: 12; rowSpacing: 8
                Text { text: "Pasta:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoPastaRede; dica: "\\\\servidor\\partilha"; onAceite: mapear.concluir() }
                Item { width: 1; height: 1 }
                Text { text: "Exemplo: \\\\servidor\\partilha  ou  smb://192.168.1.10/fotos"; color: t.texto3; font.pixelSize: 12 }
                Text { text: "Nome:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoNomeRede; dica: "(opcional) ex.: NAS de casa"; onAceite: mapear.concluir() }
            }
            Column {
                Layout.leftMargin: 24; Layout.rightMargin: 24
                spacing: 10
                CaixaW { id: religar; texto: "Voltar a ligar ao iniciar sessão"; marcada: true }
                CaixaW { id: outrasCred; texto: "Ligar usando credenciais diferentes" }
            }
            GridLayout {
                visible: outrasCred.marcada
                Layout.leftMargin: 54; Layout.rightMargin: 24; Layout.fillWidth: true
                columns: 2; columnSpacing: 12; rowSpacing: 8
                Text { text: "Utilizador:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoUtilizador; dica: "utilizador"; onAceite: mapear.concluir() }
                Text { text: "Senha:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoSenha; senha: true; dica: "senha"; onAceite: mapear.concluir() }
                Text { text: "Domínio:"; color: t.texto; font.pixelSize: 13 }
                CampoW { id: campoDominio; dica: "(opcional) ex.: WORKGROUP"; onAceite: mapear.concluir() }
            }
            Text { visible: outrasCred.marcada; Layout.leftMargin: 54; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "A senha fica guardada no chaveiro do sistema (não neste programa)."; color: t.texto3; font.pixelSize: 12 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.right: parent.right; anchors.rightMargin: 24; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    BotaoW { texto: "Concluir"; destaque: true; ativo: campoPastaRede.text.trim() !== ""; onClicado: mapear.concluir() }
                    BotaoW { texto: "Cancelar"; onClicado: mapear.close() }
                }
            }
        }
    }

    // credenciais de rede (quando o servidor pede utilizador e senha)
    DialogoW {
        id: credenciais
        width: 420
        property string alvo
        function abrir(a, tit, utilizador) {
            alvo = a; titulo = tit;
            credUtil.text = utilizador || ""; credSenha.text = ""; credDom.text = "";
            open();
            if (utilizador) credSenha.focar(); else credUtil.focar();
        }
        function ok() { janela.arq.responderCredenciais(alvo, credUtil.text, credSenha.text, credDom.text); close() }
        contentItem: ColumnLayout {
            spacing: 10
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; text: "Segurança do Windows"; color: t.texto3; font.pixelSize: 12 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Introduza as credenciais de rede"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: credenciais.titulo; color: t.texto2; font.pixelSize: 13 }
            ColumnLayout {
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true
                spacing: 8
                CampoW { id: credUtil; dica: "Nome de utilizador"; onAceite: credSenha.focar() }
                CampoW { id: credSenha; dica: "Palavra-passe"; senha: true; onAceite: credenciais.ok() }
                CampoW { id: credDom; dica: "Domínio (opcional)"; onAceite: credenciais.ok() }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "OK"; destaque: true; onClicado: credenciais.ok() }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: credenciais.close() }
                }
            }
        }
    }

    // propriedades
    DialogoW {
        id: propriedades
        width: 440
        property string caminho
        property var dados: ({})
        function abrirCaminho(cam) {
            dados = {};
            caminho = cam;
            janela.arq.detalhesCaminho(cam);
            open();
        }
        function abrirPara(i) {
            dados = {};
            caminho = i >= 0 && i < janela.itensJs.length ? janela.itensJs[i].caminho : janela.arq.caminho;
            janela.arq.detalhes(i);
            dados = janela.detalhe && janela.detalhe.caminho === caminho ? janela.detalhe : {};
            open();
        }
        contentItem: ColumnLayout {
            spacing: 0
            RowLayout {
                Layout.margins: 20
                spacing: 14
                Image { Layout.preferredWidth: 48; Layout.preferredHeight: 48; sourceSize: Qt.size(96, 96)
                        source: propriedades.dados.icone ? "image://icones/" + propriedades.dados.icone : "" }
                Text { Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; text: (propriedades.dados.nome || "") + "  —  Propriedades"
                       color: t.texto; font.pixelSize: 16; font.weight: Font.DemiBold }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: t.linha }
            Column {
                Layout.margins: 20; Layout.fillWidth: true
                spacing: 9
                Repeater {
                    model: [["Tipo:", propriedades.dados.tipo], ["Localização:", propriedades.dados.local], ["Tamanho:", propriedades.dados.tamanho],
                            ["Espaço:", propriedades.dados.espaco], ["Sistema:", propriedades.dados.sistema],
                            ["Conteúdo:", propriedades.dados.conteudo], ["-", "x"], ["Criado:", propriedades.dados.criado],
                            ["Modificado:", propriedades.dados.modificado], ["Acedido:", propriedades.dados.acedido], ["-", "x"],
                            ["Dono:", propriedades.dados.dono], ["Permissões:", propriedades.dados.permissoes],
                            ["Atributos:", ((propriedades.dados.somenteLeitura ? "Só de leitura  " : "") + (propriedades.dados.oculto ? "Oculto" : "")) || "Normal"]]
                    delegate: Item {
                        required property var modelData
                        visible: !!modelData[1]
                        width: 400; height: modelData[0] === "-" ? 1 : valor.height
                        Rectangle { visible: modelData[0] === "-"; anchors.fill: parent; color: t.linha }
                        Text { visible: modelData[0] !== "-"; width: 110; text: modelData[0]; color: t.texto3; font.pixelSize: 13 }
                        Text { id: valor; visible: modelData[0] !== "-"; x: 116; width: parent.width - 116; wrapMode: Text.WrapAnywhere
                               text: modelData[0] !== "-" ? (modelData[1] || "") : ""; color: t.texto; font.pixelSize: 13 }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 64
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                BotaoW { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                         texto: "OK"; destaque: true; onClicado: propriedades.close() }
            }
        }
        Connections {
            target: janela.arq
            function onDetalhesProntos(d) { if (d.caminho === propriedades.caminho) propriedades.dados = d }
        }
    }

    // abrir com…
    DialogoW {
        id: abrirCom
        width: 420
        property int indice: -1
        property var apps: []
        property int escolhida: 0
        function abrirCaminho(cam) {
            dados = {};
            caminho = cam;
            janela.arq.detalhesCaminho(cam);
            open();
        }
        function abrirPara(i) { indice = i; apps = janela.arq.aplicacoesPara(i); escolhida = 0; sempre.marcada = false; open() }
        contentItem: ColumnLayout {
            spacing: 10
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Como quer abrir este ficheiro?"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            ListView {
                Layout.fillWidth: true; Layout.preferredHeight: Math.min(320, contentHeight); Layout.leftMargin: 16; Layout.rightMargin: 16
                clip: true
                model: abrirCom.apps
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width; height: 44; radius: 4
                    color: index === abrirCom.escolhida ? t.selecao : rApp.containsMouse ? t.hover : "transparent"
                    Rectangle { visible: index === abrirCom.escolhida; x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 18; radius: 1.5; color: t.acento }
                    Image { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; sourceSize: Qt.size(56, 56)
                            source: "image://icones/" + (modelData.icone || "application-x-executable") }
                    Text { x: 52; anchors.verticalCenter: parent.verticalCenter; text: modelData.nome + (modelData.predefinida ? "  (predefinida)" : "")
                           color: t.texto; font.pixelSize: 13 }
                    MouseArea { id: rApp; anchors.fill: parent; hoverEnabled: true; onClicked: abrirCom.escolhida = index
                                onDoubleClicked: { janela.arq.abrirCom(abrirCom.indice, modelData.id, sempre.marcada); abrirCom.close() } }
                }
            }
            CaixaW { id: sempre; Layout.leftMargin: 24; texto: "Usar sempre esta aplicação para este tipo de ficheiro" }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 6
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "OK"; destaque: true; ativo: abrirCom.apps.length > 0
                             onClicado: { janela.arq.abrirCom(abrirCom.indice, abrirCom.apps[abrirCom.escolhida].id, sempre.marcada); abrirCom.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: abrirCom.close() }
                }
            }
        }
    }

    // entregar por QR: o telemóvel (na mesma rede) aponta a câmara e descarrega daqui (entregar.py)
    DialogoW {
        id: entregaQr
        width: 420
        function abrir(lista) { if (!entrega) return; entrega.entregar(lista); open() }
        onClosed: if (entrega) entrega.parar()
        contentItem: ColumnLayout {
            spacing: 10
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Entregar por QR"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   visible: !!entrega && entrega.ativo
                   text: entrega && entrega.qr.length ? "Aponte a câmara do telemóvel para o código (o telemóvel tem de estar na mesma rede Wi-Fi)."
                                                      : "Escreva este endereço no navegador do telemóvel (na mesma rede Wi-Fi):"
                   color: t.texto3; font.pixelSize: 12 }
            // o código: sempre preto sobre branco, com margem, para qualquer câmara o ler
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                visible: !!entrega && entrega.ativo && entrega.qr.length > 0
                Layout.preferredWidth: 248; Layout.preferredHeight: 248; radius: 10; color: "#ffffff"
                Canvas {
                    id: telaQr
                    anchors.centerIn: parent; width: 200; height: 200
                    readonly property var m: entrega ? entrega.qr : []
                    onMChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d");
                        c.reset();
                        c.fillStyle = "#ffffff"; c.fillRect(0, 0, width, height);
                        const n = m.length;
                        if (!n) return;
                        const p = Math.floor(width / n), o = Math.floor((width - p * n) / 2);
                        c.fillStyle = "#000000";
                        for (let y = 0; y < n; ++y)
                            for (let x = 0; x < n; ++x)
                                if (m[y][x] === "1") c.fillRect(o + x * p, o + y * p, p, p);
                    }
                }
            }
            TextEdit {
                id: urlQr
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true
                visible: !!entrega && entrega.ativo
                readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere
                horizontalAlignment: TextEdit.AlignHCenter
                text: entrega ? entrega.url : ""
                color: entrega && entrega.qr.length ? t.texto3 : t.texto
                font.pixelSize: entrega && entrega.qr.length ? 11 : 15
            }
            Repeater {
                model: entrega ? entrega.ficheiros : []
                delegate: Item {
                    required property var modelData
                    Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; Layout.preferredHeight: 34
                    Text { anchors.left: parent.left; anchors.right: estadoF.left; anchors.rightMargin: 8; y: 2
                           text: modelData.nome; elide: Text.ElideMiddle; color: t.texto; font.pixelSize: 13 }
                    Text { id: estadoF; anchors.right: parent.right; y: 2
                           text: modelData.entregue ? "✓ entregue" : modelData.tamanho
                           color: modelData.entregue ? t.acento : t.texto3; font.pixelSize: 12 }
                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                                height: 3; radius: 1.5; color: t.linha
                                Rectangle { height: parent.height; radius: 1.5; color: t.acento
                                            width: parent.width * Math.min(1, modelData.progresso) } }
                }
            }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: entrega ? entrega.estado : ""
                   color: entrega && entrega.erro !== "" ? Tema.c("#e5534b") : t.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   visible: !!entrega && entrega.ativo
                   text: "O endereço deixa de funcionar em " + Math.floor((entrega ? entrega.restante : 0) / 60) + ":"
                         + ("0" + ((entrega ? entrega.restante : 0) % 60)).slice(-2) + " ou ao fechar esta janela."
                   color: t.texto3; font.pixelSize: 11 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 6
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Copiar o endereço"; ativo: !!entrega && entrega.ativo
                             onClicado: { urlQr.selectAll(); urlQr.copy(); urlQr.deselect() } }
                    BotaoW { Layout.fillWidth: true; texto: "Fechar"; destaque: true; onClicado: entregaQr.close() }
                }
            }
        }
    }

    // eliminar permanentemente
    DialogoW {
        id: confirmarApagar
        width: 420
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Eliminar permanentemente"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: janela.arq.selecao.length === 1 ? "Tem a certeza de que quer eliminar permanentemente este item? Não vai para a Reciclagem."
                                                        : "Tem a certeza de que quer eliminar permanentemente estes " + janela.arq.selecao.length + " itens?"
                   color: t.texto2; font.pixelSize: 13 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Sim"; destaque: true; onClicado: { janela.arq.apagarSelecao(true); confirmarApagar.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Não"; onClicado: confirmarApagar.close() }
                }
            }
        }
    }

    // esvaziar a Lixeira
    DialogoW {
        id: esvaziar
        width: 420
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Esvaziar a Lixeira"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   text: "Tudo o que está na Lixeira vai ser apagado de vez. Não dá para desfazer."
                   color: t.texto2; font.pixelSize: 13 }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { Layout.fillWidth: true; texto: "Esvaziar"; destaque: true; onClicado: { janela.arq.esvaziarLixeira(); esvaziar.close() } }
                    BotaoW { Layout.fillWidth: true; texto: "Cancelar"; onClicado: esvaziar.close() }
                }
            }
        }
    }

    // nova etiqueta, ou mudar o nome e a cor de uma (indice >= 0); as padrão não se apagam
    DialogoW {
        id: novaEtiqueta
        width: 420
        property int indice: -1
        property string cor: Tema.c("#3498db")
        readonly property var atual: indice >= 0 && indice < janela.arq.etiquetas.length ? janela.arq.etiquetas[indice] : null
        function abrirNova() { indice = -1; cor = Tema.c("#3498db"); open(); campoEtq.text = ""; campoEtq.focar() }
        function abrirEditar(i) {
            indice = i;
            const e = janela.arq.etiquetas[i];
            cor = e ? e.cor : Tema.c("#3498db");
            open();
            campoEtq.text = e ? e.nome : "";
            campoEtq.focar();
        }
        function concluir() {
            if (!campoEtq.text.trim()) return;
            if (indice >= 0) janela.arq.mudarEtiqueta(indice, campoEtq.text, cor, "");
            else janela.arq.criarEtiqueta(campoEtq.text, cor, "folder");
            close();
        }
        contentItem: ColumnLayout {
            spacing: 12
            Item { Layout.preferredHeight: 6 }
            Text { Layout.leftMargin: 24; text: novaEtiqueta.indice >= 0 ? "Editar etiqueta" : "Nova etiqueta"; color: t.texto; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text { Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; wrapMode: Text.Wrap
                   visible: !!novaEtiqueta.atual && novaEtiqueta.atual.padrao
                   text: "É uma das 5 etiquetas padrão: pode mudar-lhe o nome e a cor, mas não se apaga."
                   color: t.texto2; font.pixelSize: 12 }
            CampoW { id: campoEtq; Layout.leftMargin: 24; Layout.rightMargin: 24; dica: "Nome (ex.: Trabalho)"
                     onAceite: novaEtiqueta.concluir() }
            Flow {
                Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: janela.arq.coresEtiquetas
                    delegate: Rectangle {
                        required property string modelData
                        width: 26; height: 26; radius: 13; color: Tema.c(modelData)
                        border.width: novaEtiqueta.cor.toString().toLowerCase() === Tema.c(modelData).toString().toLowerCase() ? 3 : 0
                        border.color: t.texto
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: novaEtiqueta.cor = modelData }
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 72; Layout.topMargin: 8
                color: t.e ? Tema.c("#1b1b1b") : Tema.c("#ebebeb")
                bottomLeftRadius: 8; bottomRightRadius: 8
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 24
                    spacing: 8
                    BotaoW { texto: "Apagar"; visible: !!novaEtiqueta.atual && !novaEtiqueta.atual.padrao
                             onClicado: { janela.arq.removerEtiqueta(novaEtiqueta.indice); novaEtiqueta.close() } }
                    Item { Layout.fillWidth: true }
                    BotaoW { texto: novaEtiqueta.indice >= 0 ? "Guardar" : "Criar"; destaque: true; ativo: campoEtq.text.trim() !== ""
                             onClicado: novaEtiqueta.concluir() }
                    BotaoW { texto: "Cancelar"; onClicado: novaEtiqueta.close() }
                }
            }
        }
    }

    // ---- progresso das cópias (canto de baixo à direita) ----------------------------------------------
    Rectangle {
        id: cartaoOp
        readonly property var op: janela.arq.operacao
        visible: !!op.titulo
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 40
        width: 360; height: 88; radius: 8
        color: t.menu; border.width: 1; border.color: t.menuBorda
        Column {
            x: 16; y: 14; width: parent.width - 32; spacing: 8
            Text { width: parent.width; elide: Text.ElideRight; text: cartaoOp.op.titulo || ""; color: t.texto; font.pixelSize: 13; font.weight: Font.DemiBold }
            Rectangle {
                width: parent.width; height: 4; radius: 2; color: t.e ? Tema.c("#3a3a3a") : Tema.c("#e0e0e0")
                Rectangle { width: parent.width * (cartaoOp.op.fracao || 0); height: parent.height; radius: 2; color: t.acento
                            Behavior on width { NumberAnimation { duration: 120 } } }
            }
            Text { width: parent.width; elide: Text.ElideMiddle; text: Math.round((cartaoOp.op.fracao || 0) * 100) + "% concluído  ·  " + (cartaoOp.op.texto || "")
                   color: t.texto3; font.pixelSize: 12 }
        }
    }

    // ---- aviso rápido --------------------------------------------------------------------------------
    Rectangle {
        id: aviso
        property bool visivel: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - (visivel ? 76 : 0)
        width: Math.min(parent.width - 80, textoAviso.implicitWidth + 40); height: 40; radius: 8
        color: t.menu; border.width: 1; border.color: t.menuBorda
        opacity: visivel ? 1 : 0
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Text { id: textoAviso; anchors.centerIn: parent; width: parent.width - 32; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
               color: t.texto; font.pixelSize: 13 }
        Timer { id: esconde; interval: 3500; onTriggered: aviso.visivel = false }
        function mostrar(txt) { textoAviso.text = txt; visivel = true; esconde.restart() }
    }
}
