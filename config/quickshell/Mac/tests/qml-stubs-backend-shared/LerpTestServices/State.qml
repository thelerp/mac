pragma Singleton
import QtQml

QtObject {
    id: state
    property var appUsage: ({})
    property bool ready: true
    property int generation: 1
    property var sets: []

    function get(key) { return key === "appUsage" ? appUsage : undefined; }
    function set(key, value) {
        var log = sets.slice();
        log.push({ key: String(key), value: value });
        sets = log;
        if (key === "appUsage") appUsage = value;
        generation++;
        return true;
    }
    function reset() {
        appUsage = ({});
        sets = [];
        generation = 1;
    }
}
