import QtQuick
import "../services"

// Execute the real SettingsIpc adapter against a fake Settings facade and a
// recording Dock. No shell process, no IPC socket and no settings file.
Item {
    id: host
    visible: false
    property var adapter: null
    property var bareAdapter: null
    property var dockCalls: []

    QtObject {
        id: dockDouble
        property string appearanceMode: "light"
        function openPrefs(id) { host.dockCalls.push(["openPrefs", id]); }
        function togglePrefs() { host.dockCalls.push(["togglePrefs"]); }
        function setAppearance(mode) { host.dockCalls.push(["setAppearance", mode]); }
    }

    function check(ok, message) { if (!ok) throw new Error(message); }
    function eq(actual, expected, message) {
        if (actual !== expected)
            throw new Error(message + ": got " + actual + " (" + typeof actual + "), expected " + expected);
    }
    function handler(target) {
        for (var i = 0; i < adapter.children.length; i++)
            if (adapter.children[i].target === target) return adapter.children[i];
        throw new Error("missing IPC target: " + target);
    }
    function lastCall(kind) {
        for (var i = Settings.calls.length - 1; i >= 0; i--)
            if (Settings.calls[i][0] === kind) return Settings.calls[i];
        return [];
    }
    function json(value) { return JSON.stringify(value); }

    Component.onCompleted: {
        var expectedOrder = ["appearance", "bar", "dock", "glass", "widgets", "tokens", "plugins", "titlebars",
            "input", "power", "notifications", "spotlight", "system"];
        var component = Qt.createComponent("../services/SettingsIpc.qml");
        check(component.status === Component.Ready, component.errorString());
        adapter = component.createObject(host, { dock: dockDouble });
        check(adapter !== null, "SettingsIpc failed to instantiate");

        var cfg = handler("config");
        var settingsIpc = handler("settings");
        var appearanceIpc = handler("appearance");

        // ── roster, sections() and schema() ──────────────────────────────
        eq(cfg.sections(), expectedOrder.join(","), "config.sections order");
        var schema = JSON.parse(cfg.schema());
        eq(json(Object.keys(schema)), json(expectedOrder), "schema section order");
        for (var i = 0; i < expectedOrder.length; i++) {
            var sec = expectedOrder[i];
            eq(json(schema[sec]), json(Object.keys(Settings.defaults(sec)).sort()),
                "schema keys for " + sec);
            check(Array.isArray(schema[sec]), "schema." + sec + " is not a key list");
        }

        // ── reads: string / JSON / whole-section fallbacks ───────────────
        eq(cfg.get("bar", "showSeconds"), "true", "get boolean");
        eq(cfg.get("bar", "barHeight"), "28", "get number");
        eq(cfg.get("bar", "nullable"), "null", "get null");
        eq(cfg.get("bar", "absent"), "", "get missing key");
        eq(cfg.get("bogus", "x"), "", "get unknown section");
        eq(typeof cfg.get("bar", "profile"), "string", "get return type");

        eq(cfg.getJson("bar", "showSeconds"), "true", "getJson boolean");
        eq(cfg.getJson("bar", "nested"), '{"a":1}', "getJson object");
        eq(cfg.getJson("bar", "absent"), "null", "getJson missing key");
        eq(cfg.getJson("bogus", "x"), "null", "getJson unknown section");

        eq(cfg.getSection("appearance"), json(Settings.live.appearance), "getSection live value");
        eq(cfg.getSection("bogus"), "{}", "getSection unknown section");
        eq(cfg.getSection("__proto__"), "{}", "getSection prototype name");
        eq(cfg.getSection("constructor"), "{}", "getSection constructor");
        eq(cfg.getSection("toString"), "{}", "getSection toString");
        eq(cfg.getSection("hasOwnProperty"), "{}", "getSection hasOwnProperty");

        eq(cfg.list("bar"), json(Settings.defaults("bar")), "list embedded defaults");
        eq(cfg.list("bogus"), "{}", "list unknown section");
        eq(cfg.list("__proto__"), "{}", "list prototype name");
        eq(typeof cfg.list("dock"), "string", "list return type");

        // ── JSON writes ──────────────────────────────────────────────────
        var before = Settings.calls.length;
        eq(cfg.setJson("bar", "barHeight", "32"), true, "setJson accepted write");
        eq(lastCall("set")[3], 32, "setJson parsed value");
        eq(typeof lastCall("set")[3], "number", "setJson parsed value type");
        eq(cfg.setJson("bar", "showSeconds", "false"), true, "setJson boolean write");
        eq(lastCall("set")[3], false, "setJson boolean value");
        eq(cfg.setJson("bar", "profile", '"dark"'), true, "setJson string write");
        eq(lastCall("set")[3], "dark", "setJson string value");

        before = Settings.calls.length;
        eq(cfg.setJson("bar", "profile", "{not json"), false, "setJson malformed JSON");
        eq(Settings.calls.length, before, "setJson reached the store after malformed JSON");
        eq(typeof cfg.setJson("bar", "profile", "{not json"), "boolean",
            "setJson malformed return type");
        eq(cfg.setJson("bogus", "x", "1"), false, "setJson unknown section");
        Settings.setResult = false;
        eq(cfg.setJson("bar", "profile", '"lite"'), false, "setJson facade rejection");
        Settings.setResult = true;

        before = Settings.calls.length;
        eq(cfg.setForScreenJson("dock", "DP-1", "iconSize", "64"), true,
            "setForScreenJson accepted write");
        eq(json(Settings.calls[Settings.calls.length - 1]),
            json(["setForScreen", "dock", "DP-1", "iconSize", 64]),
            "setForScreenJson delegation");
        before = Settings.calls.length;
        eq(cfg.setForScreenJson("dock", "DP-1", "iconSize", "nope"), false,
            "setForScreenJson malformed JSON");
        eq(Settings.calls.length, before, "setForScreenJson reached the store after malformed JSON");
        eq(cfg.setForScreenJson("bogus", "DP-1", "x", "1"), false,
            "setForScreenJson unknown section");
        Settings.setForScreenResult = false;
        eq(cfg.setForScreenJson("dock", "DP-1", "iconSize", "60"), false,
            "setForScreenJson facade rejection");
        Settings.setForScreenResult = true;

        // patch: only a JSON object reaches the facade.
        before = Settings.calls.length;
        eq(cfg.patch("dock", '{"iconSize":64}'), true, "patch accepted object");
        eq(json(Settings.calls[Settings.calls.length - 1]),
            json(["patch", "dock", { iconSize: 64 }]), "patch delegation");
        before = Settings.calls.length;
        for (var payload of ["null", "[]", "42", '"text"', "true", "{bad"]) {
            eq(cfg.patch("dock", payload), false, "patch rejected " + payload);
            eq(Settings.calls.length, before, "patch forwarded " + payload);
        }
        eq(cfg.patch("dock", "{}"), false, "patch empty object reaches store rejection");
        eq(json(Settings.calls[Settings.calls.length - 1]),
            json(["patch", "dock", {}]), "patch empty object delegation");
        eq(cfg.patch("bogus", '{"x":1}'), false, "patch unknown section");
        Settings.patchResult = false;
        eq(cfg.patch("dock", '{"iconSize":64}'), false, "patch facade rejection");
        Settings.patchResult = true;

        // ── set() coercion by the current value's type ──────────────────
        Settings.seed("bar", "showSeconds", true);
        for (var pair of [["true", true], ["1", true], ["false", false],
                          ["0", false], ["yes", false], ["" , false]]) {
            eq(cfg.set("bar", "showSeconds", pair[0]), true, "set boolean accepted " + pair[0]);
            eq(lastCall("set")[3], pair[1], "set boolean coerced " + pair[0]);
            eq(typeof lastCall("set")[3], "boolean", "set boolean type " + pair[0]);
        }
        Settings.seed("bar", "barHeight", 28);
        eq(cfg.set("bar", "barHeight", "30"), true, "set number accepted");
        eq(lastCall("set")[3], 30, "set integer coercion");
        eq(cfg.set("bar", "barHeight", "-2.5"), true, "set decimal accepted");
        eq(lastCall("set")[3], -2.5, "set decimal coercion");
        eq(cfg.set("bar", "barHeight", ""), true, "set empty number accepted");
        eq(lastCall("set")[3], 0, "set empty number coercion");
        eq(cfg.set("bar", "barHeight", "abc"), true, "set invalid number accepted");
        eq(typeof lastCall("set")[3], "number", "set invalid number type");
        check(isNaN(lastCall("set")[3]), "set invalid number was not NaN");
        Settings.seed("bar", "profile", "full");
        eq(cfg.set("bar", "profile", "lite"), true, "set string accepted");
        eq(lastCall("set")[3], "lite", "set string passes through");
        eq(cfg.set("bar", "absentKey", "5"), true, "set missing key accepted");
        eq(lastCall("set")[3], "5", "set missing key stays a string");
        eq(typeof lastCall("set")[3], "string", "set missing key type");
        Settings.setResult = false;
        eq(cfg.set("bar", "profile", "full"), false, "set facade rejection");
        eq(typeof cfg.set("bar", "profile", "full"), "boolean", "set rejection type");
        Settings.setResult = true;
        eq(cfg.set("bogus", "x", "1"), false, "set unknown section");

        // ── reset() and flush() ──────────────────────────────────────────
        eq(cfg.reset("bar"), true, "reset accepted");
        eq(json(lastCall("reset")), json(["reset", "bar"]), "reset delegation");
        Settings.resetResult = false;
        eq(cfg.reset("bar"), false, "reset facade rejection");
        Settings.resetResult = true;
        eq(cfg.reset("bogus"), false, "reset unknown section");
        var flushes = Settings.flushCount;
        eq(cfg.flush(), undefined, "flush return value");
        eq(Settings.flushCount, flushes + 1, "flush delegation");

        eq(appearanceIpc.get(), "light", "appearance.get initial mode");
        settingsIpc.open();
        settingsIpc.toggle();
        settingsIpc.pane("dock");
        settingsIpc.pane("");
        eq(json(dockCalls), json([
            ["openPrefs", "general"], ["togglePrefs"], ["openPrefs", "dock"], ["openPrefs", ""]
        ]), "settings target delegation");
        appearanceIpc.set("dark");
        appearanceIpc.set("not-a-mode");
        eq(json(AppearanceService.calls), json([
            ["setAppearance", "dark"], ["setAppearance", "not-a-mode"]
        ]), "appearance.set delegates directly to AppearanceService");
        AppearanceService.appearanceMode = "auto";
        eq(appearanceIpc.get(), "auto", "appearance.get follows AppearanceService");

        bareAdapter = component.createObject(host);
        check(bareAdapter !== null, "SettingsIpc without a Dock failed to instantiate");
        eq(bareAdapter.dock, null, "dock must default to null");
        var bareCfg = null, bareSettings = null, bareAppearance = null;
        for (var j = 0; j < bareAdapter.children.length; j++) {
            var child = bareAdapter.children[j];
            if (child.target === "config") bareCfg = child;
            if (child.target === "settings") bareSettings = child;
            if (child.target === "appearance") bareAppearance = child;
        }
        check(bareCfg && bareSettings && bareAppearance, "bare adapter targets missing");
        before = dockCalls.length;
        var beforeAppearance = AppearanceService.calls.length;
        bareSettings.open();
        bareSettings.toggle();
        bareSettings.pane("dock");
        bareSettings.pane("");
        bareAppearance.set("dark");
        bareAppearance.set("not-a-mode");
        eq(dockCalls.length, before, "null Dock received a window action");
        eq(json(Surfaces.calls), json([
            ["openSettings", "general"], ["toggleSettings"], ["openSettings", "dock"], ["openSettings", ""]
        ]), "null Dock settings actions fall back to Surfaces");
        eq(json(AppearanceService.calls.slice(beforeAppearance)), json([
            ["setAppearance", "dark"], ["setAppearance", "not-a-mode"]
        ]), "appearance.set still reaches AppearanceService without a Dock");
        eq(bareAppearance.get(), "auto", "appearance.get works without a Dock");
        eq(bareCfg.sections(), expectedOrder.join(","), "config still works without a Dock");

        console.log("settings-ipc: ok");
        Qt.quit();
    }
}
