// CarinaeOS — Armazenamento (como o do Android): os discos, o que ocupa cada um, e limpar/otimizar sem estragar.
// À esquerda: os discos e as ferramentas; à direita: a página escolhida (disco, categoria, limpar, rever).
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "file:///usr/local/share/carinaeos/comum/tema"

ApplicationWindow {
    id: janela
    width: 1080; height: 740
    minimumWidth: 860; minimumHeight: 560
    visible: true
    title: "Armazenamento"
    color: Tema.c("#0c0a14")
    font.family: "Inter"; font.pixelSize: 14

    // ── cores (desenhadas no escuro; o Tema troca-as no modo claro)
    readonly property color fundo: Tema.c("#0c0a14")
    readonly property color lado: Tema.c("#12101c")
    readonly property color cartao: Tema.rgba(1, 1, 1, 0.045)
    readonly property color cartaoHover: Tema.rgba(1, 1, 1, 0.08)
    readonly property color linha: Tema.rgba(1, 1, 1, 0.08)
    readonly property color texto: Tema.c("#f6f2ff")
    readonly property color suave: Tema.c("#b9b0cc")
    readonly property color fraco: Tema.c("#837b96")
    readonly property color ambar: Tema.c("#ffb46e")
    readonly property color roxo: "#8b5cf6"
    readonly property color verde: "#34c38f"
    readonly property color perigo: "#ef5b6b"
    readonly property color aviso: "#f0a33a"

    // ── estado da navegação
    property string pagina: "disco"                     // disco | categoria | limpar | rever
    Component.onCompleted: pagina = arm.paginaInicial
    property var catSel: null
    property var marcados: ({})                         // ferramenta -> { chave: bool }
    property var abertas: ({})                          // ferramenta com a lista aberta
    property var revSel: ({})                           // caminho -> bool
    readonly property var disco: arm.discos.length > arm.sel ? arm.discos[arm.sel] : null
    readonly property var an: arm.analise
    readonly property var ot: arm.otimizar

    function legivel(n) {
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; n = Number(n) || 0;
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++ }
        return (i < 2 ? n.toFixed(0) : n.toFixed(1)).replace(".", ",") + " " + u[i];
    }
    function pct(x) { return Math.round((x || 0) * 100) + "%" }
    function chaveItem(fid, it) { return fid === "dev" ? it.id : (fid === "lixeira" ? it.caminho : it.nome) }
    function marcado(fid, it) {
        const m = marcados[fid]; const k = chaveItem(fid, it);
        return m && (k in m) ? m[k] : !!it.marcado;
    }
    function alternar(fid, it) {
        const m = Object.assign({}, marcados); m[fid] = Object.assign({}, m[fid] || {});
        m[fid][chaveItem(fid, it)] = !marcado(fid, it); marcados = m;
    }
    function escolhidos(f) {
        return (f.itens || []).filter(it => marcado(f.id, it)).map(it => chaveItem(f.id, it));
    }
    function bytesEscolhidos(f) {
        if (!f.itens || !f.itens.length) return f.bytes || 0;
        return f.itens.filter(it => marcado(f.id, it)).reduce((a, it) => a + (it.bytes || 0), 0);
    }
    function abrirFerr(fid) { const a = Object.assign({}, abertas); a[fid] = !a[fid]; abertas = a }
    function limparFerr(f) {
        if (f.confirmar) { confirmacao.abrir(f); return }
        arm.limpar(f.id, JSON.stringify(escolhidos(f)));
    }
    function irRever(tipo) { revSel = {}; arm.abrirRever(tipo); pagina = "rever" }
    readonly property var titulosRever: ({
        grandes: ["Ficheiros grandes", "Os maiores ficheiros das tuas pastas. Escolhe os que já não precisas: vão para a lixeira."],
        instaladores: ["Instaladores esquecidos", "Ficheiros de instalação que ficaram para trás. Os que já estão instalados vêm marcados."],
        duplicados: ["Ficheiros repetidos", "Ficheiros com exatamente o mesmo conteúdo. O original (o mais antigo) nunca vem marcado."]
    })

    Connections {
        target: arm
        function onAviso(t) { toast.mostrar(t) }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ══════════════════════════════════════════ lado esquerdo
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 268
            color: janela.lado
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: janela.linha }

            Flickable {
                anchors.fill: parent
                contentHeight: colLado.implicitHeight + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: colLado
                    x: 14; y: 20; width: parent.width - 28
                    spacing: 6

                    Text { text: "Armazenamento"; color: janela.texto; font.pixelSize: 21; font.weight: Font.DemiBold
                           Layout.leftMargin: 6; Layout.bottomMargin: 10 }

                    Repeater {
                        model: arm.discos
                        delegate: Rectangle {
                            id: dl
                            required property var modelData
                            required property int index
                            readonly property bool ativo: janela.pagina !== "limpar" && janela.pagina !== "rever" && index === arm.sel
                            Layout.fillWidth: true
                            implicitHeight: 70
                            radius: 12
                            color: ativo ? Tema.rgba(0.55, 0.36, 0.96, 0.20) : (md.containsMouse ? janela.cartaoHover : "transparent")
                            border.width: ativo ? 1 : 0; border.color: Tema.rgba(0.55, 0.36, 0.96, 0.45)
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 12; spacing: 12
                                IconeDisco { tipo: dl.modelData.icone; Layout.alignment: Qt.AlignTop }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Text { text: dl.modelData.nome; color: janela.texto; font.pixelSize: 14; font.weight: Font.Medium
                                           elide: Text.ElideRight; Layout.fillWidth: true }
                                    Barra { Layout.fillWidth: true; valor: dl.modelData.uso }
                                    Text { text: dl.modelData.livreTexto + " livres de " + dl.modelData.totalTexto; color: janela.suave
                                           font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                            }
                            MouseArea { id: md; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { arm.escolher(dl.index); janela.pagina = "disco" } }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.topMargin: 12; Layout.bottomMargin: 8; height: 1; color: janela.linha }

                    ItemLado { titulo: "Limpar e otimizar"; glifo: "limpar"; ativo: janela.pagina === "limpar"
                               extra: arm.recuperavel > 50 * 1048576 ? janela.legivel(arm.recuperavel) : ""
                               onClicado: janela.pagina = "limpar" }
                    ItemLado { titulo: "Ficheiros grandes"; glifo: "grande"; ativo: janela.pagina === "rever" && arm.reverTipo === "grandes"
                               onClicado: janela.irRever("grandes") }
                    ItemLado { titulo: "Instaladores esquecidos"; glifo: "arquivos"; ativo: janela.pagina === "rever" && arm.reverTipo === "instaladores"
                               onClicado: janela.irRever("instaladores") }
                    ItemLado { titulo: "Ficheiros repetidos"; glifo: "duplicados"; ativo: janela.pagina === "rever" && arm.reverTipo === "duplicados"
                               onClicado: janela.irRever("duplicados") }
                }
            }
        }

        // ══════════════════════════════════════════ páginas
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["disco", "categoria", "limpar", "rever"].indexOf(janela.pagina)

            // ────────────── 0. o disco
            Flickable {
                contentHeight: pagDisco.implicitHeight + 60
                clip: true; boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: pagDisco
                    x: 36; y: 30; width: parent.width - 72
                    spacing: 22
                    visible: !!janela.disco

                    RowLayout {
                        Layout.fillWidth: true; spacing: 34
                        Anel {
                            Layout.preferredWidth: 190; Layout.preferredHeight: 190
                            cats: janela.an.cats || []
                            usado: janela.disco ? janela.disco.usado : 0
                            total: janela.disco ? janela.disco.usado + janela.disco.livre : 1
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { text: janela.disco ? janela.disco.nome : ""; color: janela.texto; font.pixelSize: 28; font.weight: Font.DemiBold
                                   Layout.fillWidth: true; elide: Text.ElideRight }
                            Text { color: janela.suave; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight
                                   text: janela.disco ? [janela.disco.tipo, janela.disco.modelo, janela.disco.fs].filter(x => x).join("  ·  ") : "" }
                            Text { Layout.topMargin: 8; color: janela.texto; font.pixelSize: 17
                                   text: janela.disco ? janela.disco.usadoTexto + " usados de " + janela.disco.totalTexto : "" }
                            Text { color: janela.verde; font.pixelSize: 15; font.weight: Font.Medium
                                   text: janela.disco ? janela.disco.livreTexto + " livres" : "" }
                            Flow {
                                Layout.fillWidth: true; Layout.topMargin: 6; spacing: 8
                                Etiqueta {
                                    visible: !!(janela.ot.saude && janela.ot.saude.sabe)
                                    cor: janela.ot.saude && janela.ot.saude.bom ? janela.verde : janela.perigo
                                    texto: janela.ot.saude && janela.ot.saude.sabe
                                           ? "Saúde: " + janela.ot.saude.estado + (janela.ot.saude.temperatura ? "  ·  " + janela.ot.saude.temperatura + " °C" : "") : ""
                                }
                                Etiqueta { visible: !!janela.ot.trim; cor: janela.ot.trim && janela.ot.trim.semanal ? janela.verde : janela.aviso
                                           texto: janela.ot.trim ? (janela.ot.trim.semanal ? "SSD otimizado todas as semanas" : "SSD sem otimização automática") : "" }
                                Etiqueta { visible: !!(janela.disco && janela.disco.rede); cor: janela.suave; texto: "Disco de rede: só se mostra o espaço" }
                            }
                            RowLayout {
                                Layout.topMargin: 8; spacing: 10
                                visible: !!(janela.disco && !janela.disco.rede)
                                Botao { texto: "Libertar espaço"; destaque: true; onClicado: janela.pagina = "limpar" }
                                Botao { texto: arm.aAnalisar ? "A analisar…" : "Analisar de novo"; ativo: !arm.aAnalisar; onClicado: arm.analisar() }
                            }
                        }
                    }

                    // barra segmentada, como no Android
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 8
                        visible: !!(janela.disco && !janela.disco.rede)
                        Rectangle {
                            Layout.fillWidth: true; implicitHeight: 14; radius: 7; color: Tema.rgba(1, 1, 1, 0.07); clip: true
                            Row {
                                anchors.fill: parent
                                Repeater {
                                    model: (janela.an.cats || []).filter(c => c.bytes > 0)
                                    Rectangle {
                                        required property var modelData
                                        height: 14
                                        width: janela.disco ? parent.width * modelData.bytes / (janela.disco.usado + janela.disco.livre) : 0
                                        color: modelData.cor
                                        Rectangle { anchors.right: parent.right; width: 1.5; height: parent.height; color: janela.fundo; opacity: 0.6 }
                                    }
                                }
                            }
                        }
                        Text {
                            visible: arm.aAnalisar
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            text: arm.progresso; color: janela.fraco; font.pixelSize: 12
                        }
                    }

                    // as categorias
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        visible: !!(janela.disco && !janela.disco.rede)
                        Text { visible: !(janela.an.cats); text: "A ver o que ocupa o disco… (da primeira vez demora um bocadinho)"
                               color: janela.suave; Layout.topMargin: 10 }
                        Repeater {
                            model: (janela.an.cats || []).filter(c => c.bytes > 0)
                            delegate: Rectangle {
                                id: lc
                                required property var modelData
                                Layout.fillWidth: true; implicitHeight: 58; radius: 12
                                color: mc.containsMouse ? janela.cartaoHover : janela.cartao
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 14
                                    Rectangle { width: 32; height: 32; radius: 9; color: Qt.alpha(lc.modelData.cor, 0.2)
                                        Glifo { anchors.centerIn: parent; tipo: lc.modelData.id; cor: lc.modelData.cor; tam: 18 } }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 5
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text { text: lc.modelData.nome; color: janela.texto; font.pixelSize: 15; Layout.fillWidth: true }
                                            Text { text: lc.modelData.tamanho; color: janela.texto; font.pixelSize: 15; font.weight: Font.Medium }
                                        }
                                        Rectangle { Layout.fillWidth: true; implicitHeight: 4; radius: 2; color: Tema.rgba(1, 1, 1, 0.06)
                                            Rectangle { height: 4; radius: 2; color: lc.modelData.cor; width: Math.max(4, parent.width * lc.modelData.pct) } }
                                    }
                                    Text { text: "›"; color: janela.fraco; font.pixelSize: 22 }
                                }
                                MouseArea { id: mc; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: { janela.catSel = lc.modelData; janela.pagina = "categoria" } }
                            }
                        }
                        Text {
                            visible: !!janela.an.idade
                            Layout.topMargin: 8
                            text: "Analisado " + (janela.an.idade || "") + "  ·  " + (janela.an.ficheiros || 0).toLocaleString(Qt.locale("pt_PT"), "f", 0)
                                  + " ficheiros vistos" + (janela.an.reservado > 0 ? "  ·  " + janela.legivel(janela.an.reservado) + " reservados para o administrador" : "")
                            color: janela.fraco; font.pixelSize: 12
                        }
                    }
                }
            }

            // ────────────── 1. uma categoria
            Flickable {
                contentHeight: pagCat.implicitHeight + 60
                clip: true; boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: pagCat
                    x: 36; y: 24; width: parent.width - 72
                    spacing: 14
                    readonly property var c: janela.catSel || ({ nome: "", topo: [], pastas: [], id: "" })

                    Voltar { texto: janela.disco ? janela.disco.nome : "Voltar"; onClicado: janela.pagina = "disco" }
                    RowLayout {
                        spacing: 14
                        Rectangle { width: 46; height: 46; radius: 13; color: Qt.alpha(pagCat.c.cor || "#888", 0.2)
                            Glifo { anchors.centerIn: parent; tipo: pagCat.c.id; cor: pagCat.c.cor || "#888"; tam: 26 } }
                        ColumnLayout {
                            spacing: 2
                            Text { text: pagCat.c.nome; color: janela.texto; font.pixelSize: 26; font.weight: Font.DemiBold }
                            Text { text: (pagCat.c.tamanho || "") + (pagCat.c.ficheiros ? "  ·  " + pagCat.c.ficheiros.toLocaleString(Qt.locale("pt_PT"), "f", 0) + " ficheiros" : "")
                                   color: janela.suave }
                        }
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave
                        visible: text !== ""
                        text: ({
                            sistema: "O próprio CarinaeOS: programas, bibliotecas, o núcleo e as bases de dados do sistema. Não se mexe aqui; o que dá para limpar está em «Limpar e otimizar».",
                            cache: "Ficheiros temporários que as apps voltam a criar. Limpa-se em «Limpar e otimizar», sem tocar nas apps que estão abertas.",
                            lixeira: "O que já mandaste para a lixeira (e o arquivo da última limpeza). Esvazia em «Limpar e otimizar».",
                            apps: "Aplicativos Flatpak, AppImage e os dados deles. Para desinstalar, usa Configurações › Aplicativos: sai tudo, sem rastros.",
                            dados: "Configurações e dados que os programas guardam na tua pasta (pastas escondidas).",
                            copias: "Cópias de segurança do sistema e de ficheiros."
                        })[pagCat.c.id] || ""
                    }
                    RowLayout {
                        spacing: 10
                        Botao { visible: pagCat.c.id === "apps"; texto: "Gerir aplicativos"; destaque: true; onClicado: arm.abrirAplicativos() }
                        Botao { visible: ["cache", "lixeira", "sistema"].indexOf(pagCat.c.id) >= 0; texto: "Limpar e otimizar"; destaque: true
                                onClicado: janela.pagina = "limpar" }
                    }

                    Titulo { texto: "Pastas que mais ocupam"; visible: (pagCat.c.pastas || []).length > 0 }
                    Repeater {
                        model: pagCat.c.pastas || []
                        delegate: LinhaFicheiro {
                            required property var modelData
                            nome: modelData.curto; sub: ""; tamanho: modelData.tamanho
                            pasta: true; caminho: modelData.caminho
                        }
                    }
                    Titulo { texto: "Maiores ficheiros"; visible: (pagCat.c.topo || []).length > 0 }
                    Repeater {
                        model: pagCat.c.topo || []
                        delegate: LinhaFicheiro {
                            required property var modelData
                            nome: modelData.nome; sub: modelData.pasta; tamanho: modelData.tamanho; caminho: modelData.caminho
                            podeLixeira: pagCat.c.id !== "lixeira" && /^\/home\//.test(modelData.caminho)
                        }
                    }
                }
            }

            // ────────────── 2. limpar e otimizar
            Flickable {
                contentHeight: pagLimpar.implicitHeight + 90
                clip: true; boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                ColumnLayout {
                    id: pagLimpar
                    x: 36; y: 30; width: parent.width - 72
                    spacing: 12

                    // o resumo
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: resumo.implicitHeight + 44; radius: 18
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Tema.rgba(0.55, 0.36, 0.96, 0.28) }
                            GradientStop { position: 1; color: Tema.rgba(0.20, 0.76, 0.56, 0.16) }
                        }
                        RowLayout {
                            id: resumo
                            anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 24; spacing: 20
                            ColumnLayout {
                                Layout.fillWidth: true; Layout.preferredWidth: 100; spacing: 4
                                Text { text: arm.aMedir && !arm.ferramentas.length ? "A medir…" : "Pode libertar até"; color: janela.suave; font.pixelSize: 14 }
                                Text { text: janela.legivel(arm.recuperavel); color: janela.texto; font.pixelSize: 38; font.weight: Font.Bold }
                                Text { Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave; font.pixelSize: 13
                                       text: "«Limpar o que é seguro» tira a cache das apps fechadas, restos de apps desinstaladas e, com a tua senha, pacotes, diário, registos e cópias antigas do sistema. A lixeira e o arquivo da limpeza só saem quando tu disseres." }
                            }
                            ColumnLayout {
                                spacing: 8
                                Botao { texto: "Limpar o que é seguro"; destaque: true; Layout.preferredWidth: 210
                                        ativo: !arm.ocupado && arm.ferramentas.length > 0; onClicado: arm.limparSeguro() }
                                Botao { texto: arm.aMedir ? "A medir…" : "Medir de novo"; ativo: !arm.aMedir && !arm.ocupado
                                        Layout.preferredWidth: 210; onClicado: arm.medirFerramentas() }
                            }
                        }
                    }

                    Titulo { texto: "Limpar" }
                    Repeater {
                        model: arm.ferramentas.filter(f => f.grupo === "limpar")
                        delegate: CartaoFerr { required property var modelData; f: modelData }
                    }

                    Titulo { texto: "Rever antes de apagar" }
                    Repeater {
                        model: arm.ferramentas.filter(f => f.grupo === "rever")
                        delegate: Rectangle {
                            id: rv
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: 64; radius: 14
                            color: mrv.containsMouse ? janela.cartaoHover : janela.cartao
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 14
                                Bola { tipo: rv.modelData.icone; cor: "#3a8dde" }
                                ColumnLayout { Layout.fillWidth: true; spacing: 3
                                    Text { text: rv.modelData.titulo; color: janela.texto; font.pixelSize: 15; font.weight: Font.Medium }
                                    Text { text: rv.modelData.desc; color: janela.suave; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight } }
                                Text { text: "›"; color: janela.fraco; font.pixelSize: 22 }
                            }
                            MouseArea { id: mrv; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: janela.irRever(rv.modelData.id) }
                        }
                    }

                    Titulo { texto: "Otimizar" + (janela.disco && !janela.disco.rede ? "  ·  " + janela.disco.nome : "") }
                    Text {
                        visible: !janela.disco || janela.disco.rede
                        text: "Escolhe à esquerda um disco deste PC para ver o que dá para otimizar."; color: janela.suave
                    }
                    CartaoSimples {
                        visible: !!(janela.ot.saude)
                        glifo: "saude"; cor: janela.ot.saude && janela.ot.saude.sabe ? (janela.ot.saude.bom ? janela.verde : janela.perigo) : janela.fraco
                        titulo: "Saúde do disco"
                        desc: !janela.ot.saude ? "" : (janela.ot.saude.sabe
                              ? janela.ot.saude.estado + "  ·  ligado há " + janela.ot.saude.horas.toLocaleString(Qt.locale("pt_PT"), "f", 0) + " horas"
                                + (janela.ot.saude.temperatura ? "  ·  " + janela.ot.saude.temperatura + " °C" : "")
                                + (janela.ot.saude.maus ? "  ·  " + janela.ot.saude.maus + " setores danificados" : "")
                              : (janela.ot.saude.motivo || "Este disco não dá a informação de saúde."))
                    }
                    CartaoSimples {
                        visible: !!janela.ot.trim
                        glifo: "trim"; cor: janela.verde
                        titulo: "Otimizar o SSD (TRIM)"
                        desc: "Avisa o SSD do espaço que ficou livre: mantém-no rápido e poupa-o. Não apaga nada."
                              + (janela.ot.trim && janela.ot.trim.semanal ? " Já corre sozinho todas as semanas." : "")
                        Botao { texto: "Otimizar agora"; ativo: !arm.ocupado; onClicado: arm.trimAgora() }
                        Botao { visible: !!(janela.ot.trim && !janela.ot.trim.semanal); texto: "Todas as semanas"; ativo: !arm.ocupado; onClicado: arm.trimSemanal() }
                    }
                    CartaoSimples {
                        visible: !!janela.ot.reservado && janela.ot.reservado.bytes > 0
                        glifo: "reservado"; cor: janela.ambar
                        titulo: "Espaço reservado ao administrador"
                        desc: janela.ot.reservado ? janela.legivel(janela.ot.reservado.bytes) + " (" + String(janela.ot.reservado.pct).replace(".", ",")
                              + "%) deste disco só podem ser usados pelo sistema, para ele não parar se o disco encher. "
                              + (janela.ot.reservado.pct > 2.5 && janela.disco && janela.disco.total >= 64 * 1073741824 ? "Num disco deste tamanho, 2% chegam: ganhas uns " + janela.legivel(janela.ot.reservado.bytes * (1 - 2 / janela.ot.reservado.pct)) + " livres."
                                                                 : "Já está num valor bom.") : ""
                        Botao { visible: !!(janela.ot.reservado && janela.ot.reservado.pct > 2.5 && janela.disco && janela.disco.total >= 64 * 1073741824); texto: "Reduzir para 2%"; ativo: !arm.ocupado; onClicado: arm.reservado(2) }
                        Botao { visible: !!(janela.ot.reservado && janela.ot.reservado.pct <= 2.5); texto: "Repor 5%"; ativo: !arm.ocupado; onClicado: arm.reservado(5) }
                    }
                    CartaoSimples {
                        glifo: "auto"; cor: janela.roxo
                        titulo: "Limpeza automática"
                        desc: "Uma vez por semana: apaga o que está na lixeira há mais de 30 dias e as miniaturas de imagens antigas."
                        Interruptor { ligado: arm.automatica; onMudou: (x) => arm.ligarAutomatica(x) }
                    }
                }
            }

            // ────────────── 3. rever (grandes, instaladores, repetidos)
            Item {
                id: pagRever
                readonly property var t: janela.titulosRever[arm.reverTipo] || ["", ""]
                readonly property var ficheiros: arm.reverTipo === "duplicados"
                    ? arm.rever.reduce((a, g) => a.concat(g.ficheiros), []) : arm.rever
                readonly property var escolhidos: ficheiros.filter(x => janela.revSel[x.caminho] !== undefined ? janela.revSel[x.caminho] : !!x.marcado)
                readonly property real bytesEsc: escolhidos.reduce((a, x) => a + (x.bytes || 0), 0)

                ColumnLayout {
                    anchors.fill: parent; anchors.leftMargin: 36; anchors.rightMargin: 36; anchors.topMargin: 30; anchors.bottomMargin: 18
                    spacing: 12
                    Text { text: pagRever.t[0]; color: janela.texto; font.pixelSize: 26; font.weight: Font.DemiBold }
                    Text { text: pagRever.t[1]; color: janela.suave; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Botao { texto: "Mover para a lixeira" + (pagRever.escolhidos.length ? " (" + pagRever.escolhidos.length + ", " + janela.legivel(pagRever.bytesEsc) + ")" : "")
                                destaque: true; perigo: true; ativo: pagRever.escolhidos.length > 0
                                onClicado: { arm.paraLixeira(JSON.stringify(pagRever.escolhidos.map(x => x.caminho))); janela.revSel = {} } }
                        Botao { visible: arm.reverTipo === "duplicados" && arm.rever.length > 0; texto: "Marcar as cópias"
                                onClicado: { const s = {}; for (const x of pagRever.ficheiros) s[x.caminho] = !x.original; janela.revSel = s } }
                        Botao { visible: pagRever.escolhidos.length > 0; texto: "Desmarcar tudo"
                                onClicado: { const s = {}; for (const x of pagRever.ficheiros) s[x.caminho] = false; janela.revSel = s } }
                        Item { Layout.fillWidth: true }
                        Text { visible: arm.reverTipo === "duplicados" && arm.rever.length > 0; color: janela.suave
                               text: arm.rever.length + (arm.rever.length === 1 ? " grupo  ·  " : " grupos  ·  ") + janela.legivel(arm.rever.reduce((a, g) => a + g.sobra, 0)) + " repetidos" }
                    }
                    Text { visible: arm.aRever; text: arm.reverProgresso || "A procurar…"; color: janela.suave }
                    Text { visible: !arm.aRever && arm.rever.length === 0; text: "Nada encontrado. Está tudo arrumado."; color: janela.suave; Layout.topMargin: 20 }

                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true; spacing: 6
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {}
                        model: arm.rever
                        delegate: Loader {
                            required property var modelData
                            width: ListView.view.width
                            sourceComponent: arm.reverTipo === "duplicados" ? compGrupo : compLinha
                            property var dado: modelData
                        }
                    }
                }
                Component {
                    id: compLinha
                    LinhaEscolha { item: parent ? parent.dado : null }
                }
                Component {
                    id: compGrupo
                    Rectangle {
                        readonly property var g: parent ? parent.dado : null
                        implicitHeight: colG.implicitHeight + 20; radius: 14; color: janela.cartao
                        ColumnLayout {
                            id: colG
                            x: 10; y: 10; width: parent.width - 20; spacing: 4
                            Text { text: g ? g.ficheiros.length + " ficheiros iguais de " + g.tamanho + "  ·  " + g.sobraTexto + " a mais" : ""
                                   color: janela.suave; font.pixelSize: 13; Layout.leftMargin: 6; Layout.bottomMargin: 2 }
                            Repeater {
                                model: g ? g.ficheiros : []
                                delegate: LinhaEscolha { required property var modelData; item: modelData; Layout.fillWidth: true; plano: true }
                            }
                        }
                    }
                }
            }
        }
    }

    // ══════════════════════════════════════════ a trabalhar / avisos / confirmação
    Rectangle {
        id: faixa
        visible: arm.ocupado
        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 18
        anchors.horizontalCenterOffset: 134
        width: Math.min(560, rf.implicitWidth + 48); height: 48; radius: 24
        color: Tema.c("#2a2438"); border.color: janela.linha
        RowLayout {
            id: rf
            anchors.centerIn: parent; spacing: 12
            BusyIndicator { running: arm.ocupado; implicitWidth: 24; implicitHeight: 24 }
            Text { text: arm.passo || "A trabalhar…"; color: janela.texto; elide: Text.ElideRight; Layout.maximumWidth: 460 }
        }
    }

    Rectangle {
        id: toast
        property string texto: ""
        function mostrar(t) { texto = t; opacity = 1; tempo.restart() }
        opacity: 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: arm.ocupado ? 76 : 18
        anchors.horizontalCenterOffset: 134
        width: Math.min(640, tt.implicitWidth + 44); height: tt.implicitHeight + 26; radius: 16
        color: Tema.c("#2f2840"); border.color: Tema.rgba(0.55, 0.36, 0.96, 0.5)
        Text { id: tt; anchors.centerIn: parent; width: Math.min(596, implicitWidth); text: toast.texto; color: janela.texto; wrapMode: Text.Wrap }
        Timer { id: tempo; interval: 6000; onTriggered: toast.opacity = 0 }
        MouseArea { anchors.fill: parent; onClicked: toast.opacity = 0 }
    }

    Popup {
        focus: true
        id: confirmacao
        property var f: null
        function abrir(x) { f = x; open() }
        modal: true; anchors.centerIn: parent; width: 440; padding: 26
        background: Rectangle { radius: 18; color: Tema.c("#1d1a29"); border.color: janela.linha }
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.45) }
        ColumnLayout {
            width: parent.width; spacing: 14
            Text { text: confirmacao.f ? confirmacao.f.titulo : ""; color: janela.texto; font.pixelSize: 19; font.weight: Font.DemiBold }
            Text {
                Layout.fillWidth: true; wrapMode: Text.Wrap; color: janela.suave
                text: !confirmacao.f ? "" : (confirmacao.f.id === "arquivo"
                    ? "Vão sair " + confirmacao.f.tamanho + " de vez. Depois disto, o «--voltar» da limpeza de 13/12 deixa de ser possível. Faz isto só se o PC está a funcionar bem."
                    : "Vão sair " + janela.legivel(janela.bytesEscolhidos(confirmacao.f)) + " de vez. O que está na lixeira não volta.")
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight; spacing: 10
                Botao { texto: "Cancelar"; onClicado: confirmacao.close() }
                Botao { texto: "Apagar de vez"; destaque: true; perigo: true
                        onClicado: { arm.limpar(confirmacao.f.id, JSON.stringify(janela.escolhidos(confirmacao.f))); confirmacao.close() } }
            }
        }
    }

    // ══════════════════════════════════════════ peças
    component Botao: Rectangle {
        // 17/12: o Enter carrega no botão principal, mas só dentro de uma janelinha de confirmação
        property bool semEnter: false
        function naJanelinha() {
            for (let p = parent; p; p = p.parent) if (String(p).indexOf("QQuickPopupItem") === 0) return true;
            return false;
        }
        Shortcut { sequences: ["Return", "Enter"]; autoRepeat: false
                   enabled: b.visible && b.enabled && b.ativo && !b.semEnter && b.destaque && b.naJanelinha(); onActivated: b.clicado() }
        id: b
        property string texto
        property bool destaque: false
        property bool perigo: false
        property bool ativo: true
        signal clicado()
        implicitWidth: Math.max(96, tb.implicitWidth + 32); implicitHeight: 38
        radius: 11
        opacity: ativo ? 1 : 0.45
        color: destaque ? (perigo ? (rb.containsMouse ? "#d94a5a" : janela.perigo) : (rb.containsMouse ? "#7c4dff" : janela.roxo))
                        : (rb.containsMouse ? Tema.rgba(1, 1, 1, 0.12) : Tema.rgba(1, 1, 1, 0.07))
        Text { id: tb; anchors.centerIn: parent; text: b.texto; color: b.destaque ? "white" : janela.texto; font.pixelSize: 14; font.weight: Font.DemiBold }
        MouseArea { id: rb; anchors.fill: parent; hoverEnabled: true; enabled: b.ativo; cursorShape: Qt.PointingHandCursor; onClicked: b.clicado() }
    }

    component Voltar: Rectangle {
        id: v
        property string texto
        signal clicado()
        implicitWidth: rv2.implicitWidth + 20; implicitHeight: 32; radius: 9
        color: mv.containsMouse ? janela.cartaoHover : "transparent"
        Row { id: rv2; anchors.verticalCenter: parent.verticalCenter; x: 8; spacing: 6
              Text { text: "‹"; color: janela.ambar; font.pixelSize: 22; anchors.verticalCenter: parent.verticalCenter }
              Text { text: v.texto; color: janela.ambar; anchors.verticalCenter: parent.verticalCenter } }
        MouseArea { id: mv; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: v.clicado() }
    }

    component Titulo: Text {
        property string texto
        text: texto; color: janela.texto; font.pixelSize: 16; font.weight: Font.DemiBold
        Layout.topMargin: 14
    }

    component Etiqueta: Rectangle {
        id: et
        property string texto
        property color cor: janela.verde
        implicitWidth: te.implicitWidth + 22; implicitHeight: 28; radius: 14
        color: Qt.alpha(cor, 0.16)
        Row { anchors.centerIn: parent; spacing: 7
              Rectangle { width: 7; height: 7; radius: 3.5; color: et.cor; anchors.verticalCenter: parent.verticalCenter }
              Text { id: te; text: et.texto; color: janela.texto; font.pixelSize: 13 } }
    }

    component Barra: Rectangle {
        id: br
        property real valor: 0
        implicitHeight: 5; radius: 2.5; color: Tema.rgba(1, 1, 1, 0.09)
        Rectangle { height: parent.height; radius: 2.5; width: Math.max(3, parent.width * Math.min(1, br.valor))
                    color: br.valor > 0.9 ? janela.perigo : (br.valor > 0.75 ? janela.aviso : janela.roxo) }
    }

    component Interruptor: Rectangle {
        id: it
        property bool ligado: false
        signal mudou(bool x)
        implicitWidth: 46; implicitHeight: 26; radius: 13
        color: ligado ? janela.roxo : Tema.rgba(1, 1, 1, 0.16)
        Rectangle { width: 20; height: 20; radius: 10; y: 3; x: it.ligado ? 23 : 3; color: "white"
                    Behavior on x { NumberAnimation { duration: 140 } } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: it.mudou(!it.ligado) }
    }

    component Caixa: Rectangle {
        id: cx
        property bool marcada: false
        signal mudou()
        implicitWidth: 20; implicitHeight: 20; radius: 6
        color: marcada ? janela.roxo : "transparent"
        border.width: marcada ? 0 : 1.5; border.color: janela.fraco
        Text { anchors.centerIn: parent; visible: cx.marcada; text: "✓"; color: "white"; font.pixelSize: 13; font.weight: Font.Bold }
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: cx.mudou() }
    }

    component ItemLado: Rectangle {
        id: il
        property string titulo
        property string glifo
        property string extra: ""
        property bool ativo: false
        signal clicado()
        Layout.fillWidth: true; implicitHeight: 44; radius: 11
        color: ativo ? Tema.rgba(0.55, 0.36, 0.96, 0.20) : (mil.containsMouse ? janela.cartaoHover : "transparent")
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 12
            Glifo { tipo: il.glifo; cor: il.ativo ? janela.ambar : janela.suave; tam: 18 }
            Text { text: il.titulo; color: janela.texto; Layout.fillWidth: true; elide: Text.ElideRight }
            Rectangle { visible: il.extra !== ""; implicitWidth: tx.implicitWidth + 14; implicitHeight: 22; radius: 11; color: Qt.alpha(janela.ambar, 0.18)
                        Text { id: tx; anchors.centerIn: parent; text: il.extra; color: janela.ambar; font.pixelSize: 12; font.weight: Font.DemiBold } }
        }
        MouseArea { id: mil; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: il.clicado() }
    }

    component Bola: Rectangle {
        property string tipo
        property color cor: janela.roxo
        implicitWidth: 38; implicitHeight: 38; radius: 19
        color: Qt.alpha(cor, 0.18)
        Glifo { anchors.centerIn: parent; tipo: parent.tipo; cor: parent.cor; tam: 20 }
    }

    component CartaoSimples: Rectangle {
        id: cs
        property string titulo
        property string desc
        property string glifo
        property color cor: janela.roxo
        default property alias botoes: canto.data
        Layout.fillWidth: true
        implicitHeight: Math.max(70, colCs.implicitHeight + 28)
        radius: 14; color: janela.cartao
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 14
            Bola { tipo: cs.glifo; cor: cs.cor }
            ColumnLayout { id: colCs; Layout.fillWidth: true; Layout.preferredWidth: 100; spacing: 3
                Text { text: cs.titulo; color: janela.texto; font.pixelSize: 15; font.weight: Font.Medium }
                Text { text: cs.desc; color: janela.suave; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap; visible: text !== "" } }
            Row { id: canto; spacing: 8 }
        }
    }

    component CartaoFerr: Rectangle {
        id: cf
        property var f
        readonly property bool aberta: !!janela.abertas[f.id]
        readonly property bool temItens: !!(f.itens && f.itens.length)
        Layout.fillWidth: true
        implicitHeight: colCf.implicitHeight + 26
        radius: 14; color: janela.cartao
        ColumnLayout {
            id: colCf
            x: 16; y: 13; width: parent.width - 32; spacing: 10
            RowLayout {
                Layout.fillWidth: true; spacing: 14
                Bola { tipo: cf.f.icone; cor: cf.f.root ? janela.ambar : janela.verde }
                ColumnLayout { Layout.fillWidth: true; Layout.preferredWidth: 100; spacing: 3
                    RowLayout { spacing: 8
                        Text { text: cf.f.titulo; color: janela.texto; font.pixelSize: 15; font.weight: Font.Medium }
                        Rectangle { visible: !!cf.f.root; implicitWidth: tl.implicitWidth + 12; implicitHeight: 19; radius: 9.5; color: Qt.alpha(janela.ambar, 0.16)
                                    Text { id: tl; anchors.centerIn: parent; text: "pede a senha"; color: janela.ambar; font.pixelSize: 11 } } }
                    Text { text: cf.f.desc; color: janela.suave; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    Text { visible: !!cf.f.aviso; text: cf.f.aviso || ""; color: janela.aviso; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.Wrap }
                }
                Text { text: cf.f.verificar ? "" : (cf.f.bytes > 0 ? janela.legivel(cf.temItens ? janela.bytesEscolhidos(cf.f) : cf.f.bytes) : "")
                       color: janela.texto; font.pixelSize: 15; font.weight: Font.DemiBold }
                Botao { visible: cf.temItens; texto: cf.aberta ? "Fechar" : "Escolher"; onClicado: janela.abrirFerr(cf.f.id) }
                Botao { texto: cf.f.verificar ? "Verificar e limpar" : (cf.f.id === "arquivo" ? "Apagar de vez" : (cf.f.id === "lixeira" ? "Esvaziar" : "Limpar"))
                        destaque: true; perigo: !!cf.f.confirmar
                        ativo: !arm.ocupado && (!cf.temItens || janela.escolhidos(cf.f).length > 0)
                        onClicado: janela.limparFerr(cf.f) }
            }
            ColumnLayout {
                visible: cf.aberta && cf.temItens
                Layout.fillWidth: true; Layout.leftMargin: 52; spacing: 2
                Repeater {
                    model: cf.aberta ? cf.f.itens : []
                    delegate: RowLayout {
                        id: ri
                        required property var modelData
                        Layout.fillWidth: true; spacing: 12; height: 30
                        Caixa { marcada: janela.marcado(cf.f.id, ri.modelData); onMudou: janela.alternar(cf.f.id, ri.modelData)
                                enabled: !ri.modelData.emUso; opacity: ri.modelData.emUso ? 0.35 : 1 }
                        Text { text: ri.modelData.nome; color: ri.modelData.emUso ? janela.fraco : janela.texto; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideMiddle }
                        Text { visible: !!ri.modelData.nota; text: ri.modelData.nota || ""; color: janela.fraco; font.pixelSize: 12 }
                        Text { text: ri.modelData.tamanho; color: janela.suave; font.pixelSize: 13; Layout.preferredWidth: 76; horizontalAlignment: Text.AlignRight }
                    }
                }
            }
        }
    }

    component LinhaFicheiro: Rectangle {
        id: lf
        property string nome
        property string sub
        property string tamanho
        property string caminho
        property bool pasta: false
        property bool podeLixeira: false
        Layout.fillWidth: true; implicitHeight: 50; radius: 11
        color: mlf.containsMouse ? janela.cartaoHover : janela.cartao
        MouseArea { id: mlf; anchors.fill: parent; hoverEnabled: true }
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 12
            Glifo { tipo: lf.pasta ? "pasta" : "ficheiro"; cor: janela.suave; tam: 18 }
            ColumnLayout { Layout.fillWidth: true; spacing: 1
                Text { text: lf.nome; color: janela.texto; font.pixelSize: 14; Layout.fillWidth: true; elide: Text.ElideMiddle }
                Text { visible: lf.sub !== ""; text: lf.sub; color: janela.fraco; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideMiddle } }
            Text { text: lf.tamanho; color: janela.suave; font.pixelSize: 13 }
            Botao { visible: mlf.containsMouse || hover1.containsMouse; texto: "Abrir"; implicitHeight: 30
                    onClicado: arm.abrirPasta(lf.pasta ? lf.caminho : lf.caminho.substring(0, lf.caminho.lastIndexOf("/")))
                    MouseArea { id: hover1; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
            Botao { visible: lf.podeLixeira && (mlf.containsMouse || hover2.containsMouse); texto: "Para a lixeira"; implicitHeight: 30
                    onClicado: arm.paraLixeira(JSON.stringify([lf.caminho]))
                    MouseArea { id: hover2; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
        }
    }

    component LinhaEscolha: Rectangle {
        id: le
        property var item: null
        property bool plano: false
        readonly property bool sel: item ? (janela.revSel[item.caminho] !== undefined ? janela.revSel[item.caminho] : !!item.marcado) : false
        implicitHeight: 52; radius: 11
        color: plano ? (mle.containsMouse ? janela.cartaoHover : "transparent") : (mle.containsMouse ? janela.cartaoHover : janela.cartao)
        MouseArea { id: mle; anchors.fill: parent; hoverEnabled: true
                    onClicked: { const s = Object.assign({}, janela.revSel); s[le.item.caminho] = !le.sel; janela.revSel = s } }
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10; spacing: 12
            Caixa { marcada: le.sel; onMudou: { const s = Object.assign({}, janela.revSel); s[le.item.caminho] = !le.sel; janela.revSel = s } }
            ColumnLayout { Layout.fillWidth: true; spacing: 1
                RowLayout { spacing: 8; Layout.fillWidth: true
                    Text { text: le.item ? le.item.nome : ""; color: janela.texto; font.pixelSize: 14; Layout.fillWidth: true; elide: Text.ElideMiddle }
                    Rectangle { visible: !!(le.item && le.item.original); implicitWidth: to.implicitWidth + 12; implicitHeight: 19; radius: 9.5; color: Qt.alpha(janela.verde, 0.18)
                                Text { id: to; anchors.centerIn: parent; text: "original"; color: janela.verde; font.pixelSize: 11 } }
                    Rectangle { visible: !!(le.item && le.item.nota); implicitWidth: tn.implicitWidth + 12; implicitHeight: 19; radius: 9.5; color: Qt.alpha(janela.ambar, 0.16)
                                Text { id: tn; anchors.centerIn: parent; text: le.item && le.item.nota ? le.item.nota : ""; color: janela.ambar; font.pixelSize: 11 } } }
                Text { text: le.item ? le.item.pastaCurta + "  ·  " + le.item.dataTexto : ""; color: janela.fraco; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideMiddle } }
            Text { text: le.item ? le.item.tamanho : ""; color: janela.suave; font.pixelSize: 13 }
            Botao { visible: mle.containsMouse || h3.containsMouse; texto: "Abrir pasta"; implicitHeight: 30
                    onClicado: arm.abrirPasta(le.item.pasta)
                    MouseArea { id: h3; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton } }
        }
    }

    // o anel do disco: cada categoria um arco, com a percentagem usada ao centro
    component Anel: Item {
        id: an
        property var cats: []
        property real usado: 0
        property real total: 1
        onCatsChanged: tela.requestPaint()
        onUsadoChanged: tela.requestPaint()
        Canvas {
            id: tela
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            onPaint: {
                const ctx = getContext("2d"); ctx.reset();
                const cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 12, w = 16;
                ctx.lineCap = "butt"; ctx.lineWidth = w;
                ctx.strokeStyle = Tema.escuro ? "rgba(255,255,255,0.07)" : "rgba(40,30,80,0.08)";
                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();
                let a = -Math.PI / 2; const gap = 0.025;
                const cs = an.cats.filter(c => c.bytes > 0);
                if (!cs.length && an.usado > 0) {
                    ctx.strokeStyle = "#8b5cf6"; ctx.beginPath(); ctx.arc(cx, cy, r, a, a + Math.PI * 2 * an.usado / an.total); ctx.stroke(); return;
                }
                for (const c of cs) {
                    const da = Math.PI * 2 * c.bytes / Math.max(1, an.total);
                    if (da <= gap * 1.5) { a += da; continue }
                    ctx.strokeStyle = c.cor; ctx.beginPath(); ctx.arc(cx, cy, r, a + gap / 2, a + da - gap / 2); ctx.stroke();
                    a += da;
                }
            }
        }
        Column {
            anchors.centerIn: parent; spacing: 0
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.round(100 * an.usado / Math.max(1, an.total)) + "%"
                   color: janela.texto; font.pixelSize: 38; font.weight: Font.Bold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "usado"; color: janela.suave; font.pixelSize: 13 }
        }
        Connections { target: Tema; function onEscuroChanged() { tela.requestPaint() } }
    }

    // um disco desenhado (sistema, disco, usb, rede)
    component IconeDisco: Rectangle {
        id: idc
        property string tipo: "disco"
        width: 40; height: 40; radius: 11
        readonly property color tinta: tipo === "sistema" ? "#8b5cf6" : tipo === "usb" ? "#f0a33a" : tipo === "rede" ? "#3a8dde" : "#2fb67c"
        color: Qt.alpha(tinta, 0.2)
        Glifo { anchors.centerIn: parent; tipo: idc.tipo === "rede" ? "rede" : (idc.tipo === "usb" ? "usb" : "disco"); cor: idc.tinta; tam: 22 }
    }

    // ícones desenhados (não dependem do tema de ícones instalado)
    component Glifo: Canvas {
        id: gl
        property string tipo
        property color cor: "white"
        property real tam: 20
        width: tam; height: tam
        implicitWidth: tam; implicitHeight: tam
        onWidthChanged: requestPaint()
        onTipoChanged: requestPaint()
        onCorChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset();
            const s = width / 24; c.scale(s, s);
            c.strokeStyle = cor; c.fillStyle = cor; c.lineWidth = 1.9; c.lineCap = "round"; c.lineJoin = "round";
            const R = (x, y, w, h, r) => { c.beginPath(); c.roundedRect(x, y, w, h, r, r); };
            const L = (pts) => { c.beginPath(); c.moveTo(pts[0], pts[1]); for (let i = 2; i < pts.length; i += 2) c.lineTo(pts[i], pts[i + 1]); c.stroke(); };
            switch (tipo) {
            case "disco": case "sistema":
                R(3, 6, 18, 12, 3); c.stroke(); c.beginPath(); c.arc(16.5, 12, 1.4, 0, 7); c.fill(); L([6.5, 12, 11, 12]); break;
            case "usb":
                R(7, 3, 10, 12, 2); c.stroke(); R(5, 13, 14, 8, 2.5); c.fill(); break;
            case "rede":
                R(4, 4, 16, 7, 2); c.stroke(); L([12, 11, 12, 16]); L([5, 19, 19, 19]); c.beginPath(); c.arc(12, 19, 1.8, 0, 7); c.fill(); break;
            case "apps":
                R(4, 4, 7, 7, 2); c.fill(); R(13, 4, 7, 7, 2); c.fill(); R(4, 13, 7, 7, 2); c.fill(); R(13, 13, 7, 7, 2); c.stroke(); break;
            case "imagens":
                R(3, 5, 18, 14, 3); c.stroke(); L([5, 17, 10, 11, 14, 15, 16, 13, 19, 17]); c.beginPath(); c.arc(16, 9, 1.6, 0, 7); c.fill(); break;
            case "videos":
                R(3, 5, 18, 14, 3); c.stroke(); c.beginPath(); c.moveTo(10, 9); c.lineTo(15.5, 12); c.lineTo(10, 15); c.closePath(); c.fill(); break;
            case "audio":
                L([9, 17, 9, 5, 19, 3, 19, 15]); c.beginPath(); c.arc(7, 17, 2.4, 0, 7); c.fill(); c.beginPath(); c.arc(17, 15, 2.4, 0, 7); c.fill(); break;
            case "documentos": case "ficheiro":
                c.beginPath(); c.moveTo(6, 3); c.lineTo(14, 3); c.lineTo(19, 8); c.lineTo(19, 21); c.lineTo(6, 21); c.closePath(); c.stroke();
                L([14, 3, 14, 8, 19, 8]); if (tipo === "documentos") { L([9, 13, 16, 13]); L([9, 17, 14, 17]); } break;
            case "arquivos":
                R(4, 7, 16, 13, 2); c.stroke(); L([3, 7, 21, 7]); L([5, 7, 7, 3, 17, 3, 19, 7]); L([12, 10, 12, 16]); L([9.5, 13.5, 12, 16, 14.5, 13.5]); break;
            case "copias":
                R(7, 3, 13, 13, 2.5); c.stroke(); R(4, 8, 13, 13, 2.5); c.fill(); break;
            case "dados":
                c.beginPath(); c.ellipse(5, 3, 14, 5); c.stroke(); L([5, 5.5, 5, 18.5]); L([19, 5.5, 19, 18.5]);
                c.beginPath(); c.arc(12, 11, 7, 0.2, Math.PI - 0.2); c.stroke(); c.beginPath(); c.arc(12, 16, 7, 0.2, Math.PI - 0.2); c.stroke(); break;
            case "cache": case "limpar":
                L([14, 3, 10.5, 12]); c.beginPath(); c.moveTo(6, 12); c.lineTo(15, 12); c.lineTo(17, 21); c.lineTo(4, 21); c.closePath(); c.stroke();
                L([8, 16, 8, 21]); L([11, 16, 11, 21]); break;
            case "lixeira":
                L([4, 6, 20, 6]); L([9, 6, 9.5, 3, 14.5, 3, 15, 6]); c.beginPath(); c.moveTo(6, 6); c.lineTo(7, 21); c.lineTo(17, 21); c.lineTo(18, 6); c.stroke();
                L([10, 10, 10, 17]); L([14, 10, 14, 17]); break;
            case "sistema2": case "pacotes":
                c.beginPath(); c.moveTo(12, 3); c.lineTo(20, 7); c.lineTo(20, 17); c.lineTo(12, 21); c.lineTo(4, 17); c.lineTo(4, 7); c.closePath(); c.stroke();
                L([4, 7, 12, 11, 20, 7]); L([12, 11, 12, 21]); break;
            case "registos":
                R(4, 3, 16, 18, 2.5); c.stroke(); L([8, 8, 16, 8]); L([8, 12, 16, 12]); L([8, 16, 13, 16]); break;
            case "restos":
                c.beginPath(); c.arc(8, 12, 4.5, Math.PI * 0.3, Math.PI * 1.7); c.stroke(); c.beginPath(); c.arc(16, 12, 4.5, -Math.PI * 0.7, Math.PI * 0.7); c.stroke();
                L([11, 4, 12, 7]); L([13, 20, 12, 17]); break;
            case "codigo":
                L([8, 7, 3, 12, 8, 17]); L([16, 7, 21, 12, 16, 17]); L([14, 4, 10, 20]); break;
            case "grande":
                R(3, 3, 18, 18, 3); c.stroke(); L([9, 15, 15, 9]); L([10, 9, 15, 9, 15, 14]); break;
            case "duplicados":
                R(8, 3, 12, 15, 2); c.stroke(); R(4, 7, 12, 15, 2); c.fill(); break;
            case "pasta":
                c.beginPath(); c.moveTo(3, 7); c.lineTo(3, 19); c.lineTo(21, 19); c.lineTo(21, 9); c.lineTo(12, 9); c.lineTo(10, 6); c.lineTo(3, 6); c.closePath(); c.stroke(); break;
            case "saude":
                c.beginPath(); c.moveTo(12, 20); c.bezierCurveTo(2, 13, 3, 4, 9, 5); c.bezierCurveTo(11, 5.4, 12, 7, 12, 7);
                c.bezierCurveTo(12, 7, 13, 5.4, 15, 5); c.bezierCurveTo(21, 4, 22, 13, 12, 20); c.stroke(); L([6, 12, 9, 12, 10.5, 9.5, 13, 14.5, 14.5, 12, 18, 12]); break;
            case "trim":
                c.beginPath(); c.moveTo(13, 2); c.lineTo(5, 13); c.lineTo(11, 13); c.lineTo(10, 22); c.lineTo(19, 10); c.lineTo(13, 10); c.closePath(); c.fill(); break;
            case "reservado":
                R(5, 10, 14, 11, 2.5); c.stroke(); c.beginPath(); c.arc(12, 9, 4, Math.PI, 0); c.stroke(); L([8, 9, 8, 10]); L([16, 9, 16, 10]);
                c.beginPath(); c.arc(12, 15.5, 1.5, 0, 7); c.fill(); break;
            case "auto":
                c.beginPath(); c.arc(12, 12, 8.5, 0, 7); c.stroke(); L([12, 7, 12, 12, 15.5, 14]); break;
            case "outros":
                c.beginPath(); c.arc(6, 12, 1.8, 0, 7); c.fill(); c.beginPath(); c.arc(12, 12, 1.8, 0, 7); c.fill(); c.beginPath(); c.arc(18, 12, 1.8, 0, 7); c.fill(); break;
            default:
                c.beginPath(); c.arc(12, 12, 7, 0, 7); c.stroke();
            }
        }
    }
}
