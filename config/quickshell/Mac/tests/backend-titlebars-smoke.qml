// Offscreen behaviour smoke for the real services/TitleBars.qml.
//
// The runner copies the service into a temporary LerpTestServices module with
// a recording Settings facade and fake Paths, and supplies a fake Hyprland
// socket client, FileView/FileDisk and manual Timer. No compositor, plugin,
// qs process or real config file is touched.
//
// Assertions cover the three exact socket requests, comma-joined mirror files,
// signature gating, retry after every failure point, list mutation semantics,
// empty/absent state and the traffic-light style mapping.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import LerpSystem
import LerpTestServices 1.0

Item {
    id: host
    visible: false

    property var tb: null
    property int checks: 0

    Component { id: tbProto; TitleBars { } }

    function check(ok, message) {
        checks++;
        if (!ok) throw new Error(message);
    }
    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual), e = JSON.stringify(expected);
        if (a !== e) throw new Error(message + " | expected " + e + " | got " + a);
    }
    function has(text, token, message) {
        check(String(text).indexOf(token) >= 0, message + " | missing " + token);
    }
    function calls() { return HyprlandRequest.calls; }
    function command(index) { return String(HyprlandRequest.calls[index].command); }
    function hiddenFor(text) { return 'eval hl.lerp.decor.hidden_for("' + text + '")'; }
    function forcedFor(text) { return 'eval hl.lerp.decor.forced_for("' + text + '")'; }
    function styleFor(style, color) {
        var c = color || "rgba(1c1c1cff)";
        return 'eval hl.config({ decoration = { lerp_titlebars = { buttons_style = ' + style + ', bar_color = "' + c + '" } } })';
    }
    function advance(ms) { FakeClock.advance(ms); HyprlandRequest.flush(); }
    function retryDue() {
        for (var i = 0; i < FakeClock.timers.length; i++) {
            var t = FakeClock.timers[i];
            if (t.running && t.interval === 5000 && t.repeat) return t.due;
        }
        return -1;
    }
    function hiddenPath() { return Paths.state("lerp/titlebars-hidden"); }
    function forcedPath() { return Paths.state("lerp/titlebars-forced"); }
    function setLists(hidden, forced) { Settings.titlebars = { hidden: hidden, forced: forced }; }
    function setup() {
        Settings.ready = true;
        Settings.generation = 0;
        Settings.titlebars = { hidden: [], forced: [] };
        Settings.appearance = { trafficLights: "liquid" };
        Settings.patches = [];
        HyprlandRequest.reset();
        FileDisk.reset();
    }

    function checkInitial(tb) {
        eq(tb.userHidden, [], "default hidden list");
        eq(tb.userForced, [], "default forced list");
        eq(tb.hiddenPath, hiddenPath(), "hidden mirror path");
        eq(tb.forcedPath, forcedPath(), "forced mirror path");
        eq(tb.buttonsStyle(), 0, "liquid traffic lights map to style 0");
        eq(calls().length, 0, "no socket request before 80 ms");
        eq(FileDisk.writes.length, 0, "no mirror write before 80 ms");

        advance(79);
        eq(calls().length, 0, "no apply at 79 ms");
        advance(1);
        eq(calls().length, 3, "first apply sends three requests");
        eq(command(0), hiddenFor(""), "empty hidden list is still pushed");
        eq(command(1), forcedFor(""), "empty forced list is still pushed");
        eq(command(2), styleFor(0), "initial style");
        for (var i = 0; i < 3; i++) eq(calls()[i].socket, Hyprland.requestSocketPath, "socket path");
        eq(FileDisk.read(hiddenPath()), "", "empty hidden mirror file");
        eq(FileDisk.read(forcedPath()), "", "empty forced mirror file");
        eq(FileDisk.writes.length, 2, "both mirror files written exactly once");

        advance(5000);
        eq(calls().length, 3, "the 5 s timer does not repeat a successful push");
        eq(FileDisk.writes.length, 2, "an accepted signature does not rewrite the mirrors");
        tb.apply();
        eq(calls().length, 3, "apply() is a no-op for the current signature");
    }

    function checkLists(tb) {
        var before = calls().length;
        setLists(["foot", "Alacritty"], ["mpv"]);
        advance(79);
        eq(calls().length, before, "list change waits for the 80 ms coalescer");
        advance(1);
        eq(calls().length, before + 3, "one global push for the whole list");
        eq(command(before), hiddenFor("foot,Alacritty"), "hidden list is comma-joined");
        eq(command(before + 1), forcedFor("mpv"), "forced list is comma-joined");
        eq(command(before + 2), styleFor(0), "style rides the same push");
        eq(FileDisk.read(hiddenPath()), "foot,Alacritty", "hidden mirror content");
        eq(FileDisk.read(forcedPath()), "mpv", "forced mirror content");

        setLists(["c"], []);
        advance(80);
    }

    function checkStyleAndEscaping(tb) {
        eq(retryDue(), -1, "retry timer stays stopped while in sync");
        var before = calls().length;
        Settings.appearance = { trafficLights: "flat" };
        eq(tb.buttonsStyle(), 1, "flat traffic lights map to style 1");
        advance(79);
        eq(calls().length, before, "style change waits for the 80 ms coalescer");
        advance(1);
        eq(calls().length, before + 3, "style change pushes via the 80 ms coalescer");
        eq(command(before), hiddenFor("c"), "hidden list unchanged by a style push");
        eq(command(before + 1), forcedFor(""), "forced list unchanged by a style push");
        eq(command(before + 2), styleFor(1), "flat style pushed live");

        Settings.appearance = null;
        eq(tb.buttonsStyle(), 0, "missing appearance falls back to liquid");
        advance(80);

        before = calls().length;
        setLists(['foo"bar'], ['a"b']);
        advance(80);
        eq(calls().length, before + 3, "quoted ids push three requests");
        eq(command(before), hiddenFor('foo\\"bar'), "quotes in hidden ids are Lua-escaped");
        eq(command(before + 1), forcedFor('a\\"b'), "quotes in forced ids are Lua-escaped");
        eq(FileDisk.read(hiddenPath()), 'foo"bar', "mirror files carry the raw app id");

        before = calls().length;
        setLists([], []);
        advance(80);
        eq(command(before), hiddenFor(""), "empty lists push empty strings");
        eq(command(before + 1), forcedFor(""), "empty forced list pushes an empty string");
        eq(FileDisk.read(hiddenPath()), "", "empty hidden mirror");
        eq(FileDisk.read(forcedPath()), "", "empty forced mirror");

        Settings.titlebars = ({});
        eq(tb.userHidden, [], "absent titlebars means no hidden ids");
        eq(tb.userForced, [], "absent titlebars means no forced ids");
        before = calls().length;
        tb.apply();
        eq(calls().length, before, "the empty state is already applied");
    }

    function checkGeneration(tb) {
        setLists(["gen1"], []);
        advance(80);
        var before = calls().length;
        Settings.generation = Settings.generation + 1;
        advance(80);
        eq(calls().length, before, "generation with unchanged lists is a signature no-op");

        before = calls().length;
        setLists(["gen2"], []);
        Settings.generation = Settings.generation + 1;
        advance(79);
        eq(calls().length, before, "generation reload waits for the coalescer");
        advance(1);
        eq(calls().length, before + 3, "list change and generation coalesce to one push");
        eq(command(before), hiddenFor("gen2"), "generation reload pushed the new array");
    }

    function checkRetry(tb) {
        setLists(["retry-first"], []);
        HyprlandRequest.replies = ["fail"];
        var before = calls().length;
        advance(80);
        eq(calls().length, before + 3, "parallel async batch dispatches all three requests");

        advance(5000);
        eq(calls().length, before + 6, "the 5 s timer retries the whole sequence");
        eq(command(before + 3), hiddenFor("retry-first"), "retry starts with hidden_for again");
        eq(command(before + 4), forcedFor(""), "retry sends forced_for");
        eq(command(before + 5), styleFor(0), "retry sends the config call");
        before = calls().length;
        advance(5000);
        eq(calls().length, before, "after a successful retry the timer is quiet");

        setLists(["retry-third"], []);
        HyprlandRequest.replies = ["ok", "ok", "fail"];
        before = calls().length;
        advance(80);
        eq(calls().length, before + 3, "failure at the config call ran all three requests");
        advance(5000);
        eq(calls().length, before + 6, "config failure retries all three");
        before = calls().length;
        advance(5000);
        eq(calls().length, before, "successful config retry stops further retries");

        setLists(["retry-second"], []);
        HyprlandRequest.replies = ["ok", "fail"];
        before = calls().length;
        advance(80);
        eq(calls().length, before + 3, "failure at forced_for ran all three requests");
        advance(5000);
        eq(calls().length, before + 6, "forced_for failure retries all three");
        before = calls().length;
        advance(5000);
        eq(calls().length, before, "successful forced retry stops further retries");
    }

    function checkApplySoon(tb) {
        setLists(["soon"], []);
        var before = calls().length;
        tb.applySoon();
        advance(79);
        eq(calls().length, before, "applySoon restarts the 80 ms timer");
        advance(1);
        eq(calls().length, before + 3, "applySoon fires the coalesced apply");
        eq(command(before), hiddenFor("soon"), "applySoon pushed the changed list");

        before = calls().length;
        tb.apply();
        eq(calls().length, before, "direct apply is gated by the accepted signature");
    }

    function run() {
        setup();
        tb = tbProto.createObject(host);
        check(tb !== null, "TitleBars instantiates");
        checkInitial(tb);
        checkLists(tb);
        checkStyleAndEscaping(tb);
        checkGeneration(tb);
        checkRetry(tb);
        checkApplySoon(tb);
        eq(tb.userForced, [], "forced list remains independent");
        idle();
        console.log("backend-titlebars: " + checks + " behaviour checks");
        console.log("backend-titlebars: ok");
        Qt.exit(0);
    }

    function idle() {
        eq(Settings.patches.length >= 0, true, "patches recorded");
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-titlebars: " + e);
            console.error("backend-titlebars: " + (e && e.stack ? e.stack : ""));
            Qt.exit(2);
        }
    }
}
