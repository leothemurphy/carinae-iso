import QtQuick
// Calendário do mês (a semana começa à segunda); hoje marcado
Item {
    id: cal
    property var w
    property var cartao
    readonly property real altura: coluna.implicitHeight
    property date hoje: new Date()
    property int ano: hoje.getFullYear()
    property int mes: hoje.getMonth()
    Timer { interval: 60000; running: true; repeat: true; onTriggered: cal.hoje = new Date() }
    readonly property int primeiro: (new Date(ano, mes, 1).getDay() + 6) % 7      // 0 = segunda
    readonly property int diasMes: new Date(ano, mes + 1, 0).getDate()
    readonly property int linhas: Math.ceil((primeiro + diasMes) / 7)
    function mudar(n) { let m = mes + n, a = ano; while (m < 0) { m += 12; a--; } while (m > 11) { m -= 12; a++; } mes = m; ano = a; }
    Column {
        id: coluna
        width: parent.width
        spacing: 6
        Item {
            width: parent.width; height: 30
            Texto {
                anchors.verticalCenter: parent.verticalCenter
                text: cal.w.meses[cal.mes].charAt(0).toUpperCase() + cal.w.meses[cal.mes].substring(1) + " " + cal.ano
                font.pixelSize: 16; font.weight: Font.DemiBold
                MouseArea { anchors.fill: parent; onClicked: { cal.mes = cal.hoje.getMonth(); cal.ano = cal.hoje.getFullYear(); } }
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                Botao { icone: "go-previous"; onClicado: cal.mudar(-1) }
                Botao { icone: "go-next"; onClicado: cal.mudar(1) }
            }
        }
        Grid {
            columns: 7
            readonly property real cel: (parent.width) / 7
            Repeater {
                model: ["S", "T", "Q", "Q", "S", "S", "D"]
                delegate: Texto {
                    required property string modelData
                    width: parent.cel; height: 20; horizontalAlignment: Text.AlignHCenter
                    text: modelData; font.pixelSize: 11; opacity: 0.6
                }
            }
            Repeater {
                model: cal.linhas * 7
                delegate: Item {
                    required property int index
                    readonly property int dia: index - cal.primeiro + 1
                    readonly property bool valido: dia >= 1 && dia <= cal.diasMes
                    readonly property bool eHoje: valido && dia === cal.hoje.getDate() && cal.mes === cal.hoje.getMonth() && cal.ano === cal.hoje.getFullYear()
                    width: parent.cel; height: 28
                    Rectangle {
                        anchors.centerIn: parent; width: 26; height: 26; radius: 13
                        visible: parent.eHoje; color: "#7c4dff"
                    }
                    Texto {
                        anchors.centerIn: parent
                        visible: parent.valido
                        text: parent.dia
                        font.pixelSize: 13; font.weight: parent.eHoje ? Font.Bold : Font.Normal
                        opacity: (index % 7) >= 5 && !parent.eHoje ? 0.65 : 1
                    }
                }
            }
        }
    }
}
