// Offscreen behaviour smoke for services/AppHelpers.qml.
//
// Run by backend-app-helpers.test.sh with a temporary import path:
//   Quickshell       recording execDetached/iconPath, literal screen list
//   Quickshell.Io    in-memory DesktopEntries with optional heuristic
//   LerpAppHelpers   copied real AppHelpers.qml as a singleton
//
// Assertions are on observable argv, returned entries/URLs and the exact
// key-chord script. No shell process, icon theme, desktop file or surface is
// involved.
import QtQuick
import Quickshell
import Quickshell.Io
import LerpAppHelpers 1.0

Item {
    id: host
    visible: false

    property var failures: []
    property int checks: 0

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function show(value) {
        try { return JSON.stringify(value); }
        catch (e) { return String(value); }
    }

    function eq(actual, expected, message) {
        checks++;
        if (actual !== expected)
            failures.push(message + " | expected " + show(expected) + " | got " + show(actual));
    }

    function jeq(actual, expected, message) {
        eq(JSON.stringify(actual), JSON.stringify(expected), message);
    }

    function surface() {
        check(typeof AppHelpers.logoPath === "string", "logoPath is not a string");
        var fns = ["sh", "toolCommand", "runTool", "lookup", "iconSrc", "appKind", "keysCommand"];
        for (var i = 0; i < fns.length; i++)
            check(typeof AppHelpers[fns[i]] === "function", fns[i] + " is missing");
        check(AppHelpers.host === undefined, "AppHelpers exposes a host property");
    }

    function shellHelpers() {
        Quickshell.reset();
        eq(AppHelpers.sh("echo a b"), undefined, "sh must return undefined");
        jeq(Quickshell.calls[0], ["sh", "-c", "echo a b"], "sh argv changed");
        check(Quickshell.calls.length === 1, "sh ran more than one command");

        AppHelpers.sh("");
        jeq(Quickshell.calls[1], ["sh", "-c", ""], "sh with an empty command changed");

        var cmd = AppHelpers.toolCommand("lerp-test", ["--flag", "a b"]);
        eq(cmd[0], "sh", "toolCommand argv[0]");
        eq(cmd[1], "-c", "toolCommand argv[1]");
        eq(cmd[3], "sh", "toolCommand $0");
        eq(cmd[4], "lerp-test", "toolCommand tool name");
        eq(cmd[5], AppHelpers.repoBin, "toolCommand repoBin");
        eq(cmd[6], "/tmp/lerp-test-home/.local/bin/lerp-test", "toolCommand Paths.bin");
        jeq(cmd.slice(7), ["--flag", "a b"], "toolCommand forwarded args");

        eq(AppHelpers.runTool("lerp-test", ["x"]), undefined, "runTool must return undefined");
        jeq(Quickshell.calls[2], AppHelpers.toolCommand("lerp-test", ["x"]), "runTool argv");
        check(Quickshell.calls.length === 3, "sh/runTool appended or dropped a call");
    }

    function makeEntry(id, icon) {
        return {
            id: id,
            name: id + " Name",
            icon: icon || id,
            categories: ["Utility"],
            genericName: "Generic " + id
        };
    }

    function lookupHelpers() {
        var firefox = makeEntry("firefox", "firefox-icon");
        var app = makeEntry("org.example.App");
        var heuristic = makeEntry("org.example.Heuristic");
        var entries = {};
        entries["firefox"] = firefox;
        entries["org.example.App"] = app;
        entries["heuristic:org.example"] = heuristic;
        DesktopEntries.reset();
        DesktopEntries.entries = entries;

        eq(AppHelpers.lookup(""), null, "falsy empty id must return null");
        eq(AppHelpers.lookup(null), null, "null id must return null");
        eq(AppHelpers.lookup(undefined), null, "undefined id must return null");
        eq(AppHelpers.lookup(0), null, "zero id must return null");

        eq(AppHelpers.lookup("firefox"), firefox, "by-id hit must return the entry unchanged");
        eq(firefox.name, "firefox Name", "lookup normalised the entry name");
        eq(firefox.icon, "firefox-icon", "lookup normalised the entry icon");

        DesktopEntries.heuristicLookup = function (id) {
            DesktopEntries.heuristicCalls = DesktopEntries.heuristicCalls.concat([id]);
            return DesktopEntries.entries["heuristic:" + id];
        };
        eq(AppHelpers.lookup("org.example"), heuristic,
           "a by-id miss must fall back to heuristicLookup");
        jeq(DesktopEntries.heuristicCalls, ["org.example"],
            "heuristicLookup did not receive the raw id");

        DesktopEntries.heuristicLookup = null;
        var miss = AppHelpers.lookup("missing");
        check(!miss, "an unknown id must be falsy");
        DesktopEntries.byIdCalls = [];
        var raw = AppHelpers.lookup(" FIREFOX ");
        check(!raw, "lookup must not trim or lowercase the id");
        jeq(DesktopEntries.byIdCalls, [" FIREFOX "], "byId did not receive the raw id");
    }

    function iconHelpers() {
        Quickshell.iconMap = ({
            "application-x-executable": "/icons/application-x-executable.svg",
            "firefox": "/icons/firefox.svg",
            "file:///x": "/icons/theme-file-x.svg"
        });
        Quickshell.iconCalls = [];

        eq(AppHelpers.iconSrc(""), "/icons/application-x-executable.svg",
           "empty icon name must use the executable fallback");
        jeq(Quickshell.iconCalls,
            [["application-x-executable", true]],
            "the fallback icon must be looked up with check=true");

        Quickshell.iconCalls = [];
        eq(AppHelpers.iconSrc("firefox"), "/icons/firefox.svg", "theme icon name changed");
        jeq(Quickshell.iconCalls,
            [["firefox", true]],
            "theme icon lookup order or check flag changed");

        Quickshell.iconCalls = [];
        eq(AppHelpers.iconSrc("/tmp/a b#c?.png"),
           "file:///tmp/a%20b%23c%3F.png", "absolute path file URL encoding changed");
        jeq(Quickshell.iconCalls,
            [],
            "an absolute icon path must not be sent to iconPath");

        // QML's encodeURI percent-encodes the percent sign, so HEAD returns
        // %2520. Pin that observed behaviour rather than the spec's claim that
        // an existing %xx escape is left alone.
        eq(AppHelpers.iconSrc("/tmp/already%20encoded.png"),
           "file:///tmp/already%2520encoded.png", "percent handling changed");
        eq(AppHelpers.iconSrc("/tmp/café.png"), "file:///tmp/caf%C3%A9.png",
           "a non-ASCII path was not percent-encoded");
        eq(AppHelpers.iconSrc("/tmp/a&b=c+d,e;f:g@h$i!j~k*l'm(n)o.png"),
           "file:///tmp/a&b=c+d,e;f:g@h$i!j~k*l'm(n)o.png",
           "URI-safe punctuation was encoded");

        eq(AppHelpers.iconSrc("file:///x"), "file:///x",
           "file:// URLs must pass through unchanged");
        eq(AppHelpers.iconSrc("~/x"), "/icons/application-x-executable.svg",
           "~/ must not take the absolute-file branch and must fall back");

        Quickshell.iconMap = ({ "application-x-executable": "" });
        eq(AppHelpers.iconSrc(""), "", "an empty executable fallback must be returned as-is");
        eq(AppHelpers.iconSrc("missing"), "", "an unresolved name must use an empty fallback");
        Quickshell.iconMap = ({
            "application-x-executable": "/icons/application-x-executable.svg"
        });
    }

    function logoHelper() {
        var p = AppHelpers.logoPath;
        check(p.charAt(0) === "/", "logoPath is not a local absolute path: " + p);
        check(p.indexOf("file://") !== 0, "logoPath kept a file:// prefix: " + p);
        check(p.slice(-"assets/lerp-logo.svg".length) === "assets/lerp-logo.svg",
              "logoPath does not end with the packaged asset: " + p);
        check(p.indexOf("lerp app café") >= 0,
              "logoPath did not decode the percent-encoded module path: " + p);
        check(p.indexOf("%20") < 0 && p.indexOf("%C3%A9") < 0,
              "logoPath kept percent escapes: " + p);
    }

    function appKindHelpers() {
        var groups = [
            ["terminal", ["kitty", "alacritty", "foot", "wezterm", "ghostty", "konsole",
                          "terminal", "xterm", "urxvt", "terminator", "tilix", "ptyxis"]],
            ["browser", ["firefox", "chromium", "chrome", "brave", "zen-browser",
                         "zen_browser", "vivaldi", "librewolf", "floorp", "waterfox",
                         "opera", "epiphany", "falkon", "helium", "thorium",
                         "microsoft-edge", "qutebrowser"]],
            ["files", ["nautilus", "dolphin", "thunar", "nemo", "pcmanfm", "caja",
                       "krusader"]],
            ["editor", ["code", "codium", "cursor", "dev.zed", "kate", "gedit",
                        "sublime", "geany", "neovide", "emacs", "jetbrains", "pycharm",
                        "intellij", "clion", "webstorm"]]
        ];
        for (var g = 0; g < groups.length; g++) {
            var kind = groups[g][0];
            var tokens = groups[g][1];
            for (var i = 0; i < tokens.length; i++) {
                eq(AppHelpers.appKind(tokens[i]), kind,
                   "appKind token " + tokens[i] + " was not " + kind);
                eq(AppHelpers.appKind(tokens[i].toUpperCase()), kind,
                   "appKind is not case-insensitive for " + tokens[i]);
            }
        }
        eq(AppHelpers.appKind("zen"), "browser", "the exact zen id is not a browser");
        eq(AppHelpers.appKind("zen-browser"), "browser", "zen-browser is not a browser");
        eq(AppHelpers.appKind("zen_browser"), "browser", "zen_browser is not a browser");
        eq(AppHelpers.appKind("zenity"), "", "zenity was misclassified as a browser");
        eq(AppHelpers.appKind("vscode"), "editor", "vscode is not an editor");
        eq(AppHelpers.appKind("org.gnome.Terminal"), "terminal",
           "org.gnome.Terminal is not a terminal");
        eq(AppHelpers.appKind("kittyfirefox"), "terminal",
           "terminal must win over browser in one id");
        eq(AppHelpers.appKind("firefoxnautilus"), "browser",
           "browser must win over files in one id");
        eq(AppHelpers.appKind("dolphincode"), "files",
           "files must win over editor in one id");
        eq(AppHelpers.appKind("kittycode"), "terminal",
           "terminal must win over editor in one id");
        eq(AppHelpers.appKind(""), "", "an empty id must be unknown");
        eq(AppHelpers.appKind("gimp"), "", "an unknown id must be unknown");

        // HEAD guards falsy ids before toLowerCase(); a rewrite that drops the
        // guard throws here instead of returning "".
        eq(appKindSafe(null), "", "null id must be unknown, not throw");
        eq(appKindSafe(undefined), "", "undefined id must be unknown, not throw");
        eq(appKindSafe(0), "", "zero id must be unknown, not throw");
        eq(appKindSafe(false), "", "false id must be unknown, not throw");
    }

    function appKindSafe(id) {
        try { return AppHelpers.appKind(id); }
        catch (e) { return "THREW: " + e; }
    }

    function keysHelpers() {
        var base = AppHelpers.keysCommand(["ctrl"], "v", "");
        eq(base[0], "sh", "keysCommand argv[0]");
        eq(base[1], "-c", "keysCommand argv[1]");
        eq(base[3], "sh", "keysCommand $0");
        eq(base[4], "", "active-window addr must be empty");
        eq(base[5], "ctrl+v", "ydotool key arg");
        eq(base[6], 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })', "targeted send_shortcut arg");
        eq(base[7], 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })', "active send_shortcut arg");
        jeq(base.slice(8), ["-M", "ctrl", "-k", "v", "-m", "ctrl"], "wtype args");
        check(base[2].indexOf("hl.dsp.focus(") >= 0, "focuswindow was not migrated to hl.dsp.focus");
        check(base[2].indexOf("command -v wtype") < base[2].indexOf("command -v ydotool")
              && base[2].indexOf("command -v ydotool") < base[2].indexOf('hyprctl dispatch "$sarg"'),
              "the wtype -> ydotool -> hyprctl dispatch branch order changed");
        check(base[2].indexOf("|| true") >= 0, "the final || true is missing");

        var target = AppHelpers.keysCommand(["ctrl", "shift"], "v", "0xabc");
        eq(target[4], "0xabc", "targeted addr arg");
        eq(target[5], "ctrl+shift+v", "targeted ydotool arg");
        eq(target[6], 'hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "v", window = "address:0xabc" })', "targeted send_shortcut arg");
        eq(target[7], 'hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "v" })', "fallback active send_shortcut arg");
        jeq(target.slice(8), ["-M", "ctrl", "-M", "shift", "-k", "v", "-m", "shift", "-m", "ctrl"],
            "targeted wtype args");

        var mapped = AppHelpers.keysCommand(
            ["control", "super", "win", "cmd", "meta", "SHIFT"], "comma", "0x1");
        jeq(mapped.slice(8),
            ["-M", "ctrl", "-M", "logo", "-M", "logo", "-M", "logo", "-M", "meta", "-M", "shift",
             "-k", "comma",
             "-m", "shift", "-m", "meta", "-m", "logo", "-m", "logo", "-m", "logo", "-m", "ctrl"],
            "the wtype modifier mapping/order or reverse release order changed");
        eq(mapped[5], "control+super+win+cmd+meta+SHIFT+comma",
           "ydotool must receive the original modifier spelling and case");
        eq(mapped[6], 'hl.dsp.send_shortcut({ mods = "CONTROL SUPER WIN CMD META SHIFT", key = "comma", window = "address:0x1" })',
           "the targeted Hyprland modifier spelling changed");
        eq(mapped[7], 'hl.dsp.send_shortcut({ mods = "CONTROL SUPER WIN CMD META SHIFT", key = "comma" })',
           "the active-window fallback modifier spelling changed");

        var empty = AppHelpers.keysCommand([], "v", "");
        eq(empty[4], "", "empty-modifier addr");
        eq(empty[5], "v", "empty-modifier ydotool key");
        eq(empty[6], 'hl.dsp.send_shortcut({ mods = "", key = "v" })', "empty-modifier send_shortcut");
        jeq(empty.slice(8), ["-k", "v"], "empty-modifier wtype args");

        var duplicates = AppHelpers.keysCommand(["ctrl", "ctrl"], "v", "");
        jeq(duplicates.slice(8), ["-M", "ctrl", "-M", "ctrl", "-k", "v", "-m", "ctrl", "-m", "ctrl"],
            "duplicate modifiers were not preserved");
        eq(duplicates[5], "ctrl+ctrl+v", "duplicate ydotool modifiers were not preserved");
        eq(duplicates[6], 'hl.dsp.send_shortcut({ mods = "CTRL CTRL", key = "v" })', "duplicate Hyprland modifiers were not preserved");

        var altMap = AppHelpers.keysCommand(["alt"], "v", "");
        jeq(altMap.slice(8), ["-M", "alt", "-k", "v", "-m", "alt"], "alt must map to wtype alt");
        eq(altMap[5], "alt+v", "alt must map to ydotool alt");
        eq(altMap[6], 'hl.dsp.send_shortcut({ mods = "ALT", key = "v" })', "alt must map to Hyprland ALT");

        var unknownMap = AppHelpers.keysCommand(["MeTa"], "x", "");
        jeq(unknownMap.slice(8), ["-M", "meta", "-k", "x", "-m", "meta"],
            "an unknown modifier must be lowercased for wtype");
        eq(unknownMap[5], "MeTa+x", "an unknown modifier must keep its original case for ydotool");
        eq(unknownMap[6], 'hl.dsp.send_shortcut({ mods = "META", key = "x" })',
           "an unknown modifier must be uppercased for Hyprland");

        var tokens = ["comma", "equal", "minus", "period"];
        for (var i = 0; i < tokens.length; i++) {
            var s = AppHelpers.keysCommand(["ctrl"], tokens[i], "");
            jeq(s.slice(8), ["-M", "ctrl", "-k", tokens[i], "-m", "ctrl"],
                "key token " + tokens[i] + " was normalised for wtype");
            eq(s[5], "ctrl+" + tokens[i], "key token " + tokens[i] + " was normalised for ydotool");
            eq(s[6], 'hl.dsp.send_shortcut({ mods = "CTRL", key = "' + tokens[i] + '" })',
               "key token " + tokens[i] + " was normalised for Hyprland");
        }

        var undefinedTarget = AppHelpers.keysCommand(["ctrl"], "v", undefined);
        eq(undefinedTarget[4], "", "undefined target must be ignored");
        eq(undefinedTarget[6], 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })', "undefined target must fall back to active window");

        jeq(AppHelpers.keysCommand(["ctrl"], "a b", "0x1; echo pwn"), ["true"],
            "invalid key with spaces must be rejected");
        var badTarget = AppHelpers.keysCommand(["ctrl"], "v", "0x1; echo pwn");
        eq(badTarget[4], "", "shell metacharacters in targetAddr must be rejected");
        eq(badTarget[6], 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })', "rejected targetAddr must fall back to active window");

        var numericKey = AppHelpers.keysCommand(["ctrl"], 5, "");
        jeq(numericKey.slice(8), ["-M", "ctrl", "-k", "5", "-m", "ctrl"],
            "a non-string key must be stringified, not rejected");

        var emptyMod = AppHelpers.keysCommand([""], "v", "");
        eq(emptyMod[5], "v", "an empty modifier must be skipped for ydotool");
        eq(emptyMod[6], 'hl.dsp.send_shortcut({ mods = "", key = "v" })', "an empty modifier must produce empty mods string");
        jeq(emptyMod.slice(8), ["-k", "v"], "an empty modifier must be skipped for wtype");

        var emptyModTarget = AppHelpers.keysCommand([""], "v", "0x1");
        eq(emptyModTarget[4], "0x1", "valid target preserved when empty modifier skipped");
        eq(emptyModTarget[6], 'hl.dsp.send_shortcut({ mods = "", key = "v", window = "address:0x1" })',
           "an empty modifier must produce targeted send_shortcut with empty mods");
    }

    function run() {
        surface();
        shellHelpers();
        lookupHelpers();
        iconHelpers();
        logoHelper();
        appKindHelpers();
        keysHelpers();
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-app-helpers: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-app-helpers: " + failures[i]);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        console.log("backend-app-helpers: " + checks + " behaviour checks");
        Qt.callLater(function () { Qt.exit(0); });
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-app-helpers: FAIL: " + e);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        finish();
    }
}
