pragma Singleton
// Recording AppHelpers. Lookup tables are writable fixtures; every detached
// shell command and icon request is captured for the smoke to assert.
import QtQml

QtObject {
    readonly property string logoPath: "__LERP_TEST_ROOT__/lerp-logo.svg"
    property var apps: ({})
    property var kinds: ({})
    property var shCalls: []
    property var runCalls: []
    property var iconCalls: []

    function lookup(id) {
        var key = String(id);
        return Object.prototype.hasOwnProperty.call(apps, key) ? apps[key] : null;
    }

    function iconSrc(name) {
        var key = String(name === undefined || name === null ? "" : name);
        var log = iconCalls.slice();
        log.push(key);
        iconCalls = log;
        return "icon://" + key;
    }

    function appKind(id) {
        var key = String(id);
        return Object.prototype.hasOwnProperty.call(kinds, key) ? String(kinds[key]) : "";
    }

    function keysCommand(mods, key, targetAddress) {
        var chord = "";
        if (mods !== undefined && mods !== null) {
            for (var i = 0; i < mods.length; i++) chord += (i === 0 ? "" : "+") + String(mods[i]);
        }
        return ["lerp-keys", chord, String(key), String(targetAddress)];
    }

    function sh(command) {
        var next = shCalls.slice();
        next.push(String(command));
        shCalls = next;
    }

    function run(argv) {
        var copy = [];
        for (var i = 0; i < argv.length; i++) copy.push(argv[i]);
        var next = runCalls.slice();
        next.push(copy);
        runCalls = next;
    }

    function hasControlChars(s) {
        return /[\x00-\x1f\x7f]/.test(String(s || ""));
    }

    function luaEscape(s) {
        return String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"');
    }

    function regexEscape(s) {
        return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    }

    function normalizeAddress(raw, lower) {
        var s = (raw === undefined || raw === null) ? "" : String(raw).trim();
        if (!s) return "";
        if (lower) s = s.toLowerCase();
        if (s.indexOf("0x") !== 0 && s.indexOf("0X") !== 0) s = "0x" + s;
        return /^0x[0-9a-fA-F]+$/.test(s) ? s : "";
    }
}
