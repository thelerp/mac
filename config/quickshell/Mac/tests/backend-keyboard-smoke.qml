// Behaviour smoke for the real services/KeyboardLayoutService.qml.
//
// Run by backend-keyboard.test.sh with a temporary import path:
//   QtQuick              fake Timer + TestClock
//   Quickshell           Scope/Quickshell stubs
//   Quickshell.Hyprland  recording socket path + emit(rawEvent)
//   LerpSystem           recording HyprlandRequest with configurable replies
//   LerpTestServices     copied KeyboardLayoutService
//
// Every assertion is on observable state (layouts/index/label/main) or on the
// exact request the service sent. No source text and no live compositor.
import QtQml
import QtQuick
import Quickshell.Hyprland
import LerpSystem
import LerpTestServices 1.0

QtObject {
    id: t

    property var failures: []
    property int checks: 0

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual);
        var e = JSON.stringify(expected);
        if (a !== e) failures.push(message + " | expected " + e + " | got " + a);
    }

    function kb(name, layout, active, idx, main) {
        var o = { name: name, layout: layout };
        if (active !== undefined) o.active_keymap = active;
        if (idx !== undefined) o.active_layout_index = idx;
        if (main) o.main = true;
        return o;
    }

    function devices(list) {
        return JSON.stringify({ keyboards: list });
    }

    function apply(s, list) {
        s.applyDevices(devices(list));
    }

    function snapshot(s) {
        return JSON.stringify([s.layouts, s.index, s.label, s.main]);
    }

    function clearCalls() {
        HyprlandRequest.calls = [];
    }

    function callCount(fragment) {
        var n = 0, calls = HyprlandRequest.calls;
        for (var i = 0; i < calls.length; i++)
            if (String(calls[i].command).indexOf(fragment) >= 0) n++;
        return n;
    }

    function refreshCount() { return callCount("j/devices"); }
    function switchCount() { return callCount("switchxkblayout"); }

    function lastCommand() {
        var calls = HyprlandRequest.calls;
        return calls.length > 0 ? String(calls[calls.length - 1].command) : "";
    }

    function reset(s) {
        s.enabled = true;
        s.layouts = [];
        s.index = 0;
        s.label = "EN";
        s.main = "";
        HyprlandRequest.devicesReply = "{\"keyboards\":[]}";
        HyprlandRequest.throwNext = false;
        clearCalls();
        TestClock.advance(500);
        clearCalls();
    }

    function checkStartup(s) {
        eq(s.enabled, true, "enabled does not start true");
        eq(s.layouts, [], "layouts does not start empty");
        eq(s.index, 0, "index does not start at 0");
        eq(s.label, "EN", "label does not start EN");
        eq(s.main, "", "main does not start empty");
        check(refreshCount() >= 1, "service creation did not probe j/devices");
        eq(HyprlandRequest.calls[0].socket, Hyprland.requestSocketPath,
           "the startup probe did not use the request socket path");
    }

    function checkSnapshot(s) {
        reset(s);
        apply(s, [kb("AT Translated Set 2 keyboard", "us,ru", "Russian", 1, true)]);
        eq(s.layouts, [
            { code: "us", name: "English (US)" },
            { code: "ru", name: "Russian" }
        ], "us,ru did not produce the ordered two-entry list");
        eq(s.main, "AT Translated Set 2 keyboard", "main was not the keyboard name");
        eq(s.index, 1, "active_layout_index 1 was not applied");
        eq(s.label, "RU", "Russian did not produce label RU");

        // No keyboard is marked main: the first keyboard is the snapshot.
        apply(s, [
            kb("first", "de,fr", "French", 1),
            kb("second", "us", "English (US)", 0)
        ]);
        eq(s.main, "first", "the first keyboard was not used without a main flag");
        eq(s.layouts, [
            { code: "de", name: "German" },
            { code: "fr", name: "French" }
        ], "the first keyboard's layouts were not used");

        // Empty keyboard array changes nothing.
        var before = snapshot(s);
        apply(s, []);
        eq(snapshot(s), before, "an empty keyboard list changed observable state");

        // A shorter main list loses to a keyboard with more usable entries.
        apply(s, [
            kb("main-one", "us", "English (US)", 0, true),
            kb("three", "de,fr,es", "Spanish", 2)
        ]);
        eq(s.main, "three", "a keyboard with three layouts was not preferred");
        eq(s.layouts, [
            { code: "de", name: "German" },
            { code: "fr", name: "French" },
            { code: "es", name: "Spanish" }
        ], "the longer keyboard's list was not adopted");
        eq(s.index, 2, "the adopted keyboard's active index was not applied");
        eq(s.label, "ES", "the adopted keyboard's label was not applied");
    }

    function checkSegments(s) {
        reset(s);
        apply(s, [kb("k", "us,,ru,us", "Russian", 1, true)]);
        eq(s.layouts, [
            { code: "us", name: "English (US)" },
            { code: "ru", name: "Russian" },
            { code: "us", name: "English (US)" }
        ], "empty segments were not dropped or duplicates were collapsed");
        eq(s.index, 1, "a duplicate entry confused the active index");

        // Empty raw segments do not make a keyboard "longer".
        apply(s, [
            kb("a", "us,,", "English (US)", 0, true),
            kb("b", "de,,fr,", "French", 1)
        ]);
        eq(s.main, "b", "the keyboard with more usable segments was not chosen");
        eq(s.layouts, [
            { code: "de", name: "German" },
            { code: "fr", name: "French" }
        ], "empty segments counted as usable entries");

        // The display-name table is case-sensitive; unknown codes uppercase.
        var oldLabel = s.label, oldIndex = s.index;
        apply(s, [kb("k", "us,US,foo", "", undefined, true)]);
        eq(s.layouts, [
            { code: "us", name: "English (US)" },
            { code: "US", name: "US" },
            { code: "foo", name: "FOO" }
        ], "code names were not mapped/uppercased as specified");
        eq(s.label, oldLabel, "an empty active name changed the label");
        eq(s.index, oldIndex, "an empty active name changed the index");

        apply(s, [kb("k", "US,foo", "US", undefined, true)]);
        eq(s.index, 0, "an uppercase code did not match its own entry");
        eq(s.label, "US", "an uppercase code did not produce label US");

        apply(s, [kb("k", "us,foo", "FOO", undefined, true)]);
        eq(s.index, 1, "an unknown code did not match its own entry");
        eq(s.label, "FO", "a three-letter code did not shorten to two letters");
    }

    function checkActive(s) {
        reset(s);
        apply(s, [kb("k", "us,ru", "Russian", 0, true)]);
        eq(s.index, 0, "a valid active_layout_index did not win over the name");
        eq(s.label, "US", "the valid index did not set the label");

        apply(s, [kb("k", "us,ru", "Russian", 5, true)]);
        eq(s.index, 1, "an out-of-range index did not fall through to the name");
        eq(s.label, "RU", "the name fallback did not set the label");

        apply(s, [kb("k", "us,ru", "Russian", undefined, true)]);
        s.setActive("rUsSiAn", undefined);
        eq(s.index, 1, "a mixed-case display-name match failed");
        eq(s.label, "RU", "a mixed-case display-name match set the wrong label");
        s.setActive("rU", undefined);
        eq(s.index, 1, "a mixed-case code match failed");

        s.setActive("english (us)", undefined);
        eq(s.index, 0, "an exact display-name match failed");
        eq(s.label, "US", "an exact display-name match set the wrong label");

        s.setActive("russ", undefined);
        eq(s.index, 1, "a first-word prefix match failed");
        eq(s.label, "RU", "a first-word prefix match set the wrong label");

        s.setActive("e", undefined);
        eq(s.index, 0, "a one-letter prefix did not match the first name");
        eq(s.label, "US", "the one-letter prefix set the wrong label");

        // No layout match: the fallback word table changes only the label.
        s.setActive("English (US)", 0);
        s.setActive("Deutsch (custom)", undefined);
        eq(s.index, 0, "a fallback label changed the index");
        eq(s.label, "DE", "Deutsch (custom) did not map to DE");

        s.setActive("кириллица", undefined);
        eq(s.label, "??", "a non-Latin unknown name did not become ??");
        eq(s.index, 0, "a non-Latin unknown name changed the index");

        s.setActive("xyz", undefined);
        eq(s.label, "XY", "an unknown ASCII name did not take two letters");
        eq(s.index, 0, "an unknown ASCII name changed the index");

        s.setActive("", undefined);
        eq(s.label, "XY", "an empty active name changed the label");
        eq(s.index, 0, "an empty active name changed the index");
    }

    function checkSwitch(s) {
        reset(s);
        apply(s, [kb("k", "us,ru", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();

        s.switchTo(-1);
        eq(s.index, 1, "switchTo(-1) did not wrap to the last of two layouts");
        eq(s.label, "RU", "switchTo(-1) did not update the label immediately");
        eq(switchCount(), 1, "switchTo(-1) did not send exactly one switch request");
        eq(lastCommand(), "switchxkblayout all 1",
           "switchTo(-1) did not send the normalised index");
        eq(refreshCount(), 0, "switchTo refreshed before the reconciliation delay");
        TestClock.advance(120);
        eq(refreshCount(), 1, "switchTo did not schedule one 120 ms reconciliation");

        apply(s, [kb("k", "us,ru,fr", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();
        s.switchTo(5);
        eq(s.index, 2, "switchTo(5) did not wrap with three layouts");
        eq(s.label, "FR", "switchTo(5) set the wrong label");
        eq(lastCommand(), "switchxkblayout all 2",
           "switchTo(5) sent the wrong normalised index");

        // Fewer than two layouts: silent no-op, no timer.
        apply(s, [kb("k", "us", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();
        var label = s.label;
        s.switchTo(0);
        s.cycle();
        eq(switchCount(), 0, "switch/cycle ran with fewer than two layouts");
        eq(s.label, label, "switch/cycle changed the label with one layout");
        TestClock.advance(200);
        eq(refreshCount(), 0, "a switch no-op still scheduled a refresh");

        s.layouts = [];
        s.cycle(1);
        eq(switchCount(), 0, "cycle ran with no layouts");
        eq(s.label, label, "cycle changed the label with no layouts");
    }

    function checkCycle(s) {
        reset(s);
        apply(s, [kb("k", "us,ru,fr", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();

        s.cycle();
        eq(s.index, 1, "cycle() did not default to +1");
        eq(s.label, "RU", "cycle() set the wrong label");

        s.cycle(2);
        eq(s.index, 0, "cycle(2) did not wrap forward");
        eq(s.label, "US", "cycle(2) set the wrong label");

        s.cycle(-1);
        eq(s.index, 2, "cycle(-1) did not wrap backwards");
        eq(s.label, "FR", "cycle(-1) set the wrong label");

        s.cycle(0);
        eq(switchCount(), 4, "cycle(0) did not re-issue a switch request");
        eq(lastCommand(), "switchxkblayout all 2",
           "cycle(0) did not re-apply the current index");
    }

    function checkEvents(s) {
        reset(s);
        apply(s, [kb("k", "us,fr", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();

        Hyprland.emit("activelayout", "kbd,French");
        eq(s.index, 1, "activelayout did not apply the name after the first comma");
        eq(s.label, "FR", "activelayout set the wrong label");
        TestClock.advance(120);
        eq(refreshCount(), 1, "activelayout did not schedule its 120 ms refresh");

        s.setActive("English (US)", 0);
        clearCalls();
        Hyprland.emit("activelayout", "no-comma-here");
        eq(s.index, 0, "an activelayout payload without a comma was not ignored");
        eq(s.label, "US", "an activelayout payload without a comma changed the label");

        Hyprland.emit("activelayout", "kbd,French, extra");
        eq(s.index, 1, "the substring after the first comma was not applied whole");
        eq(s.label, "FR", "a name with a later comma set the wrong label");

        clearCalls();
        Hyprland.emit("configreloaded", "");
        eq(refreshCount(), 1, "configreloaded did not trigger a full refresh");

        clearCalls();
        Hyprland.emit("workspace", "2");
        eq(refreshCount(), 0, "an unrelated event triggered a refresh");
        eq(switchCount(), 0, "an unrelated event sent a switch request");
    }

    function checkPoll(s) {
        reset(s);
        apply(s, [kb("k", "us,ru", "English (US)", 0, true)]);
        TestClock.advance(200);
        clearCalls();

        TestClock.advance(3200);
        eq(refreshCount(), 0, "idle keyboard layouts must not poll j/devices");

        s.enabled = false;
        s.refresh();
        eq(refreshCount(), 1, "refresh is not callable while disabled");

        s.switchTo(1);
        eq(switchCount(), 1, "switchTo is not callable while disabled");
        eq(s.index, 1, "switchTo did not update the index while disabled");
        TestClock.advance(120);
        eq(refreshCount(), 2, "the post-switch refresh did not run while disabled");

        s.enabled = true;
    }

    function checkFailures(s) {
        reset(s);
        apply(s, [kb("k", "us,ru", "Russian", 1, true)]);
        TestClock.advance(200);
        var before = snapshot(s);

        HyprlandRequest.devicesReply = "{ this is not json";
        s.refresh();
        HyprlandRequest.flush();
        eq(snapshot(s), before, "malformed JSON changed observable state");

        HyprlandRequest.devicesReply = "{\"keyboards\":[{\"name\":\"x\",\"layout\":\"de\"}]}";
        HyprlandRequest.throwNext = true;
        s.refresh();
        HyprlandRequest.flush();
        eq(snapshot(s), before, "a failing request changed observable state");

        HyprlandRequest.devicesReply = "{\"keyboards\":[{\"name\":\"no-layout\"}]}";
        s.refresh();
        HyprlandRequest.flush();
        eq(s.layouts, [], "a keyboard with an empty layout did not clear the list");
        eq(s.main, "no-layout", "a successful empty snapshot did not update main");
        eq(s.label, "RU", "an empty layout list changed the label");
        eq(s.index, 1, "an empty layout list changed the index");

        // A snapshot with no keyboards keeps everything, including main.
        var afterEmpty = snapshot(s);
        HyprlandRequest.devicesReply = "{\"keyboards\":[]}";
        s.refresh();
        HyprlandRequest.flush();
        eq(snapshot(s), afterEmpty, "a missing keyboard changed observable state");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-keyboard: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-keyboard: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-keyboard: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function checkCapsLock(s) {
        CapsLock.available = true;
        CapsLock.active = true;
        eq(s.capsLockAvailable, true, "capsLockAvailable did not fall back to CapsLock.available");
        eq(s.capsLock, true, "capsLock did not fall back to CapsLock.active");
        CapsLock.active = false;
        eq(s.capsLock, false, "capsLock did not follow CapsLock.active off");

        Hyprland.emit("capslock", "1");
        eq(s.capsLock, true, "Socket2 capslock>>1 did not set capsLock");
        eq(s.capsLockAvailable, true, "Socket2 capslock did not mark capsLockAvailable");
        CapsLock.active = false;
        eq(s.capsLock, true, "CapsLock fallback overwrote Socket2 capslock state");
        Hyprland.emit("capslock", "0");
        eq(s.capsLock, false, "Socket2 capslock>>0 did not clear capsLock");
    }

    function run() {
        var s = KeyboardLayoutService;
        checkStartup(s);
        checkSnapshot(s);
        checkSegments(s);
        checkActive(s);
        checkSwitch(s);
        checkCycle(s);
        checkEvents(s);
        checkPoll(s);
        checkFailures(s);
        checkCapsLock(s);
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-keyboard: exception: " + e);
            Qt.exit(2);
        }
    }
}
