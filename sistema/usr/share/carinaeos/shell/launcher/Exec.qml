// Substituto de P5Support.DataSource (engine executable).
import QtQuick

QtObject {
    signal newData(string source, var data)

    property var connectedSources: []
    property string engine: ""

    function connectSource(cmd) {
        const s = String(cmd);
        sistema.exec(s, function (saida, codigo) {
            newData(s, { "stdout": saida, "exit code": codigo });
        });
    }

    function disconnectSource(cmd) {}
}
