import QtQuick
import Quickshell.Io
import LerpCore
import LerpCore.I18n

QtObject {
    id: backend

    readonly property string inputScript: Paths.asset("input-ctl.sh")
    readonly property string shortcutsScript: Paths.asset("keyboard-shortcuts.sh")

    property bool kbdBacklightAvailable: false
    property int kbdBrightness: 0
    property bool kbNav: true
    property string kbLayoutRaw: "us"
    property string kbOptionsRaw: ""
    property string actionError: ""

    property var allShortcuts: []
    property string shortcutConflict: ""
    property var availableLayouts: []

    readonly property var capsCodes: ["", "caps:escape", "caps:ctrl_modifier", "caps:swapescape", "caps:none"]
    readonly property var capsLabels: [
        I18n.tr("Caps Lock"), I18n.tr("Escape"), I18n.tr("Control"),
        I18n.tr("Swap with Escape"), I18n.tr("No Action")
    ]
    readonly property var composeCodes: ["", "compose:ralt", "compose:rctrl", "compose:menu", "compose:rwin"]
    readonly property var composeLabels: [
        I18n.tr("None"), I18n.tr("Right Alt"), I18n.tr("Right Control"),
        I18n.tr("Menu"), I18n.tr("Right Super")
    ]
    readonly property var grpCodes: ["grp:alt_shift_toggle", "grp:ctrl_shift_toggle", "grp:caps_toggle", "grp:toggle", ""]
    readonly property var grpLabels: [
        I18n.tr("Alt + Shift"), I18n.tr("Ctrl + Shift"), I18n.tr("Caps Lock"),
        I18n.tr("Right Alt"), I18n.tr("None")
    ]
    property int editCapsIdx: 0
    property int editComposeIdx: 0
    property int editGrpIdx: 0

    readonly property var layoutNameMap: ({
        "us": "US", "gb": "British", "ara": "Arabic", "es": "Spanish",
        "fr": "French", "de": "German", "ru": "Russian", "it": "Italian",
        "pt": "Portuguese", "jp": "Japanese", "kr": "Korean", "cn": "Chinese",
        "pl": "Polish", "nl": "Dutch", "se": "Swedish", "no": "Norwegian",
        "dk": "Danish", "fi": "Finnish", "tr": "Turkish", "ua": "Ukrainian",
        "il": "Hebrew", "gr": "Greek", "br": "Brazilian", "latam": "Latin American",
        "ch": "Swiss", "ca": "Canadian", "in": "Indian"
    })

    function friendlyLayout(code) {
        var c = String(code || "").trim();
        if (c === "") return "";
        if (backend.layoutNameMap[c]) return backend.layoutNameMap[c];
        for (var i = 0; i < backend.availableLayouts.length; i++) {
            if (backend.availableLayouts[i].code === c) return backend.availableLayouts[i].name;
        }
        return c.toUpperCase();
    }

    function layoutSummaryFor(fallbackLayout) {
        var raw = backend.kbLayoutRaw;
        if ((!raw || raw === "") && fallbackLayout)
            raw = fallbackLayout;
        var parts = String(raw || "us").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        if (parts.length === 0) return "US";
        var names = [];
        for (var i = 0; i < parts.length; i++) names.push(backend.friendlyLayout(parts[i]));
        if (names.length <= 2) return names.join(", ");
        return names[0] + ", " + names[1] + " " + I18n.tr("and") + " " + (names.length - 2) + " "
               + (names.length - 2 === 1 ? I18n.tr("other") : I18n.tr("others"));
    }

    readonly property string modifierSummary: {
        var opts = String(backend.kbOptionsRaw || "").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        var desc = [];
        for (var i = 0; i < opts.length; i++) {
            var ci = backend.capsCodes.indexOf(opts[i]);
            if (ci > 0) desc.push(I18n.tr("Caps Lock") + ": " + backend.capsLabels[ci]);
            var mi = backend.composeCodes.indexOf(opts[i]);
            if (mi > 0) desc.push(I18n.tr("Compose") + ": " + backend.composeLabels[mi]);
        }
        return desc.length > 0 ? desc.join(" · ") : I18n.tr("Default Caps Lock and Compose mapping");
    }

    readonly property var availableLayoutLabels: {
        var out = [];
        for (var i = 0; i < backend.availableLayouts.length; i++) {
            var it = backend.availableLayouts[i];
            out.push(it.name + " (" + it.code + ")");
        }
        return out.length > 0 ? out : ["English (US) (us)"];
    }

    function matchesCategory(item, cat) {
        return item.category === cat || (cat === "Workspaces" && item.category === "Mission Control");
    }

    function filteredShortcutsFor(cat) {
        return backend.allShortcuts.filter(item => backend.matchesCategory(item, cat));
    }

    function categoryCount(cat) {
        var n = 0;
        for (var i = 0; i < backend.allShortcuts.length; i++) {
            if (backend.matchesCategory(backend.allShortcuts[i], cat)) n++;
        }
        return n;
    }

    function findConflict(chord, ignoreId) {
        var target = String(chord || "").trim().toLowerCase();
        if (target === "") return "";
        for (var i = 0; i < backend.allShortcuts.length; i++) {
            var it = backend.allShortcuts[i];
            if (it.id === ignoreId || !it.enabled) continue;
            if (String(it.chord || "").trim().toLowerCase() === target) return it.title || it.action || it.id;
        }
        return "";
    }

    function runShortcutAction(args) {
        if (shortcutsActionProc.running) return;
        shortcutsActionProc.command = ["sh", backend.shortcutsScript].concat(args);
        shortcutsActionProc.running = true;
    }

    function updateShortcut(item, newChord, newEnabled) {
        if (!item || !item.id) return;
        var conflict = newEnabled ? backend.findConflict(newChord, item.id) : "";
        backend.shortcutConflict = conflict !== ""
            ? I18n.tr("Also assigned to") + " \"" + conflict + "\" — " + I18n.tr("the newer bind takes precedence.")
            : "";
        backend.runShortcutAction(["set", String(item.id), String(newChord || ""), newEnabled ? "true" : "false"]);
    }

    function addCustomShortcut(title, chord, command) {
        var t = String(title || "").trim();
        var cmd = String(command || "").trim();
        var ch = String(chord || "").trim();
        if (t === "" || cmd === "") return false;
        var conflict = backend.findConflict(ch, "");
        backend.shortcutConflict = conflict !== ""
            ? I18n.tr("Also assigned to") + " \"" + conflict + "\"."
            : "";
        backend.runShortcutAction(["add", t, ch, cmd]);
        return true;
    }

    function removeCustomShortcut(item) {
        if (!item || !item.id) return;
        backend.shortcutConflict = "";
        backend.runShortcutAction(["remove", String(item.id)]);
    }

    function restoreDefaultShortcuts() {
        backend.shortcutConflict = "";
        backend.runShortcutAction(["restore"]);
    }

    function refreshStatus() {
        if (!statusProc.running) statusProc.running = true;
    }

    function loadShortcuts() {
        if (!shortcutsProc.running) shortcutsProc.running = true;
    }

    function loadLayoutsIfNeeded() {
        if (backend.availableLayouts.length === 0 && !layoutsProc.running) layoutsProc.running = true;
    }

    function setKbdBrightness(pct) {
        backend.kbdBrightness = pct;
        kbdBrightProc.command = ["sh", backend.inputScript, "kbd-backlight", String(pct)];
        kbdBrightProc.running = true;
    }

    function setKbNav(on) {
        backend.kbNav = on;
        kbNavProc.command = ["sh", backend.inputScript, "set-kbnav", on ? "true" : "false"];
        kbNavProc.running = true;
    }

    function syncModifierIndices() {
        var opts = String(backend.kbOptionsRaw || "").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        var ci = 0, mi = 0, gi = 4;
        for (var i = 0; i < opts.length; i++) {
            var c = backend.capsCodes.indexOf(opts[i]);
            if (c > 0) ci = c;
            var m = backend.composeCodes.indexOf(opts[i]);
            if (m > 0) mi = m;
            var g = backend.grpCodes.indexOf(opts[i]);
            if (g >= 0 && backend.grpCodes[g] !== "") gi = g;
        }
        backend.editCapsIdx = ci;
        backend.editComposeIdx = mi;
        backend.editGrpIdx = gi;
    }

    function resetModifierDefaults() {
        backend.editCapsIdx = 0;
        backend.editComposeIdx = 0;
        backend.editGrpIdx = 0;
    }

    function applyInputSources(layouts) {
        var joined = (layouts || []).join(",");
        if (joined === "") return;
        backend.kbLayoutRaw = joined;
        backend.actionError = "";
        applyProc.command = ["sh", backend.inputScript, "set-layout", joined];
        applyProc.running = true;
    }

    function applyModifiers() {
        var opts = String(backend.kbOptionsRaw || "").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        var kept = [];
        for (var i = 0; i < opts.length; i++) {
            var o = opts[i];
            if (o.indexOf("caps:") === 0 || o.indexOf("compose:") === 0 || o.indexOf("grp:") === 0) continue;
            kept.push(o);
        }
        if (backend.grpCodes[backend.editGrpIdx] !== "") kept.push(backend.grpCodes[backend.editGrpIdx]);
        if (backend.capsCodes[backend.editCapsIdx] !== "") kept.push(backend.capsCodes[backend.editCapsIdx]);
        if (backend.composeCodes[backend.editComposeIdx] !== "") kept.push(backend.composeCodes[backend.editComposeIdx]);
        var joined = kept.join(",");
        backend.kbOptionsRaw = joined;
        backend.actionError = "";
        applyProc.command = ["sh", backend.inputScript, "set-options", joined];
        applyProc.running = true;
    }

    Component.onCompleted: backend.refreshStatus()

    property Process statusProc: Process {
        command: ["sh", backend.inputScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(String(text || "{}"));
                    if (d.kbdBacklight) {
                        backend.kbdBacklightAvailable = d.kbdBacklight.available === true;
                        backend.kbdBrightness = Number(d.kbdBacklight.percent) || 0;
                    }
                    if (d.kbLayout) backend.kbLayoutRaw = String(d.kbLayout);
                    if (d.kbOptions !== undefined) backend.kbOptionsRaw = String(d.kbOptions);
                    if (d.kbNav !== undefined) backend.kbNav = d.kbNav === true;
                } catch (e) {}
            }
        }
    }

    property Process shortcutsProc: Process {
        command: ["sh", backend.shortcutsScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(String(text || "[]"));
                    if (Array.isArray(list)) backend.allShortcuts = list;
                } catch (e) { backend.allShortcuts = []; }
            }
        }
    }

    property Process shortcutsActionProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(String(text || "[]"));
                    if (Array.isArray(list)) backend.allShortcuts = list;
                } catch (e) {}
            }
        }
    }

    property Process layoutsProc: Process {
        command: ["sh", backend.inputScript, "layouts-list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(String(text || "[]"));
                    if (Array.isArray(list)) backend.availableLayouts = list;
                } catch (e) { backend.availableLayouts = []; }
            }
        }
    }

    property Process kbdBrightProc: Process { command: [] }
    property Process kbNavProc: Process { command: [] }

    property Process applyProc: Process {
        command: []
        stderr: StdioCollector {
            onStreamFinished: {
                var msg = String(text || "").trim();
                if (msg !== "") backend.actionError = msg;
            }
        }
        onExited: (code, status) => {
            if (code === 0) {
                backend.actionError = "";
                backend.refreshStatus();
            } else if (backend.actionError === "") {
                backend.actionError = I18n.tr("Could not apply keyboard option (active compositor session required).");
            }
        }
    }
}
