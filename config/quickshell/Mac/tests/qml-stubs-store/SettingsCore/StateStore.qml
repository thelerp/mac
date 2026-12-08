pragma Singleton
import QtQuick
import B5Env

QtObject {
    id: stateStore

    readonly property string stateHome: B5Env.configHome
    readonly property string path: stateHome + "/lerp/state.json"
    property bool ready: true
    property int generation: 0
    property var appUsage: ({})
    property bool writeOk: true
    property var mutatorCalls: []

    function resetFixture() {
        ready = true;
        generation = 0;
        appUsage = ({});
        writeOk = true;
        mutatorCalls = [];
    }

    function get(key) { return key === "appUsage" ? appUsage : undefined; }
    function set(key, value) {
        var next = mutatorCalls.slice();
        next.push(["set", key, value]);
        mutatorCalls = next;
        if (!writeOk) return false;
        if (key === "appUsage") appUsage = value;
        generation++;
        return true;
    }
    function patch(values) { return writeOk; }
    function remove(key) { return writeOk; }
    function reload() { generation++; return true; }
    function flush() {}
}
