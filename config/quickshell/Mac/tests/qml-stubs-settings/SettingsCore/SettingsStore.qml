pragma Singleton
import QtQuick

// Fixture for the unversioned SettingsCore import in the Settings-writer smoke.
// Its public Q_PROPERTY surface mirrors settings-core/src/SettingsStore.h:34-48.
QtObject {
    id: root

    readonly property string configHome: "/tmp"
    readonly property string path: "/tmp/config.json"
    readonly property int schemaVersion: 1
    readonly property bool ready: true
    property int _generation: 1
    readonly property int generation: _generation
    readonly property var appearance: ({})
    readonly property var glass: ({})
    readonly property var bar: ({})
    readonly property var input: ({})
    readonly property var power: ({})
    readonly property var notifications: ({})
    readonly property var spotlight: ({})
    readonly property var system: ({})
    readonly property var dock: ({})
    readonly property var widgets: ({})
    readonly property var tokens: ({})
    readonly property var plugins: ({})
    readonly property var titlebars: ({})
    property var _diagnostics: []
    readonly property var diagnostics: _diagnostics
    property bool _writeOk: true
    property var _calls: []

    signal changed()
    function notifyChangedForTest() {
        root._generation++;
        root.changed();
    }
    function _record(name, args) {
        var next = root._calls.slice();
        next.push([name].concat(args));
        root._calls = next;
        return root._writeOk;
    }
    function get(section, key) { return undefined; }
    function set(section, key, value) { return _record("set", [section, key, value]); }
    function patch(section, values) { return _record("patch", [section, values]); }
    function patchBatch(sectionPatches) { return _record("patchBatch", [sectionPatches]); }
    function reset(section) { return _record("reset", [section]); }
    function reload() { return true; }
    function flush() { _record("flush", []); }
    function forScreen(section, screen) { return ({}); }
    function setForScreen(section, screen, key, value) { return _record("setForScreen", [section, screen, key, value]); }
    function globalOnly(section) { return []; }
    function monitorPath(screen) { return ""; }
    function defaults(section) { return ({}); }
}
