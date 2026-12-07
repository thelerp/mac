pragma Singleton

import QtQuick
import Quickshell.Io
import SettingsCore

// Read-only SettingsStore view; writes serialize over shell IPC so only the shell edits config.json.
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
        try {
            return JSON.parse(JSON.stringify(value));
        } catch (e) {
            return value;
        }
    }

    readonly property var appearance: facade.toJs(SettingsStore.appearance)
    readonly property var glass: facade.toJs(SettingsStore.glass)
    readonly property var bar: facade.toJs(SettingsStore.bar)
    readonly property var dock: facade.toJs(SettingsStore.dock)
    readonly property var widgets: facade.toJs(SettingsStore.widgets)
    readonly property var tokens: facade.toJs(SettingsStore.tokens)
    readonly property var plugins: facade.toJs(SettingsStore.plugins)
    readonly property var titlebars: facade.toJs(SettingsStore.titlebars)
    readonly property var diagnostics: facade.toJs(SettingsStore.diagnostics)

    // Pending entries only; the entry currently in flight is in _inFlight.
    readonly property int maxPendingWrites: 32
    property var writeQueue: []
    property string writeError: ""

    property Process writer: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: if (facade._inFlight && String(text).trim() === "false") facade._refusalSeen = true
        }
        onExited: (code, status) => { if (!running) facade.finishWrite(code); }
        onRunningChanged: facade.processRunningChanged()
    }

    property var _inFlight: null
    property int _serial: 0
    property int _dispatchExitCode: 0
    property bool _refusalSeen: false
    property string _stdoutBaseline: ""

    function get(section, key) { return facade.toJs(SettingsStore.get(section, key)); }
    function reload() { return SettingsStore.reload(); }
    function forScreen(section, screenName) { return facade.toJs(SettingsStore.forScreen(section, screenName)); }

    function set(section, key, value) {
        if (value === undefined) return false;
        var encoded = stringify(value);
        // CLI11 expands argv values wrapped in [...] as vector tokens on setJson; patch wraps in {...}.
        if (encoded.charAt(0) === "[") {
            var obj = ({});
            obj[key] = value;
            return patch(section, obj);
        }
        return queueWrite(["setJson", section, "", key, encoded]);
    }

    function setForScreen(section, screenName, key, value) {
        return queueWrite(["setForScreenJson", section, screenName, key, stringify(value)]);
    }

    function patch(section, values) {
        if (!values || typeof values !== "object" || Array.isArray(values)) return false;
        if (Object.keys(values).length === 0) return false;
        return queueWrite(["patch", section, "", "", stringify(values)]);
    }

    function reset(section) { return queueWrite(["reset", section, "", "", ""]); }

    function defaultsAppearance() { return facade.toJs(SettingsStore.defaults("appearance")); }
    function defaultsBar() { return facade.toJs(SettingsStore.defaults("bar")); }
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

    // Reading generation re-evaluates bindings on this function after any store change.
    function glassMode() {
        generation;
        return resolveGlassMode(glass, bar ? bar.profile : "full");
    }

    function glassBlurOn() {
        return glassMode() !== "none" && glass.blurEnabled !== false;
    }

    function stringify(value) { return JSON.stringify(value) || "null"; }

    function queueWrite(entry) {
        writeError = "";
        var pending = writeQueue.slice();
        if (entry[0] === "setJson" || entry[0] === "setForScreenJson") {
            for (var i = 0; i < pending.length; i++) {
                var q = pending[i];
                if (q[0] === entry[0] && q[1] === entry[1]
                        && q[2] === entry[2] && q[3] === entry[3]) {
                    pending.splice(i, 1);
                    break;
                }
            }
        }
        pending.push(entry);
        while (pending.length > maxPendingWrites) pending.shift();
        writeQueue = pending;
        startNextWrite();
        return true;
    }

    function writeCommand(entry) {
        var prefix = ["qs", "-c", "Lerp", "ipc", "call", "config", entry[0]];
        if (entry[0] === "setJson") return prefix.concat([entry[1], entry[3], entry[4]]);
        if (entry[0] === "setForScreenJson") return prefix.concat(entry.slice(1));
        if (entry[0] === "patch") return prefix.concat([entry[1], entry[4]]);
        if (entry[0] === "reset") return prefix.concat([entry[1]]);
        return prefix;
    }

    function startNextWrite() {
        if (writer.running || _inFlight !== null || writeQueue.length === 0) return;
        var entry = writeQueue[0];
        writeQueue = writeQueue.slice(1);
        _serial += 1;
        _inFlight = entry;
        _dispatchExitCode = writer.exitCode || 0;
        _refusalSeen = false;
        _stdoutBaseline = currentStdout();
        writer.command = writeCommand(entry);
        writer.running = true;
    }

    function currentStdout() {
        return writer.stdout ? String(writer.stdout.text || "") : "";
    }

    function processRunningChanged() {
        if (writer.running) return;
        if (_inFlight === null) {
            Qt.callLater(function () { facade.startNextWrite(); });
            return;
        }
        // Fallback when a Process stops without emitting exited; serial guards against newer runs.
        var serial = _serial;
        var text = currentStdout();
        if (text.trim() === "false" && text !== _stdoutBaseline) _refusalSeen = true;
        Qt.callLater(function () { facade.finishStopped(serial); });
    }

    function finishStopped(serial) {
        if (_inFlight === null || serial !== _serial) return;
        // Without an exited signal, reuse exitCode only if this run changed it.
        var code = writer.exitCode || 0;
        if (code === _dispatchExitCode) code = 0;
        finishWrite(code);
    }

    function finishWrite(code) {
        if (_inFlight === null) return;
        var entry = _inFlight;
        var text = currentStdout();
        var refused = _refusalSeen
            || (text.trim() === "false" && (text !== _stdoutBaseline || code === 0));
        _inFlight = null;
        _dispatchExitCode = 0;
        _refusalSeen = false;
        _stdoutBaseline = "";

        if (refused) writeError = "rejected";
        else if (code !== 0) writeError = "shell-unavailable";

        // Per-screen overlays are outside the main config watch, so reload on success.
        if (entry[0] === "setForScreenJson" && code === 0) SettingsStore.reload();
        Qt.callLater(function () { facade.startNextWrite(); });
    }
}
