import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import LerpFiles
import LerpSystem
import LerpSettingsBackend
import LerpCore
import LerpCore.I18n

QtObject {
    id: backend

    property var ctx: null
    readonly property string kbNavPath: Paths.config("lerp/keyboard-nav")

    property bool kbdBacklightAvailable: false
    property int kbdBrightness: 0
    property bool kbNav: true
    property string kbLayoutRaw: "us"
    property string kbOptionsRaw: ""
    property string actionError: ""
    property var _pendingReqs: ({})
    property int _pendingApplies: 0
    property bool _waitingFallbackLayout: false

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

    function updateShortcut(item, newChord, newEnabled) {
        if (!item || !item.id) return;
        var conflict = newEnabled ? backend.findConflict(newChord, item.id) : "";
        backend.shortcutConflict = conflict !== ""
            ? I18n.tr("Also assigned to") + " \"" + conflict + "\" — " + I18n.tr("the newer bind takes precedence.")
            : "";
        var list = ShortcutsBridge.setShortcut(String(item.id), String(newChord || ""), !!newEnabled);
        if (Array.isArray(list)) backend.allShortcuts = list;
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
        var list = ShortcutsBridge.addCustom(t, ch, cmd);
        if (Array.isArray(list)) backend.allShortcuts = list;
        return true;
    }

    function removeCustomShortcut(item) {
        if (!item || !item.id) return;
        backend.shortcutConflict = "";
        var list = ShortcutsBridge.removeCustom(String(item.id));
        if (Array.isArray(list)) backend.allShortcuts = list;
    }

    function restoreDefaultShortcuts() {
        backend.shortcutConflict = "";
        var list = ShortcutsBridge.restoreDefaults();
        if (Array.isArray(list)) backend.allShortcuts = list;
    }

    function _sendHypr(cmd, kind) {
        var sock = Hyprland.requestSocketPath ? String(Hyprland.requestSocketPath) : "";
        if (sock === "") {
            if (kind === "apply")
                backend.actionError = I18n.tr("Could not apply keyboard option (active compositor session required).");
            return 0;
        }
        var id = HyprlandRequest.requestAsync(sock, cmd);
        if (id > 0) {
            backend._pendingReqs[id] = kind;
            if (kind === "apply") backend._pendingApplies += 1;
        }
        return id;
    }

    function _applyFallbackLayout() {
        backend._waitingFallbackLayout = true;
        SystemdBridge.refreshLocale();
    }

    function refreshHyprOptions() {
        var layoutId = backend._sendHypr("j/getoption input:kb_layout", "kb_layout");
        if (layoutId <= 0) backend._applyFallbackLayout();
        backend._sendHypr("j/getoption input:kb_options", "kb_options");
    }

    function refreshKbdBacklight() {
        var kbd = Brightness.kbdBacklightStatus() || ({});
        backend.kbdBacklightAvailable = kbd.available === true;
        var pct = Number(kbd.percent);
        backend.kbdBrightness = isFinite(pct) ? Math.max(0, Math.min(100, Math.round(pct))) : 0;
    }

    function refreshStatus() {
        backend.refreshHyprOptions();
        kbNavFile.reload();
        backend.refreshKbdBacklight();
    }

    function loadShortcuts() {
        ShortcutsBridge.refreshList();
    }

    function loadLayoutsIfNeeded() {
        if (backend.availableLayouts.length === 0) {
            SystemInfo.refreshXkbLayouts();
        }
    }

    function setKbdBrightness(pct) {
        var clamped = Math.max(0, Math.min(100, Math.round(Number(pct) || 0)));
        backend.actionError = "";
        backend.kbdBrightness = clamped;
        Brightness.setKbdBacklight(clamped);
    }

    function setKbNav(on) {
        backend.kbNav = on;
        AtomicFile.write(backend.kbNavPath, on ? "true\n" : "false\n");
        if (GSettingsBridge.available)
            GSettingsBridge.set("org.gnome.desktop.interface", "toolkit-accessibility", on);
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
        if (joined === "" || !/^[a-zA-Z0-9_,+-]+$/.test(joined)) return;
        backend.kbLayoutRaw = joined;
        backend.actionError = "";
        if (backend.ctx && typeof backend.ctx.setInput === "function")
            backend.ctx.setInput("kbLayout", joined);
        backend._sendHypr('eval hl.config({ input = { kb_layout = "' + joined + '" } })', "apply");
    }

    function applyModifiers() {
        var opts = String(backend.kbOptionsRaw || "").split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        var kept = [];
        for (var i = 0; i < opts.length; i++) {
            var o = opts[i];
            if (o.indexOf("caps:") === 0 || o.indexOf("compose:") === 0 || o.indexOf("grp:") === 0) continue;
            kept.push(o);
        }
        if (backend.editGrpIdx >= 0 && backend.editGrpIdx < backend.grpCodes.length
                && backend.grpCodes[backend.editGrpIdx] && backend.grpCodes[backend.editGrpIdx] !== "")
            kept.push(backend.grpCodes[backend.editGrpIdx]);
        if (backend.editCapsIdx >= 0 && backend.editCapsIdx < backend.capsCodes.length
                && backend.capsCodes[backend.editCapsIdx] && backend.capsCodes[backend.editCapsIdx] !== "")
            kept.push(backend.capsCodes[backend.editCapsIdx]);
        if (backend.editComposeIdx >= 0 && backend.editComposeIdx < backend.composeCodes.length
                && backend.composeCodes[backend.editComposeIdx] && backend.composeCodes[backend.editComposeIdx] !== "")
            kept.push(backend.composeCodes[backend.editComposeIdx]);
        var joined = kept.join(",");
        if (!/^[a-zA-Z0-9_,:+-]*$/.test(joined)) return;
        backend.kbOptionsRaw = joined;
        backend.actionError = "";
        if (backend.ctx && typeof backend.ctx.setInput === "function")
            backend.ctx.setInput("kbOptions", joined);
        backend._sendHypr('eval hl.config({ input = { kb_options = "' + joined + '" } })', "apply");
    }

    Component.onCompleted: backend.refreshStatus()
    Component.onDestruction: {
        for (var id in backend._pendingReqs)
            HyprlandRequest.cancel(Number(id));
        backend._pendingReqs = ({});
        backend._pendingApplies = 0;
        backend._waitingFallbackLayout = false;
        SystemdBridge.cancelPending();
        ShortcutsBridge.cancelPending();
        SystemInfo.cancelPending();
    }

    property Connections shortcutsConn: Connections {
        target: ShortcutsBridge
        function onListReady(shortcuts) {
            backend.allShortcuts = Array.isArray(shortcuts) ? shortcuts : [];
        }
    }

    property Connections systemInfoConn: Connections {
        target: SystemInfo
        function onXkbLayoutsReady(layouts) {
            backend.availableLayouts = Array.isArray(layouts) ? layouts : [];
        }
    }

    property Connections systemdConn: Connections {
        target: SystemdBridge
        function onLocaleReady(info) {
            if (!backend._waitingFallbackLayout) return;
            backend._waitingFallbackLayout = false;
            var x11 = info && info.x11Layout ? String(info.x11Layout).trim() : "";
            if (x11 !== "")
                backend.kbLayoutRaw = x11;
        }
    }

    property Connections brightnessConn: Connections {
        target: Brightness
        function onKbdBacklightChanged() {
            backend.actionError = "";
            backend.refreshKbdBacklight();
        }
        function onKbdBacklightFailed(percent, error) {
            var detail = String(error || "").trim();
            backend.actionError = detail !== ""
                ? detail
                : I18n.tr("Could not update keyboard brightness.");
            backend.refreshKbdBacklight();
        }
    }

    property Connections hyprConn: Connections {
        target: HyprlandRequest
        function onFinished(requestId, reply, ok) {
            var kind = backend._pendingReqs[requestId];
            if (!kind) return;
            delete backend._pendingReqs[requestId];
            if (kind === "apply") {
                backend._pendingApplies = Math.max(0, backend._pendingApplies - 1);
                if (ok && reply === "ok") {
                    backend.actionError = "";
                    if (backend._pendingApplies === 0) backend.refreshHyprOptions();
                } else {
                    var msg = String(reply || "").trim();
                    backend.actionError = (msg !== "" && msg !== "ok")
                        ? msg
                        : I18n.tr("Could not apply keyboard option (active compositor session required).");
                    backend.refreshHyprOptions();
                }
                return;
            }
            if (!ok || !reply) {
                if (kind === "kb_layout") backend._applyFallbackLayout();
                return;
            }
            try {
                var obj = JSON.parse(String(reply));
                if (kind === "kb_layout") {
                    if (typeof obj.str === "string" && obj.str.trim() !== "")
                        backend.kbLayoutRaw = obj.str.trim();
                    else
                        backend._applyFallbackLayout();
                } else if (kind === "kb_options") {
                    if (typeof obj.str === "string")
                        backend.kbOptionsRaw = obj.str;
                }
            } catch (e) {
                if (kind === "kb_layout") backend._applyFallbackLayout();
            }
        }
    }

    property FileView kbNavFile: FileView {
        path: backend.kbNavPath
        printErrors: false
        onLoaded: {
            var val = String(text() || "").trim();
            backend.kbNav = val !== "false";
        }
    }
}
