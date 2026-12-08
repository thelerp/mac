pragma Singleton
import QtQuick

QtObject {
    property bool on: false
    property var adapter: null
    function stopScan() {}
    function setPowered(v) { on = !!v; }
}
