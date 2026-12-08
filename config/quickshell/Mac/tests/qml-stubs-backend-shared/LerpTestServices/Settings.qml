pragma Singleton
// Recording Settings facade. It keeps the bar section writable and merges
// patches into it, so readonly bindings in the service update exactly as they
// do against the real store. No file is read or written.
import QtQml

QtObject {
    id: settings
    property var bar: ({})
    property var input: ({})
    property var power: ({})
    property var notifications: ({})
    property var spotlight: ({})
    property var system: ({})
    property bool ready: true
    property var patches: []

    function patch(section, values) {
        var log = patches.slice();
        log.push({ section: String(section), values: values });
        patches = log;

        var sec = String(section);
        if (sec === "bar" || sec === "input" || sec === "power"
                || sec === "notifications" || sec === "spotlight" || sec === "system") {
            var cur = settings[sec] || ({});
            var next = {};
            for (var key in cur) next[key] = cur[key];
            for (var added in values) next[added] = values[added];
            settings[sec] = next;
        }
        return true;
    }
}
