.pragma library

var defaultCcControls = [
    "wifi", "nowplaying", "bluetooth", "record", "airplane",
    "keepawake", "darkmode", "nightshift", "focus", "display", "sound"
];

var _shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
var _longMonths = [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
];
var _longDays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

function _pad2(n) {
    return n < 10 ? "0" + n : String(n);
}

// Parse newline-delimited key=value output. Keys listed in multiKeys accumulate into arrays.
function parseKeyValues(text, multiKeys) {
    var out = {};
    var multi = {};
    if (Array.isArray(multiKeys)) {
        for (var m = 0; m < multiKeys.length; m++) {
            multi[multiKeys[m]] = true;
            out[multiKeys[m]] = [];
        }
    }
    var lines = String(text || "").split("\n");
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        var eq = line.indexOf("=");
        if (eq <= 0) continue;
        var key = line.slice(0, eq).trim();
        var val = line.slice(eq + 1).trim();
        if (multi[key]) out[key].push(val);
        else out[key] = val;
    }
    return out;
}

function formatTime(dt, use24h, showSeconds) {
    var d = dt instanceof Date ? dt : new Date(dt);
    var hh = d.getHours();
    var mm = _pad2(d.getMinutes());
    var sec = showSeconds ? ":" + _pad2(d.getSeconds()) : "";
    if (use24h) return _pad2(hh) + ":" + mm + sec;
    var ampm = hh >= 12 ? "pm" : "am";
    var h12 = hh % 12 === 0 ? 12 : hh % 12;
    return h12 + ":" + mm + sec + " " + ampm;
}

function formatShortDate(dt) {
    var d = dt instanceof Date ? dt : new Date(dt);
    return _shortMonths[d.getMonth()] + " " + d.getDate();
}

function formatLongDate(dt) {
    var d = dt instanceof Date ? dt : new Date(dt);
    return _longDays[d.getDay()] + ", " + d.getDate() + " " + _longMonths[d.getMonth()] + " " + d.getFullYear();
}

function formatDateTime(dt, use24h, showSeconds) {
    var d = dt instanceof Date ? dt : new Date(dt);
    return d.getDate() + " " + _shortMonths[d.getMonth()] + " " + d.getFullYear()
        + " at " + formatTime(d, use24h, showSeconds);
}

function formatRelativeTime(epochSec, use24h, todayLabel, yesterdayLabel) {
    var d = new Date(epochSec * 1000);
    var now = new Date();
    var todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    var yestStart = todayStart - 86400000;
    var dayLabel = d.getTime() >= todayStart ? todayLabel
        : (d.getTime() >= yestStart ? yesterdayLabel : formatShortDate(d));
    return dayLabel + ", " + formatTime(d, use24h, false);
}

function pickFileCommand(title, filter) {
    if (filter === "directory") {
        return ["sh", "-c",
            "if command -v zenity >/dev/null 2>&1; then zenity --file-selection --directory --title=\"$1\" 2>/dev/null || echo __CANCEL__; "
            + "elif command -v kdialog >/dev/null 2>&1; then kdialog --getexistingdirectory \"$HOME\" 2>/dev/null || echo __CANCEL__; "
            + "elif command -v yad >/dev/null 2>&1; then yad --file --directory --title=\"$1\" 2>/dev/null || echo __CANCEL__; "
            + "else echo __NOPICKER__; fi",
            "_", String(title || "Choose folder")];
    }
    var zenFilter = filter && typeof filter === "object" ? String(filter.zenity || "") : String(filter || "");
    var kdFilter = filter && typeof filter === "object" ? String(filter.kdialog || zenFilter) : zenFilter;
    var startDir = filter && typeof filter === "object" && filter.startDir ? String(filter.startDir) : "";
    return ["sh", "-c",
        "start=\"$4\"; [ -n \"$start\" ] || start=\"$HOME\"; "
        + "if command -v zenity >/dev/null 2>&1; then "
        + "  if [ -n \"$2\" ]; then zenity --file-selection --title=\"$1\" --file-filter=\"$2\" 2>/dev/null || echo __CANCEL__; "
        + "  else zenity --file-selection --title=\"$1\" 2>/dev/null || echo __CANCEL__; fi; "
        + "elif command -v kdialog >/dev/null 2>&1; then kdialog --getopenfilename \"$start\" \"$3\" 2>/dev/null || echo __CANCEL__; "
        + "else echo __NOPICKER__; fi",
        "_", String(title || "Choose file"), zenFilter, kdFilter, startDir];
}

function terminalCommand(preferredTerm, cmd) {
    return ["sh", "-c",
        "pref=\"$1\"; cmd=\"$2\"; "
        + "for t in \"$pref\" kitty foot alacritty wezterm ghostty konsole; do "
        + "  [ -n \"$t\" ] && command -v \"$t\" >/dev/null 2>&1 && exec \"$t\" -e sh -c \"$cmd; printf '\\nPress Enter to close '; read _\"; "
        + "done; exit 1",
        "_", String(preferredTerm || ""), String(cmd || "")];
}

// Parse JSON from `qs ipc` stdout, tolerating leading Qt/Quickshell log lines.
function parseIpcJson(raw) {
    var s = String(raw || "").trim();
    if (s === "") throw new Error("empty");
    try { return JSON.parse(s); } catch (e) {}
    var lines = s.split(/\r?\n/);
    for (var i = lines.length - 1; i >= 0; i--) {
        var line = lines[i].trim();
        if (line.length > 0 && (line.charAt(0) === "{" || line.charAt(0) === "[")) {
            try { return JSON.parse(line); } catch (e2) {}
        }
    }
    throw new Error("unreadable");
}
