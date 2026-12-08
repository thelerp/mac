pragma Singleton
// Recording Settings facade for the desktop tools smoke. `set` updates the
// bar object so the service's derived readonly properties change exactly as
// they would with the real store, unless setResult is false (write rejected).
import QtQml

QtObject {
    id: settings
    property var bar: ({})
    property var power: ({ keepAwake: false })
    property var system: ({ nightTemp: 4000, nightOn: false })
    property var dock: ({})
    property int generation: 1
    property var calls: []
    property bool setResult: true

    function set(section, key, value) {
        var next = calls.slice();
        next.push({ section: section, key: key, value: value });
        calls = next;
        if (!setResult) return false;
        if (section === "bar" || section === "power" || section === "system" || section === "dock") {
            var out = {};
            var now = settings[section] || {};
            for (var k in now) out[k] = now[k];
            out[key] = value;
            settings[section] = out;
        }
        generation++;
        return true;
    }

    function forScreen(section, screenName) {
        var out = {};
        if (section !== "bar" && section !== "dock") return out;
        var source = section === "bar" ? (bar || {}) : (dock || {});
        for (var k in source) out[k] = source[k];
        out._screen = screenName;
        return out;
    }

    function reset() {
        bar = ({});
        power = ({ keepAwake: false });
        system = ({ nightTemp: 4000, nightOn: false });
        dock = ({});
        generation = 1;
        calls = [];
        setResult = true;
    }
}
