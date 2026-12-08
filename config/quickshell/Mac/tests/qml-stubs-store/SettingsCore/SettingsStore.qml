pragma Singleton
// Read-only SettingsStore double for the B5 harness.
//
// The real C++ store is read-only when LERP_SETTINGS_READ_ONLY=1. This fake
// models that state by default: reads/reload work, every mutator is recorded
// and returns false. The smoke asserts that the facade never invokes one.
import QtQuick
import B5Env

QtObject {
    id: store

    readonly property string configHome: B5Env.configHome
    readonly property string path: configHome + "/lerp/config.json"
    readonly property int schemaVersion: 1
    property bool ready: true
    property int generation: 0

    property var appearance: ({})
    property var glass: ({})
    property var bar: ({})
    property var input: ({})
    property var power: ({})
    property var notifications: ({})
    property var spotlight: ({})
    property var system: ({})
    property var dock: ({})
    property var widgets: ({})
    property var tokens: ({})
    property var plugins: ({})
    property var titlebars: ({})
    property var diagnostics: []

    property bool readOnly: true
    property bool writeOk: true
    property int reloadCalls: 0
    property int totalMutations: 0
    property var mutatorCalls: []
    property var readCalls: []
    property var values: ({})
    property var overlays: ({})
    property var globalOnlyMap: ({})
    property var monitorPaths: ({})
    property var defaultsMap: ({
        appearance: { variant: "mac", accent: "#0a84ff" },
        glass: { enabled: true, style: "liquid", blurEnabled: true },
        bar: { showSeconds: false, profile: "full" },
        input: { kbRepeatRate: 35, tpTap: true },
        power: { keepAwake: false, idleLockMinutes: 10 },
        notifications: { notificationsEnabled: true, notifDnd: false },
        spotlight: { spotlightEnabled: true, clipHistory: true },
        system: { language: "auto", terminal: "kitty" },
        dock: { iconSize: 48, pins: [] },
        widgets: { tempUnit: "celsius", widgets: [] },
        tokens: { radius: 12, space: 8 },
        plugins: { enabled: true, disabled: [] },
        titlebars: { hidden: [], forced: [] }
    })

    function resetFixture() {
        ready = true;
        generation = 0;
        reloadCalls = 0;
        readOnly = true;
        writeOk = true;
        appearance = ({});
        glass = ({});
        bar = ({});
        input = ({});
        power = ({});
        notifications = ({});
        spotlight = ({});
        system = ({});
        dock = ({});
        widgets = ({});
        tokens = ({});
        plugins = ({});
        titlebars = ({});
        diagnostics = [];
        mutatorCalls = [];
        totalMutations = 0;
        readCalls = [];
        values = ({});
        overlays = ({});
        globalOnlyMap = ({});
        monitorPaths = ({});
    }

    function bumpGeneration() { generation++; }

    function reload() {
        reloadCalls++;
        generation++;
        return true;
    }

    function seed(section, key, value) {
        var next = Object.assign({}, values);
        var own = Object.assign({}, next[section] || ({}));
        own[key] = value;
        next[section] = own;
        values = next;
    }
    function seedOverlay(section, screen, value) {
        var next = Object.assign({}, overlays);
        var own = Object.assign({}, next[section] || ({}));
        own[screen] = value;
        next[section] = own;
        overlays = next;
    }
    function seedGlobalOnly(section, keys) {
        var next = Object.assign({}, globalOnlyMap);
        next[section] = keys;
        globalOnlyMap = next;
    }
    function seedMonitorPath(screen, value) {
        var next = Object.assign({}, monitorPaths);
        next[screen] = value;
        monitorPaths = next;
    }

    function _read(name, args) {
        var call = [name];
        for (var i = 0; i < args.length; i++) call.push(args[i]);
        var next = readCalls.slice();
        next.push(call);
        readCalls = next;
    }
    function pushDiagnostic(code, diagPath, message) {
        var next = diagnostics.slice();
        next.push({ code: code, path: diagPath, message: message });
        diagnostics = next;
    }

    function _mutate(name, args) {
        totalMutations++;
        var call = [name];
        for (var i = 0; i < args.length; i++) call.push(args[i]);
        var next = mutatorCalls.slice();
        next.push(call);
        mutatorCalls = next;
        return writeOk;
    }

    function get(section, key) {
        _read("get", [section, key]);
        var own = values[section];
        return own ? own[key] : undefined;
    }
    function defaults(section) {
        _read("defaults", [section]);
        return defaultsMap[section];
    }
    function forScreen(section, screenName) {
        _read("forScreen", [section, screenName]);
        var byScreen = overlays[section];
        if (byScreen && byScreen[screenName] !== undefined) return byScreen[screenName];
        return ({ _globalOnly: globalOnly(section), _screen: screenName, _overlay: false });
    }
    function globalOnly(section) {
        _read("globalOnly", [section]);
        var keys = globalOnlyMap[section];
        return keys === undefined ? [] : keys;
    }
    function monitorPath(screenName) {
        _read("monitorPath", [screenName]);
        var value = monitorPaths[screenName];
        return value === undefined ? "" : value;
    }

    function set(section, key, value) { return _mutate("set", [section, key, value]); }
    function patch(section, values) { return _mutate("patch", [section, values]); }
    function patchBatch(sectionPatches) { return _mutate("patchBatch", [sectionPatches]); }
    function reset(section) { return _mutate("reset", [section]); }
    function setForScreen(section, screen, key, value) {
        return _mutate("setForScreen", [section, screen, key, value]);
    }
    function flush() { _mutate("flush", []); }
    function scheduleSave() { _mutate("scheduleSave", []); }
}
