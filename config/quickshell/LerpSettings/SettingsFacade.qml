pragma Singleton

import QtQuick
import SettingsCore

// Read-only SettingsStore facade; in LERP_SETTINGS_READ_ONLY=1 mode SettingsStore
// forwards writes over org.lerp.Settings D-Bus and receives SectionChanged push updates.
QtObject {
    id: facade

    readonly property var glassTintChoices: [
        "#17171a", "#f7f7f9", "#0a84ff", "#5e5ce6", "#bf5af2",
        "#ff375f", "#ff9f0a", "#ffd60a", "#30d158", "#64d2ff"
    ]

    readonly property string configHome: SettingsStore.configHome
    readonly property string path: SettingsStore.path
    readonly property bool ready: SettingsStore.ready
    readonly property int generation: SettingsStore.generation

    // Qt 6 wraps QVariantList inside QVariantMap as a sequence where Array.isArray() is false.
    function toJs(value) {
        if (value === undefined || value === null || typeof value !== "object")
            return value;
        if (Array.isArray(value)
                || (typeof value.length === "number" && typeof value[Symbol.iterator] === "function")) {
            var arr = new Array(value.length);
            for (var i = 0; i < value.length; ++i)
                arr[i] = toJs(value[i]);
            return arr;
        }
        var out = {};
        var keys = Object.keys(value);
        for (var j = 0; j < keys.length; ++j) {
            var k = keys[j];
            out[k] = toJs(value[k]);
        }
        return out;
    }

    readonly property var appearance: facade.toJs(SettingsStore.appearance)
    readonly property var glass: facade.toJs(SettingsStore.glass)
    readonly property var bar: facade.toJs(SettingsStore.bar)
    readonly property var input: facade.toJs(SettingsStore.input)
    readonly property var power: facade.toJs(SettingsStore.power)
    readonly property var notifications: facade.toJs(SettingsStore.notifications)
    readonly property var spotlight: facade.toJs(SettingsStore.spotlight)
    readonly property var system: facade.toJs(SettingsStore.system)
    readonly property var dock: facade.toJs(SettingsStore.dock)
    readonly property var widgets: facade.toJs(SettingsStore.widgets)
    readonly property var tokens: facade.toJs(SettingsStore.tokens)
    readonly property var plugins: facade.toJs(SettingsStore.plugins)
    readonly property var titlebars: facade.toJs(SettingsStore.titlebars)
    readonly property var diagnostics: facade.toJs(SettingsStore.diagnostics)

    property string writeError: ""
    property int _diagSeen: 0

    property Connections storeDiagnostics: Connections {
        target: SettingsStore
        ignoreUnknownSignals: true
        function onDiagnosticsChanged() {
            var list = SettingsStore.diagnostics || [];
            if (list.length < facade._diagSeen)
                facade._diagSeen = 0;
            for (var i = facade._diagSeen; i < list.length; ++i) {
                var entry = list[i];
                if (entry && entry.code === "dbus.call")
                    facade.writeError = "shell-unavailable";
            }
            facade._diagSeen = list.length;
        }
    }

    function _recordWrite(ok) {
        if (!ok)
            writeError = "shell-unavailable";
        return ok;
    }

    function get(section, key) { return facade.toJs(SettingsStore.get(section, key)); }
    function reload() { return SettingsStore.reload(); }
    function forScreen(section, screenName) { return facade.toJs(SettingsStore.forScreen(section, screenName)); }
    function flush() { SettingsStore.flush(); }

    function set(section, key, value) {
        if (value === undefined) return false;
        writeError = "";
        return _recordWrite(SettingsStore.set(section, key, value) === true);
    }

    function setForScreen(section, screenName, key, value) {
        if (value === undefined) return false;
        writeError = "";
        return _recordWrite(SettingsStore.setForScreen(section, screenName, key, value) === true);
    }

    function patch(section, values) {
        if (!values || typeof values !== "object" || Array.isArray(values)) return false;
        if (Object.keys(values).length === 0) return false;
        writeError = "";
        return _recordWrite(SettingsStore.patch(section, values) === true);
    }

    function patchBatch(sectionPatches) {
        if (!sectionPatches || typeof sectionPatches !== "object" || Array.isArray(sectionPatches)) return false;
        if (Object.keys(sectionPatches).length === 0) return false;
        writeError = "";
        return _recordWrite(SettingsStore.patchBatch(sectionPatches) === true);
    }

    function reset(section) {
        writeError = "";
        return _recordWrite(SettingsStore.reset(section) === true);
    }

    function setState(key, value) {
        if (value === undefined) return false;
        return StateStore.set(key, value) === true;
    }

    function defaults(section) { return facade.toJs(SettingsStore.defaults(section)); }
    function defaultsAppearance() { return facade.toJs(SettingsStore.defaults("appearance")); }
    function defaultsBar() { return facade.toJs(SettingsStore.defaults("bar")); }
    function defaultsInput() { return facade.toJs(SettingsStore.defaults("input")); }
    function defaultsPower() { return facade.toJs(SettingsStore.defaults("power")); }
    function defaultsNotifications() { return facade.toJs(SettingsStore.defaults("notifications")); }
    function defaultsSpotlight() { return facade.toJs(SettingsStore.defaults("spotlight")); }
    function defaultsSystem() { return facade.toJs(SettingsStore.defaults("system")); }
    function defaultsDock() { return facade.toJs(SettingsStore.defaults("dock")); }
    function defaultGlass() { return facade.toJs(SettingsStore.defaults("glass")); }
    function defaultsWidgets() { return facade.toJs(SettingsStore.defaults("widgets")); }
    function defaultsTitlebars() { return facade.toJs(SettingsStore.defaults("titlebars")); }
    function defaultsPlugins() { return facade.toJs(SettingsStore.defaults("plugins")); }
    function defaultTokens() { return facade.toJs(SettingsStore.defaults("tokens")); }

    function resolveGlassMode(g, profile) {
        if (!g || g.enabled === false || g.blurEnabled === false) return "none";
        if (g.reduceTransparency === true || profile === "lite" || g.style === "frost") return "frost";
        return "liquid";
    }

    function glassMode() {
        void generation;
        var b = SettingsStore.bar;
        return resolveGlassMode(SettingsStore.glass, b ? b.profile : "full");
    }

    function glassBlurOn() {
        return glassMode() !== "none" && SettingsStore.glass && SettingsStore.glass.blurEnabled !== false;
    }
}
