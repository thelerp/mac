pragma Singleton
import QtQuick

QtObject {
    id: root

    readonly property string stateHome: "/tmp"
    readonly property string path: "/tmp/state.json"
    readonly property bool ready: true
    property int _generation: 1
    readonly property int generation: _generation
    property var appUsage: ({})
    property bool _writeOk: true
    property var _calls: []

    signal changed()
    signal keyChanged(string key)

    function get(key) { return key === "appUsage" ? appUsage : undefined; }
    function set(key, value) {
        var next = _calls.slice();
        next.push(["set", key, value]);
        _calls = next;
        if (!_writeOk) return false;
        if (key === "appUsage") appUsage = value;
        _generation++;
        keyChanged(key);
        changed();
        return true;
    }
    function patch(values) { return _writeOk; }
    function remove(key) { return _writeOk; }
    function reload() { return true; }
    function flush() {}
}
