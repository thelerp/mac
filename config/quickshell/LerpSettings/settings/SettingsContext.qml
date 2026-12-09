import QtQuick
import Quickshell
import Quickshell.Io
import LerpCore.Paths
import "PageHelpers.js" as Helpers

// Page host passed to every Settings page: forwards live bar/dock state,
// router navigation, shared page helpers, and schema-checked writes.
QtObject {
    id: ctx

    property var sourceBar: null
    property var sourceDock: null
    property var router: null
    property var store: null

    readonly property BarModel bar: BarModel {
        target: ctx.sourceBar
    }
    readonly property DockModel dock: DockModel {
        target: ctx.sourceDock
    }

    readonly property var settings: ctx.store
    readonly property var locked: ctx.store && ctx.store.locked ? ctx.store.locked : ({})
    readonly property var defaultCcControls: Helpers.defaultCcControls

    readonly property string configDir: ctx.store ? ctx.store.configHome + "/lerp" : ""
    property string version: "0.5.1"
    readonly property string versionPath: Paths.fromFileUrl(Qt.resolvedUrl("../VERSION"))
    property FileView versionFile: FileView {
        path: ctx.versionPath
        printErrors: false
        onLoaded: {
            var next = String(text() || "").trim();
            if (next !== "")
                ctx.version = next;
        }
    }

    property int faceVersion: 0
    readonly property string routeId: ctx.router ? ctx.router.currentId : ""

    readonly property var plugins: (ctx.sourceBar && ctx.sourceBar.pluginStates) || []
    readonly property int pluginsGeneration: ctx.store ? ctx.store.generation : 0
    readonly property var pluginThemes: (ctx.sourceBar && ctx.sourceBar.pluginThemes) || []
    readonly property string pluginTheme: {
        if (!ctx.store || !ctx.store.plugins)
            return "";
        var theme = ctx.store.plugins.theme;
        return theme === undefined || theme === null ? "" : String(theme);
    }

    readonly property var barKeys: _keyMap(ctx.store ? ctx.store.defaultsBar() : null)
    readonly property var inputKeys: _keyMap(ctx.store && typeof ctx.store.defaultsInput === "function" ? ctx.store.defaultsInput() : null)
    readonly property var powerKeys: _keyMap(ctx.store && typeof ctx.store.defaultsPower === "function" ? ctx.store.defaultsPower() : null)
    readonly property var notificationsKeys: _keyMap(ctx.store && typeof ctx.store.defaultsNotifications === "function" ? ctx.store.defaultsNotifications() : null)
    readonly property var spotlightKeys: _keyMap(ctx.store && typeof ctx.store.defaultsSpotlight === "function" ? ctx.store.defaultsSpotlight() : null)
    readonly property var systemKeys: _keyMap(ctx.store && typeof ctx.store.defaultsSystem === "function" ? ctx.store.defaultsSystem() : null)
    readonly property var dockKeys: _keyMap(ctx.store ? ctx.store.defaultsDock() : null)
    readonly property var titlebarKeys: _keyMap(ctx.store ? ctx.store.defaultsTitlebars() : null)

    property var _pickCallback: null
    property QtObject pickOwner: null
    property bool _pickHasOwner: false
    property int _pickSerial: 0
    property Connections _pickRouterConnections: Connections {
        target: ctx.router
        ignoreUnknownSignals: true
        function onCurrentIdChanged() {
            if (ctx._pickCallback !== null)
                ctx.cancelPick();
        }
        function onActiveChanged() {
            if (ctx.router && !ctx.router.active && ctx._pickCallback !== null)
                ctx.cancelPick();
        }
    }
    onPickOwnerChanged: {
        if (ctx._pickHasOwner && ctx.pickOwner === null)
            ctx.cancelPick();
    }
    Component.onDestruction: cancelPick()
    function _finishPick(serial, rawText) {
        if (serial !== _pickSerial || _pickCallback === null)
            return;
        var cb = _pickCallback;
        var hadOwner = _pickHasOwner;
        var ownerAlive = !hadOwner || pickOwner !== null;
        _pickCallback = null;
        _pickHasOwner = false;
        pickOwner = null;
        if (!ownerAlive || typeof cb !== "function")
            return;
        var raw = String(rawText || "").trim();
        if (raw === "__NOPICKER__") cb("", "nopicker");
        else if (raw === "" || raw === "__CANCEL__") cb("", "cancel");
        else cb(raw, "");
    }
    property Process _pickProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: ctx._finishPick(ctx._pickSerial, text)
        }
        onExited: {
            var serial = ctx._pickSerial;
            Qt.callLater(function () { ctx._finishPick(serial, "__CANCEL__"); });
        }
        onRunningChanged: {
            if (!running && ctx._pickCallback !== null) {
                var serial = ctx._pickSerial;
                Qt.callLater(function () { ctx._finishPick(serial, "__CANCEL__"); });
            }
        }
    }

    function asset(name) {
        return Paths.asset(name);
    }

    function parseKeyValues(text, multiKeys) {
        return Helpers.parseKeyValues(text, multiKeys);
    }

    function formatDateTime(dt, use24h, showSeconds) {
        return Helpers.formatDateTime(dt, use24h, showSeconds);
    }

    function cancelPick() {
        _pickSerial += 1;
        _pickCallback = null;
        _pickHasOwner = false;
        pickOwner = null;
        if (_pickProc.running)
            _pickProc.running = false;
    }

    function pickFile(title, filter, onPicked, owner) {
        if (_pickProc.running) return false;
        if (owner !== undefined && owner !== null) {
            _pickHasOwner = false;
            pickOwner = owner;
            if (pickOwner === null) return false;
            _pickHasOwner = true;
        } else {
            _pickHasOwner = false;
            pickOwner = null;
        }
        _pickSerial += 1;
        _pickCallback = onPicked;
        _pickProc.command = Helpers.pickFileCommand(title, filter);
        _pickProc.running = true;
        return true;
    }

    function openTerminal(cmd) {
        var term = ctx.store && ctx.store.system && ctx.store.system.terminal
            ? String(ctx.store.system.terminal)
            : (ctx.bar && ctx.bar.terminal ? String(ctx.bar.terminal) : "kitty");
        Quickshell.execDetached(Helpers.terminalCommand(term, cmd));
    }

    function _keyMap(defaults) {
        var map = {};
        if (defaults && typeof defaults === "object") {
            var keys = Object.keys(defaults);
            for (var i = 0; i < keys.length; i++)
                map[keys[i]] = true;
        }
        return map;
    }

    function _knownKey(map, key, section) {
        if (typeof key === "string" && key !== ""
                && Object.prototype.hasOwnProperty.call(map, key))
            return true;
        console.warn("[settings-context] unknown " + section + " key: " + String(key));
        return false;
    }

    function push(id, props) {
        return ctx.router ? ctx.router.push(id, props) : false;
    }

    function pop() {
        return ctx.router ? ctx.router.pop() : false;
    }

    function bumpFace() {
        faceVersion++;
    }

    function isLocked(section, key) {
        if (!ctx.locked)
            return false;
        return !!(ctx.store && typeof ctx.store.isLocked === "function" && ctx.store.isLocked(section, key));
    }

    function setBar(key, value) {
        if (ctx.store && _knownKey(ctx.barKeys, key, "bar"))
            ctx.store.set("bar", key, value);
    }

    function setInput(key, value) {
        if (ctx.store && _knownKey(ctx.inputKeys, key, "input"))
            ctx.store.set("input", key, value);
    }

    function setPower(key, value) {
        if (ctx.store && _knownKey(ctx.powerKeys, key, "power"))
            ctx.store.set("power", key, value);
    }

    function setNotifications(key, value) {
        if (ctx.store && _knownKey(ctx.notificationsKeys, key, "notifications"))
            ctx.store.set("notifications", key, value);
    }

    function setSpotlight(key, value) {
        if (ctx.store && _knownKey(ctx.spotlightKeys, key, "spotlight"))
            ctx.store.set("spotlight", key, value);
    }

    function setSystem(key, value) {
        if (ctx.store && _knownKey(ctx.systemKeys, key, "system"))
            ctx.store.set("system", key, value);
    }

    function setState(key, value) {
        if (typeof key !== "string" || key === "") return;
        if (ctx.store && typeof ctx.store.setState === "function" && ctx.store.setState(key, value))
            return;
        if (key === "appUsage" && ctx.sourceBar && typeof ctx.sourceBar.clearAppUsage === "function")
            ctx.sourceBar.clearAppUsage();
    }

    function setDock(key, value) {
        if (ctx.store && _knownKey(ctx.dockKeys, key, "dock"))
            ctx.store.set("dock", key, value);
    }

    function setDockForScreen(screenName, key, value) {
        if (ctx.store && typeof screenName === "string" && screenName !== ""
                && _knownKey(ctx.dockKeys, key, "dock"))
            ctx.store.setForScreen("dock", screenName, key, value);
    }

    function setTitlebars(key, value) {
        if (ctx.store && _knownKey(ctx.titlebarKeys, key, "titlebars"))
            ctx.store.set("titlebars", key, value);
    }

    function resetAll() {
        if (!ctx.store)
            return;
        var layout = ctx.store.widgets && Array.isArray(ctx.store.widgets.widgets)
            ? ctx.store.widgets.widgets : null;
        ctx.store.reset("appearance");
        ctx.store.reset("bar");
        ctx.store.reset("input");
        ctx.store.reset("power");
        ctx.store.reset("notifications");
        ctx.store.reset("spotlight");
        ctx.store.reset("system");
        ctx.store.reset("dock");
        ctx.store.reset("widgets");
        ctx.store.reset("tokens");
        ctx.store.reset("glass");
        ctx.store.reset("plugins");
        ctx.store.reset("titlebars");
        if (layout !== null)
            ctx.store.patch("widgets", { widgets: layout });
    }

    function setPluginEnabled(id, on) {
        if (ctx.sourceBar && typeof ctx.sourceBar.setPluginEnabled === "function")
            ctx.sourceBar.setPluginEnabled(id, on);
    }

    function setPluginTheme(id) {
        var themeId = String(id || "");
        var args = themeId === "" ? ["themeoff"] : ["theme", themeId];
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "plugins"].concat(args));
        if (ctx.sourceBar && ctx.sourceBar.pluginRefresh
                && typeof ctx.sourceBar.pluginRefresh.restart === "function")
            ctx.sourceBar.pluginRefresh.restart();
    }
}
