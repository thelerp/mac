pragma Singleton
import QtQuick

QtObject {
    readonly property string stateHome: "/tmp"
    readonly property string path: ""
    readonly property bool ready: true
    readonly property int generation: 0
    readonly property var appUsage: ({})

    signal changed()
    signal keyChanged(string key)

    function get(key) { return undefined; }
    function set(key, value) { return false; }
    function patch(values) { return false; }
    function remove(key) { return false; }
    function reload() { return true; }
    function flush() {}
}
