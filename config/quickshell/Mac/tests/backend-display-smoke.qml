// Behaviour smoke for the real services/DisplayService.qml.
//
// This file is run by backend-display.test.sh with a temporary import path:
//   QtQuick                fake Timer + TestClock (no real 15 s wait)
//   Quickshell             Scope with a default data list
//   Quickshell.Hyprland    socket path only
//   Quickshell.Io          FileView backed by an in-memory FileDisk
//   LerpSystem             recording HyprlandRequest
//   LerpTestServices       copied DisplayService + fake Paths/Settings
//
// Every assertion is on the service's observable surface: properties, the
// generated hl.monitor command, persisted JSON, and dock.monitor patches.
// There is no source-text or helper-name check.
import QtQml
import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import LerpSystem
import LerpTestServices 1.0

QtObject {
    id: t

    property string filePath: ""
    property var failures: []
    property int checks: 0

    // Raw compositor data. Order is meaningful: the service must not sort it.
    readonly property var monitorFixture: [
        {
            name: "DP-1", description: "Dell U2720Q", width: 2560, height: 1440,
            refreshRate: 143.9, scale: 1.25, x: 1920, y: 0,
            availableModes: ["2560x1440@144.00Hz", "1920x1080@60.00Hz"],
            transform: 0, disabled: false, serial: "SER-1"
        },
        {
            name: "DP-2", description: "Side panel", width: 1920, height: 1080,
            refreshRate: 60, scale: 1, x: 0, y: 0,
            availableModes: ["1920x1080@60.00Hz", "1280x720@60.00Hz"],
            transform: 1, disabled: false, serial: "SER-2"
        },
        {
            name: "eDP-1", description: "Laptop panel", width: 1280, height: 800,
            refreshRate: 59.94, scale: 2, x: 0, y: 1080,
            availableModes: [], transform: 0, disabled: false, serial: "SER-3"
        }
    ]

    // DP-1's current mode is intentionally absent from availableModes (a
    // custom CVT mode), DP-2 uses a keyword, DP-3 uses `current` (which saved
    // data must reject), DP-4 is absent from the monitor list, DP-5 is junk.
    readonly property var startupFixture: ({
        primary: "DP-2",
        modes: {
            "DP-1": "2560x1440@143.90",
            "DP-2": " preferred ",
            "DP-3": "current",
            "DP-4": "1024x768@60.00",
            "DP-5": "not-a-mode"
        },
        geometry: {
            "DP-1": { pos: "1920x0", scale: 1.25 },
            "DP-4": { pos: "garbage", scale: 0 }
        }
    })

    readonly property var repairedFixture: ({
        primary: "eDP-1",
        modes: { "DP-1": "800x600@60.00" },
        geometry: { "DP-1": { pos: "auto", scale: 1 } }
    })

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual);
        var e = JSON.stringify(expected);
        if (a !== e)
            failures.push(message + " | expected " + e + " | got " + a);
    }

    function monitorNames(list) {
        var names = [];
        for (var i = 0; i < list.length; i++) names.push(list[i].name);
        return names;
    }

    function evalCommands() {
        var out = [];
        var calls = HyprlandRequest.calls;
        for (var i = 0; i < calls.length; i++) {
            var command = String(calls[i].command);
            if (command.indexOf("eval hl.monitor(") === 0) out.push(command);
        }
        return out;
    }

    function refreshCalls() {
        var count = 0;
        var calls = HyprlandRequest.calls;
        for (var i = 0; i < calls.length; i++)
            if (calls[i].command === "j/monitors") count++;
        return count;
    }

    function resetCalls() {
        HyprlandRequest.calls = [];
    }

    function hasEval(command) {
        return evalCommands().indexOf(command) >= 0;
    }

    function owns(object, key) {
        return object !== null && object !== undefined
            && Object.prototype.hasOwnProperty.call(object, key);
    }

    function checkSparseSaveShape(ds) {
        // A loaded {} is accepted, but a save must still carry the three
        // display keys. Leaving modes/geometry undefined drops the shape.
        FileDisk.write(filePath, "{}");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, false, "the empty object fixture was marked corrupt");
        ds.setPrimary("PRIMARY-A");
        var saved = JSON.parse(FileDisk.read(filePath));
        eq(saved.primary, "PRIMARY-A",
           "setPrimary on {} did not save the primary");
        check(owns(saved, "modes"), "setPrimary on {} dropped the modes key");
        check(owns(saved, "geometry"), "setPrimary on {} dropped the geometry key");
        eq(saved.modes, {}, "setPrimary on {} did not save empty modes");
        eq(saved.geometry, {}, "setPrimary on {} did not save empty geometry");
        eq(ds.displays.primary, "PRIMARY-A",
           "setPrimary on {} did not update the in-memory primary");
        eq(ds.displays.modes, {},
           "setPrimary on {} left displays.modes undefined");
        eq(ds.displays.geometry, {},
           "setPrimary on {} left displays.geometry undefined");

        // Arrays are rejected as corrupt on load; setPrimary updates the
        // in-memory object with the required keys without overwriting [].
        FileDisk.write(filePath, "[]");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, true, "the array fixture was not marked corrupt");
        ds.setPrimary("PRIMARY-B");
        eq(FileDisk.read(filePath), "[]",
           "setPrimary on [] overwrote the corrupt array file");
        eq(ds.displays.primary, "PRIMARY-B",
           "setPrimary on [] did not update the in-memory primary");
        check(owns(ds.displays, "modes"), "setPrimary on [] dropped the modes key");
        check(owns(ds.displays, "geometry"), "setPrimary on [] dropped the geometry key");
        eq(ds.displays.modes, {},
           "setPrimary on [] left displays.modes undefined");
        eq(ds.displays.geometry, {},
           "setPrimary on [] left displays.geometry undefined");

        // No pending change: keepMode is still a save path and must not
        // persist a bare {}.
        FileDisk.write(filePath, "{}");
        FileDisk.reload(filePath);
        ds.keepMode();
        saved = JSON.parse(FileDisk.read(filePath));
        check(owns(saved, "primary"),
              "keepMode on {} dropped the primary key");
        eq(saved.primary, "", "keepMode on {} did not save an empty primary");
        check(owns(saved, "modes"), "keepMode on {} dropped the modes key");
        check(owns(saved, "geometry"), "keepMode on {} dropped the geometry key");
        eq(saved.modes, {}, "keepMode on {} did not save empty modes");
        eq(saved.geometry, {}, "keepMode on {} did not save empty geometry");
        eq(ds.displays.modes, {}, "keepMode on {} left displays.modes undefined");
        eq(ds.displays.geometry, {},
           "keepMode on {} left displays.geometry undefined");

        // A sparse object with per-monitor data but no primary: setPrimary
        // must not drop the unrelated monitor entries.
        var sparse = {
            modes: {
                "DP-1": "2560x1440@144.00",
                "DP-3": "1920x1080@60.00"
            },
            geometry: {
                "DP-1": { pos: "1920x0", scale: 1.25 },
                "DP-3": { pos: "0x0", scale: 1 }
            }
        };
        FileDisk.write(filePath, JSON.stringify(sparse));
        FileDisk.reload(filePath);
        ds.setPrimary("PRIMARY-C");
        saved = JSON.parse(FileDisk.read(filePath));
        eq(saved.primary, "PRIMARY-C",
           "setPrimary on a sparse object did not save the primary");
        eq(saved.modes["DP-1"], "2560x1440@144.00",
           "setPrimary on a sparse object dropped DP-1's mode");
        eq(saved.modes["DP-3"], "1920x1080@60.00",
           "setPrimary on a sparse object dropped DP-3's mode");
        eq(saved.geometry["DP-1"], { pos: "1920x0", scale: 1.25 },
           "setPrimary on a sparse object dropped DP-1's geometry");
        eq(saved.geometry["DP-3"], { pos: "0x0", scale: 1 },
           "setPrimary on a sparse object dropped DP-3's geometry");

        // A pending change on a sparse object must add the primary key and
        // keep every other monitor's modes/geometry entry.
        FileDisk.write(filePath, JSON.stringify(sparse));
        FileDisk.reload(filePath);
        ds.tryMode("DP-1", "1920x1080@60.00");
        eq(ds.pendingOut, "DP-1", "the sparse keep fixture did not become pending");
        ds.keepMode();
        saved = JSON.parse(FileDisk.read(filePath));
        check(owns(saved, "primary"),
              "keepMode on a sparse object dropped the primary key");
        eq(saved.primary, "",
           "keepMode on a sparse object did not save an empty primary");
        eq(saved.modes["DP-1"], "1920x1080@60.00",
           "keepMode on a sparse object lost the kept mode");
        eq(saved.modes["DP-3"], "1920x1080@60.00",
           "keepMode on a sparse object dropped DP-3's mode");
        eq(saved.geometry["DP-1"], { pos: "1920x0", scale: 1.25 },
           "keepMode on a sparse object lost the kept geometry");
        eq(saved.geometry["DP-3"], { pos: "0x0", scale: 1 },
           "keepMode on a sparse object dropped DP-3's geometry");
        check(owns(saved, "modes") && owns(saved, "geometry"),
              "keepMode on a sparse object dropped a display map");
        eq(ds.displays.modes["DP-3"], "1920x1080@60.00",
           "keepMode on a sparse object dropped DP-3's in-memory mode");
        eq(ds.displays.geometry["DP-3"], { pos: "0x0", scale: 1 },
           "keepMode on a sparse object dropped DP-3's in-memory geometry");

        // Leave no pending change for later checks.
        ds.revertMode();
    }

    function setup() {
        filePath = Paths.state("lerp/displays.json");
        FileDisk.reset({});
        FileDisk.write(filePath, JSON.stringify(startupFixture));

        HyprlandRequest.calls = [];
        HyprlandRequest.monitors = monitorFixture;
        HyprlandRequest.monitorsReply = "";
        HyprlandRequest.throwNext = false;

        Settings.patches = [];
        Settings.dock = ({});
    }

    function checkPure(ds) {
        eq(ds.modeOf({ width: 1920, height: 1080, refreshRate: 60 }),
           "1920x1080@60.00", "modeOf does not format 60 Hz with two decimals");
        eq(ds.modeOf({ width: 2560, height: 1440, refreshRate: 143.9 }),
           "2560x1440@143.90", "modeOf does not round/format 143.9 as 143.90");
        eq(ds.modeOf({ width: 1280, height: 800, refreshRate: 59.94 }),
           "1280x800@59.94", "modeOf changed the 59.94 rate");

        eq(ds.modeKey(" 1920x1080@60Hz "), "1920x1080@60.00",
           "modeKey does not trim and strip one Hz suffix");
        eq(ds.modeKey("1920x1080@60hz"), "1920x1080@60.00",
           "modeKey does not strip a lower-case Hz suffix");
        eq(ds.modeKey("1920x1080@60HZ"), "1920x1080@60.00",
           "modeKey does not strip an upper-case Hz suffix");
        eq(ds.modeKey("1920x1080@59.999"), "1920x1080@60.00",
           "modeKey does not numerically reformat the refresh rate");
        eq(ds.modeKey("001920x01080@060"), "001920x01080@60.00",
           "modeKey stripped leading zeros from dimensions");
        eq(ds.modeKey("1920X1080@60"), "", "modeKey accepted an upper-case X");
        eq(ds.modeKey("1920x1080@60."), "", "modeKey accepted a trailing decimal point");
        eq(ds.modeKey("1920x1080@.5"), "", "modeKey accepted a missing integer part");
        eq(ds.modeKey("1920x1080@60HzHz"), "", "modeKey stripped two Hz suffixes");
        eq(ds.modeKey("1920x1080"), "", "modeKey accepted a mode without a rate");
        eq(ds.modeKey("preferred"), "", "modeKey accepted a keyword");
        eq(ds.modeKey(null), "", "modeKey accepted null");

        var dp1 = ds.monList[0];
        eq(ds.modeValid(dp1, "PREFERRED"), true,
           "modeValid rejected a keyword in another case");
        eq(ds.modeValid(dp1, "highres"), true, "modeValid rejected highres");
        eq(ds.modeValid(dp1, "highrr"), true, "modeValid rejected highrr");
        eq(ds.modeValid(dp1, "auto"), true, "modeValid rejected auto");
        eq(ds.modeValid(dp1, "current"), true, "modeValid rejected `current`");
        eq(ds.modeValid(dp1, "1920x1080@60.00Hz"), true,
           "modeValid rejected an available mode with Hz");
        eq(ds.modeValid(dp1, "1920x1080@60.00"), true,
           "modeValid rejected the same mode without Hz");
        eq(ds.modeValid(dp1, "2560x1440@143.90"), true,
           "modeValid rejected the live custom mode absent from availableModes");
        eq(ds.modeValid(dp1, "1920x1080@59.94"), false,
           "modeValid accepted a mode absent from availableModes");
        eq(ds.modeValid(dp1, "not-a-mode"), false,
           "modeValid accepted invalid mode syntax");
        eq(ds.modeValid(null, "1024x768@60.00"), true,
           "modeValid rejected a valid mode with no monitor");
        eq(ds.modeValid({ width: 800, height: 600, refreshRate: 60 },
                        "1024x768@60.00"), true,
           "modeValid rejected a valid mode when availableModes is missing");
        eq(ds.modeValid({ width: 800, height: 600, refreshRate: 60, availableModes: [] },
                        "1024x768@60.00"), true,
           "modeValid rejected a valid mode with an empty availableModes");

        eq(ds.posValid("auto"), true, "posValid rejected auto");
        eq(ds.posValid(" auto "), true, "posValid rejected padded auto");
        eq(ds.posValid("0x0"), true, "posValid rejected 0x0");
        eq(ds.posValid("-1920x1080"), true, "posValid rejected a negative x");
        eq(ds.posValid("1920x-1080"), true, "posValid rejected a negative y");
        eq(ds.posValid("-1920x-1080"), true, "posValid rejected two negatives");
        eq(ds.posValid(" 10x20 "), true, "posValid rejected padded coordinates");
        eq(ds.posValid("Auto"), false, "posValid accepted capital Auto");
        eq(ds.posValid("AUTO"), false, "posValid accepted upper-case AUTO");
        eq(ds.posValid("10,20"), false, "posValid accepted a comma position");
        eq(ds.posValid("10 x 20"), false, "posValid accepted spaces inside the pair");
        eq(ds.posValid("10.5x0"), false, "posValid accepted a decimal position");
        eq(ds.posValid("+10x20"), false, "posValid accepted a plus sign");
        eq(ds.posValid(""), false, "posValid accepted an empty position");

        eq(ds.scaleValid(1), true, "scaleValid rejected 1");
        eq(ds.scaleValid(0.5), true, "scaleValid rejected 0.5");
        eq(ds.scaleValid(100), true, "scaleValid rejected 100");
        eq(ds.scaleValid(0), false, "scaleValid accepted zero");
        eq(ds.scaleValid(-1), false, "scaleValid accepted a negative scale");
        eq(ds.scaleValid(NaN), false, "scaleValid accepted NaN");
        eq(ds.scaleValid(Infinity), false, "scaleValid accepted Infinity");
        eq(ds.scaleValid("1"), false, "scaleValid accepted a numeric string");
        eq(ds.scaleValid(null), false, "scaleValid accepted null");

        eq(ds.luaString('a"b\\c'), 'a\\"b\\\\c',
           "luaString does not escape quotes and backslashes");

        eq(ds.monitorFor("DP-2").name, "DP-2", "monitorFor did not find DP-2");
        eq(ds.monitorFor("missing"), null, "monitorFor found a missing output");
        eq(ds.geometryOf(dp1), { pos: "1920x0", scale: 1.25 },
           "geometryOf did not expose the live position and scale");
    }

    function checkStartup(ds) {
        check(ds.monList.length === 0,
              "monList is not empty before the first FileView load");

        TestClock.flush();
        HyprlandRequest.flush();

        eq(monitorNames(ds.monList), ["DP-1", "DP-2", "eDP-1"],
           "monList changed the compositor's monitor order");
        eq(ds.monList[0].width, 2560, "monList dropped DP-1 width");
        eq(ds.monList[0].height, 1440, "monList dropped DP-1 height");
        eq(ds.monList[0].refreshRate, 143.9, "monList dropped DP-1 refreshRate");
        eq(ds.monList[0].scale, 1.25, "monList dropped DP-1 scale");
        eq(ds.monList[0].x, 1920, "monList dropped DP-1 x");
        eq(ds.monList[0].y, 0, "monList dropped DP-1 y");
        eq(ds.monList[0].availableModes,
           ["2560x1440@144.00Hz", "1920x1080@60.00Hz"],
           "monList did not pass the raw availableModes through");
        eq(ds.monList[0].transform, 0, "monList dropped DP-1 transform");
        eq(ds.monList[0].disabled, false, "monList dropped DP-1 disabled");
        eq(ds.monList[0].serial, "SER-1", "monList stripped a raw serial");
        eq(ds.monList[2].transform, 0, "monList dropped eDP-1 transform");

        eq(ds.stateCorrupt, false, "a valid file was marked corrupt");
        eq(ds.displays.primary, "DP-2", "the saved primary was not installed");
        eq(ds.monitorPrimary, "DP-2", "startup did not set monitorPrimary");
        eq(Settings.patches.length, 0,
           "startup patched dock.monitor; only setPrimary may do that");

        var eval = evalCommands();
        eq(eval.length, 3, "startup did not apply exactly the valid saved modes");
        check(hasEval('eval hl.monitor({ output = "DP-1", mode = "2560x1440@143.90", position = "1920x0", scale = 1.25 })'),
              "DP-1 saved mode/geometry was not applied");
        check(hasEval('eval hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1 })'),
              "DP-2 keyword mode did not use the auto/1 fallbacks");
        check(hasEval('eval hl.monitor({ output = "DP-4", mode = "1024x768@60.00", position = "auto", scale = 1 })'),
              "an absent DP-4 was not applied, or its bad geometry was not defaulted");
        check(!hasEval('eval hl.monitor({ output = "DP-3", mode = "current", position = "auto", scale = 1 })'),
              "saved data accepted the `current` keyword");
        check(!hasEval('eval hl.monitor({ output = "DP-5", mode = "not-a-mode", position = "auto", scale = 1 })'),
              "saved data accepted an invalid mode");

        eq(refreshCalls(), 1, "startup did not refresh the monitor snapshot once");
        eq(ds.pendingOut, "", "startup began with a pending change");
        eq(ds.revertLeft, 0, "startup began with a countdown");

        // The saved-mode burst leaves one 700 ms refresh scheduled.
        resetCalls();
        TestClock.advance(700);
        eq(refreshCalls(), 1,
           "the saved-mode burst did not produce exactly one delayed refresh");
        resetCalls();
    }

    function checkApply(ds) {
        var base = JSON.stringify(ds.displays);
        resetCalls();
        ds.applyMode("DP-1", "1920x1080@60.00");
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "1920x1080@60.00", position = "1920x0", scale = 1.25 })'],
           "applyMode did not preserve the live position and scale");
        eq(ds.pendingOut, "", "applyMode started a pending change");
        eq(ds.revertLeft, 0, "applyMode started a countdown");
        eq(JSON.stringify(ds.displays), base, "applyMode persisted without Keep");

        resetCalls();
        ds.applyMode("DP-1", "100x100@50.00");
        ds.applyMode("NOPE", "1920x1080@60.00");
        eq(evalCommands().length, 0,
           "applyMode sent a request for an invalid mode or missing monitor");

        TestClock.advance(700);
        resetCalls();

        ds.applyMode("DP-1", "1920x1080@60.00");
        ds.applyMode("DP-2", "1280x720@60.00");
        ds.applyMode("DP-2", "1920x1080@60.00");
        HyprlandRequest.flush();
        TestClock.advance(699);
        eq(refreshCalls(), 0, "a refresh ran before the 700 ms delay");
        TestClock.advance(1);
        eq(refreshCalls(), 1,
           "a burst of applies did not coalesce into one 700 ms refresh");
        resetCalls();
    }

    function checkPending(ds) {
        resetCalls();
        ds.tryMode("DP-1", "1920x1080@60.00");
        eq(ds.pendingOut, "DP-1", "tryMode did not mark DP-1 pending");
        eq(ds.pendingPrev, "2560x1440@143.90",
           "tryMode did not capture the live mode as the revert target");
        eq(ds.pendingPrevPos, "1920x0",
           "tryMode did not capture the live position");
        eq(ds.pendingPrevScale, 1.25,
           "tryMode did not capture the live scale");
        eq(ds.pendingMode, "1920x1080@60.00", "tryMode did not store the new mode");
        eq(ds.pendingPos, "1920x0", "tryMode changed the live position");
        eq(ds.pendingScale, 1.25, "tryMode changed the live scale");
        eq(ds.revertLeft, 15, "tryMode did not start the 15 second countdown");
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "1920x1080@60.00", position = "1920x0", scale = 1.25 })'],
           "tryMode did not preserve live geometry in its request");

        TestClock.advance(3000);
        eq(ds.revertLeft, 12, "the countdown did not tick once per second");

        // Same output: the original revert target must survive.
        ds.tryPosition("DP-1", "100x100");
        eq(ds.pendingPrev, "2560x1440@143.90",
           "a second change on the same output replaced the revert target");
        eq(ds.pendingPrevPos, "1920x0",
           "a second change on the same output replaced the revert position");
        eq(ds.pendingPrevScale, 1.25,
           "a second change on the same output replaced the revert scale");
        eq(ds.pendingMode, "2560x1440@143.90",
           "tryPosition did not preserve the live mode");
        eq(ds.pendingPos, "100x100", "tryPosition did not store the new position");
        eq(ds.pendingScale, 1.25, "tryPosition changed the live scale");
        eq(ds.revertLeft, 15, "a second change did not restart the countdown");
        eq(evalCommands().length, 2, "the second change did not send a request");

        resetCalls();
        TestClock.advance(15000);
        eq(ds.revertLeft, 0, "the countdown did not reach zero");
        eq(ds.pendingOut, "", "the failed change was not reverted");
        eq(ds.pendingMode, "", "the failed mode was not cleared");
        eq(ds.pendingPrev, "2560x1440@143.90",
           "revert cleared the previous mode instead of leaving it stale");
        eq(ds.pendingPos, "100x100",
           "revert cleared the stale pending position");
        eq(ds.pendingScale, 1.25, "revert cleared the stale pending scale");
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "2560x1440@143.90", position = "1920x0", scale = 1.25 })'],
           "the 15 second countdown did not restore the captured mode/geometry");

        // A change on another output reverts the first one before starting.
        resetCalls();
        ds.tryScale("DP-1", 2);
        ds.tryPosition("DP-2", "10x20");
        eq(evalCommands(), [
            'eval hl.monitor({ output = "DP-1", mode = "2560x1440@143.90", position = "1920x0", scale = 2 })',
            'eval hl.monitor({ output = "DP-1", mode = "2560x1440@143.90", position = "1920x0", scale = 1.25 })',
            'eval hl.monitor({ output = "DP-2", mode = "1920x1080@60.00", position = "10x20", scale = 1 })'
        ], "a new output did not revert the old one first, or lost live fields");
        eq(ds.pendingOut, "DP-2", "the second output did not become pending");
        eq(ds.pendingPrev, "1920x1080@60.00",
           "the second output captured the wrong revert mode");
        eq(ds.pendingPrevPos, "0x0",
           "the second output captured the wrong revert position");
        eq(ds.pendingPrevScale, 1,
           "the second output captured the wrong revert scale");
        eq(ds.revertLeft, 15, "the second output did not start a countdown");

        ds.revertMode();
        eq(evalCommands().length, 4, "revertMode did not restore the pending output");
        eq(evalCommands()[3],
           'eval hl.monitor({ output = "DP-2", mode = "1920x1080@60.00", position = "0x0", scale = 1 })',
           "revertMode restored the wrong mode/geometry");
        eq(ds.pendingOut, "", "revertMode left the output pending");
        eq(ds.pendingMode, "", "revertMode left the mode pending");

        // Invalid input leaves every piece of state untouched.
        var before = JSON.stringify({
            displays: ds.displays, out: ds.pendingOut, mode: ds.pendingMode,
            pos: ds.pendingPos, scale: ds.pendingScale, prev: ds.pendingPrev,
            prevPos: ds.pendingPrevPos, prevScale: ds.pendingPrevScale,
            left: ds.revertLeft
        });
        resetCalls();
        ds.tryGeometry("DP-1", "1920x1080@60.00", "bad", 1);
        ds.tryGeometry("DP-1", "1920x1080@60.00", "0x0", 0);
        ds.tryGeometry("DP-1", "100x100@50.00", "0x0", 1);
        ds.tryGeometry("NOPE", "1920x1080@60.00", "0x0", 1);
        ds.tryMode("DP-1", "100x100@50.00");
        ds.tryPosition("DP-1", "bad");
        ds.tryScale("DP-1", 0);
        ds.tryMode("NOPE", "1920x1080@60.00");
        ds.tryPosition("NOPE", "0x0");
        ds.tryScale("NOPE", 2);
        eq(evalCommands().length, 0,
           "an invalid or missing-monitor try* call sent a request");
        eq(JSON.stringify({
            displays: ds.displays, out: ds.pendingOut, mode: ds.pendingMode,
            pos: ds.pendingPos, scale: ds.pendingScale, prev: ds.pendingPrev,
            prevPos: ds.pendingPrevPos, prevScale: ds.pendingPrevScale,
            left: ds.revertLeft
        }), before, "an invalid or missing-monitor try* call changed state");
    }

    function checkKeep(ds) {
        resetCalls();
        ds.tryGeometry("DP-1", "1920x1080@60.00", "0x0", 1.5);
        TestClock.advance(1000);
        eq(ds.revertLeft, 14, "the countdown did not tick before Keep");

        var writes = FileDisk.writes.length;
        ds.keepMode();
        eq(ds.pendingOut, "", "keepMode left the output pending");
        eq(ds.pendingMode, "", "keepMode left the mode pending");
        eq(ds.pendingPrev, "2560x1440@143.90",
           "keepMode cleared the stale previous mode");
        eq(ds.pendingPos, "0x0", "keepMode cleared the stale pending position");
        eq(ds.pendingScale, 1.5, "keepMode cleared the stale pending scale");
        eq(ds.revertLeft, 14, "keepMode reset revertLeft");
        eq(FileDisk.writes.length, writes + 1, "keepMode did not save");

        var saved = JSON.parse(FileDisk.read(filePath));
        eq(saved.primary, "DP-2", "keepMode did not preserve the stored primary");
        eq(saved.modes["DP-1"], "1920x1080@60.00",
           "keepMode did not persist the kept mode");
        eq(saved.modes["DP-3"], "current",
           "keepMode dropped an unrelated stored mode");
        eq(saved.modes["DP-4"], "1024x768@60.00",
           "keepMode dropped an absent output's stored mode");
        eq(saved.geometry["DP-1"], { pos: "0x0", scale: 1.5 },
           "keepMode did not persist the kept geometry");
        eq(saved.geometry["DP-4"], { pos: "garbage", scale: 0 },
           "keepMode normalized or dropped an unrelated geometry entry");
        eq(ds.displays.modes["DP-1"], "1920x1080@60.00",
           "keepMode did not update the in-memory mode");

        var eval = evalCommands().length;
        TestClock.advance(30000);
        eq(evalCommands().length, eval, "Keep did not stop the revert countdown");

        // No pending change: still saves, and leaves the stale fields alone.
        writes = FileDisk.writes.length;
        var previous = ds.pendingPrev;
        ds.keepMode();
        eq(FileDisk.writes.length, writes + 1,
           "keepMode with no pending output did not save");
        eq(ds.pendingPrev, previous,
           "keepMode with no pending output cleared the previous mode");
        eq(ds.pendingMode, "", "keepMode left a stale pending mode");

        // Full 15 second expiry.
        resetCalls();
        ds.tryMode("DP-2", "1280x720@60.00");
        eq(ds.revertLeft, 15, "tryMode did not start at 15 seconds");
        eq(ds.pendingPrev, "1920x1080@60.00",
           "tryMode captured the wrong DP-2 revert mode");
        eq(ds.pendingPrevPos, "0x0",
           "tryMode captured the wrong DP-2 revert position");
        eq(ds.pendingPrevScale, 1,
           "tryMode captured the wrong DP-2 revert scale");
        TestClock.advance(14000);
        eq(ds.revertLeft, 1, "the countdown is not one second from expiry");
        eq(ds.pendingOut, "DP-2", "the change reverted early");
        eq(evalCommands().length, 1, "a revert ran before 15 seconds");
        TestClock.advance(999);
        eq(ds.revertLeft, 1, "the countdown decremented within the last second");
        eq(evalCommands().length, 1, "a revert ran one tick early");
        TestClock.advance(1);
        eq(ds.revertLeft, 0, "the countdown did not end at zero");
        eq(ds.pendingOut, "", "the expired change was not reverted");
        eq(evalCommands().length, 2, "expiry sent more than one restore request");
        eq(evalCommands()[1],
           'eval hl.monitor({ output = "DP-2", mode = "1920x1080@60.00", position = "0x0", scale = 1 })',
           "expiry restored the wrong DP-2 mode/geometry");
        eq(ds.pendingPrev, "1920x1080@60.00",
           "expiry cleared the stale previous mode");
    }

    function checkRevertBranches(ds) {
        // An absent output is still attempted; empty/zero previous fields use
        // the documented auto/1 fallbacks.
        resetCalls();
        ds.pendingOut = "GONE-1";
        ds.pendingPrev = "1024x768@60.00";
        ds.pendingPrevPos = "";
        ds.pendingPrevScale = 0;
        ds.revertLeft = 9;
        ds.revertMode();
        eq(evalCommands(),
           ['eval hl.monitor({ output = "GONE-1", mode = "1024x768@60.00", position = "auto", scale = 1 })'],
           "revertMode did not use auto/1 fallbacks or skipped an absent output");
        eq(ds.pendingOut, "", "revertMode left GONE-1 pending");
        eq(ds.pendingMode, "", "revertMode left the GONE-1 mode pending");
        eq(ds.revertLeft, 9, "revertMode reset revertLeft");

        resetCalls();
        ds.pendingOut = "";
        ds.pendingPrev = "";
        ds.revertMode();
        eq(evalCommands().length, 0,
           "revertMode sent a request with no pending output or previous mode");
    }

    function checkCorrupt(ds) {
        var base = JSON.stringify(ds.displays);

        resetCalls();
        FileDisk.write(filePath, "{ not json");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, true, "malformed JSON did not mark the file corrupt");
        eq(JSON.stringify(ds.displays), base,
           "malformed JSON replaced the in-memory display state");
        eq(refreshCalls(), 1, "a corrupt load did not still refresh monitors");
        eq(evalCommands().length, 3,
           "a corrupt load did not still apply the current saved modes");

        var corruptText = FileDisk.read(filePath);
        var writes = FileDisk.writes.length;
        ds.save();
        eq(FileDisk.writes.length, writes,
           "save() overwrote a corrupt displays.json");
        eq(FileDisk.read(filePath), corruptText,
           "save() changed the corrupt file contents");

        Settings.patches = [];
        writes = FileDisk.writes.length;
        ds.setPrimary("BROKEN-PRIMARY");
        eq(ds.monitorPrimary, "BROKEN-PRIMARY",
           "setPrimary did not update monitorPrimary while corrupt");
        eq(ds.displays.primary, "BROKEN-PRIMARY",
           "setPrimary did not update the in-memory primary while corrupt");
        eq(Settings.patches.length, 1,
           "setPrimary did not patch dock.monitor while corrupt");
        eq(Settings.patches[0].section, "dock",
           "setPrimary patched the wrong settings section");
        eq(Settings.patches[0].values, { monitor: "BROKEN-PRIMARY" },
           "setPrimary patched the wrong dock.monitor value");
        eq(FileDisk.writes.length, writes,
           "setPrimary overwrote a corrupt displays.json");
        eq(FileDisk.read(filePath), corruptText,
           "setPrimary changed the corrupt file contents");

        writes = FileDisk.writes.length;
        resetCalls();
        ds.tryMode("DP-2", "1280x720@60.00");
        ds.keepMode();
        eq(ds.pendingOut, "", "keepMode left the pending output while corrupt");
        eq(ds.stateCorrupt, true, "keepMode cleared the corruption flag");
        eq(FileDisk.writes.length, writes,
           "keepMode overwrote a corrupt displays.json");
        eq(FileDisk.read(filePath), corruptText,
           "keepMode changed the corrupt file contents");
        eq(ds.displays.modes["DP-2"], "1280x720@60.00",
           "keepMode did not clear/update the in-memory state while corrupt");

        // A repaired file is not picked up without a reload. notify() gives a
        // rewrite that opted into watchChanges the same fileChanged event the
        // real FileView would send; the state must still wait for a reload.
        FileDisk.write(filePath, JSON.stringify(repairedFixture));
        FileDisk.notify(filePath);
        eq(ds.stateCorrupt, true,
           "an external write cleared stateCorrupt without a reload");
        eq(ds.displays.primary, "BROKEN-PRIMARY",
           "an external fileChanged replaced the display state");
        eq(ds.displays.modes["DP-2"], "1280x720@60.00",
           "an external fileChanged replaced the in-memory modes");
        eq(ds.monitorPrimary, "BROKEN-PRIMARY",
           "an external fileChanged replaced monitorPrimary");

        Settings.patches = [];
        resetCalls();
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, false, "a valid reload did not clear stateCorrupt");
        eq(ds.displays.primary, "eDP-1",
           "a repaired file did not replace the display object");
        eq(ds.monitorPrimary, "eDP-1",
           "a repaired file's primary was not installed");
        eq(refreshCalls(), 1, "a repaired reload did not refresh monitors");
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "800x600@60.00", position = "auto", scale = 1 })'],
           "a repaired reload did not apply its saved mode");
        eq(Settings.patches.length, 0,
           "a saved primary patched dock.monitor");

        // Arrays are not plain objects and must be treated as corrupt.
        FileDisk.write(filePath, "[]");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, true, "a JSON array was not treated as corrupt");
        eq(ds.displays.primary, "eDP-1",
           "a JSON array replaced the last good display state");
        eq(ds.monitorPrimary, "eDP-1",
           "a JSON array changed monitorPrimary");

        FileDisk.write(filePath, "null");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, true, "JSON null was not treated as corrupt");
        eq(ds.displays.primary, "eDP-1",
           "JSON null replaced the last good display state");

        FileDisk.write(filePath, "5");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, true, "a JSON number was not treated as corrupt");

        FileDisk.write(filePath, "{}");
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, false, "an empty object was treated as corrupt");
        eq(JSON.stringify(ds.displays), "{}",
           "an empty object was not installed as the display state");
        eq(ds.monitorPrimary, "eDP-1",
           "an empty primary changed monitorPrimary");

        // Missing file: load fails, state and file are untouched.
        FileDisk.remove(filePath);
        var before = JSON.stringify(ds.displays);
        var w = FileDisk.writes.length;
        var patches = Settings.patches.length;
        FileDisk.reload(filePath);
        eq(FileDisk.writes.length, w, "a missing file was written on load");
        eq(JSON.stringify(ds.displays), before,
           "a missing file replaced the display state");
        eq(ds.stateCorrupt, false, "a missing file was marked corrupt");
        eq(Settings.patches.length, patches,
           "a missing file patched settings");

        ds.save();
        eq(JSON.stringify(JSON.parse(FileDisk.read(filePath))), before,
           "save() after a failed load did not persist the current state");
    }

    function checkPrimary(ds) {
        FileDisk.write(filePath, JSON.stringify({
            primary: "",
            modes: { "DP-2": "preferred" },
            geometry: { "DP-2": { pos: "0x0", scale: 1 } }
        }));
        FileDisk.reload(filePath);
        eq(ds.stateCorrupt, false, "the primary fixture was marked corrupt");

        Settings.patches = [];
        var writes = FileDisk.writes.length;
        ds.setPrimary("DP-1");
        eq(ds.displays.primary, "DP-1", "setPrimary did not store the primary");
        eq(ds.monitorPrimary, "DP-1", "setPrimary did not update monitorPrimary");
        eq(Settings.patches.length, 1, "setPrimary did not patch dock.monitor");
        eq(Settings.patches[0].section, "dock",
           "setPrimary patched the wrong settings section");
        eq(Settings.patches[0].values, { monitor: "DP-1" },
           "setPrimary patched the wrong monitor value");
        eq(FileDisk.writes.length, writes + 1, "setPrimary did not save");
        var saved = JSON.parse(FileDisk.read(filePath));
        eq(saved.primary, "DP-1", "setPrimary did not persist the primary");
        eq(saved.modes, { "DP-2": "preferred" },
           "setPrimary dropped the stored modes");
        eq(saved.geometry, { "DP-2": { pos: "0x0", scale: 1 } },
           "setPrimary dropped the stored geometry");

        ds.setPrimary("");
        eq(ds.displays.primary, "", "setPrimary rejected an empty name");
        eq(ds.monitorPrimary, "", "setPrimary did not clear monitorPrimary");
        eq(Settings.patches.length, 2, "an empty primary was not patched");
        eq(Settings.patches[1].values, { monitor: "" },
           "an empty primary patched the wrong value");
        eq(JSON.parse(FileDisk.read(filePath)).primary, "",
           "an empty primary was not saved");

        ds.setPrimary("MISSING-1");
        eq(ds.displays.primary, "MISSING-1",
           "setPrimary rejected a nonexistent output name");
        eq(ds.monitorPrimary, "MISSING-1",
           "setPrimary did not accept a nonexistent output name");
        eq(Settings.patches.length, 3,
           "a nonexistent output name was not patched");
        eq(JSON.parse(FileDisk.read(filePath)).primary, "MISSING-1",
           "a nonexistent output name was not saved");
    }

    function checkSavedModes(ds) {
        var fixture = {
            primary: "DP-2",
            modes: {
                "DP-1": "1920x1080@60.00",
                "DP-2": "preferred",
                "DP-3": "current",
                "DP-4": "1024x768@60.00",
                "DP-5": "nope",
                "DP-6": " highrr "
            },
            geometry: {
                "DP-1": { pos: "0x0", scale: 1.5 },
                "DP-4": { pos: "bad", scale: 0 }
            }
        };
        FileDisk.write(filePath, JSON.stringify(fixture));
        FileDisk.reload(filePath);
        eq(ds.monitorPrimary, "DP-2",
           "a reload with saved modes did not install the primary");

        resetCalls();
        ds.applySavedModes();
        eq(evalCommands().length, 4,
           "an explicit applySavedModes applied the wrong number of modes");
        check(hasEval('eval hl.monitor({ output = "DP-1", mode = "1920x1080@60.00", position = "0x0", scale = 1.5 })'),
              "applySavedModes lost DP-1's stored geometry");
        check(hasEval('eval hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1 })'),
              "applySavedModes did not default DP-2's missing geometry");
        check(hasEval('eval hl.monitor({ output = "DP-4", mode = "1024x768@60.00", position = "auto", scale = 1 })'),
              "applySavedModes skipped an absent output or kept bad geometry");
        check(!hasEval('eval hl.monitor({ output = "DP-3", mode = "current", position = "auto", scale = 1 })'),
              "applySavedModes accepted the `current` keyword");
        check(!hasEval('eval hl.monitor({ output = "DP-5", mode = "nope", position = "auto", scale = 1 })'),
              "applySavedModes accepted a junk mode");
        check(hasEval('eval hl.monitor({ output = "DP-6", mode = "highrr", position = "auto", scale = 1 })'),
              "applySavedModes rejected the highrr keyword");
        eq(refreshCalls(), 1, "applySavedModes did not refresh once");
        eq(ds.monitorPrimary, "DP-2",
           "applySavedModes changed the stored primary");
    }

    function checkHotplug(ds) {
        var before = monitorNames(ds.monList);
        HyprlandRequest.monitors = [
            {
                name: "DP-2", description: "Side panel", width: 1920, height: 1080,
                refreshRate: 60, scale: 1, x: 0, y: 0,
                availableModes: ["1920x1080@60.00Hz"],
                transform: 1, disabled: false, serial: "SER-2"
            },
            {
                name: "NEW-1", description: "Hotplugged", width: 3840, height: 2160,
                refreshRate: 120, scale: 1.5, x: 1920, y: 0,
                availableModes: ["3840x2160@120.00Hz"],
                transform: 2, disabled: false, serial: "SER-4"
            }
        ];
        eq(monitorNames(ds.monList), before,
           "monList updated on a hotplug without an explicit refresh");

        ds.refresh();
        HyprlandRequest.flush();
        eq(monitorNames(ds.monList), ["DP-2", "NEW-1"],
           "refresh did not adopt the new monitor list/order");
        eq(ds.monList[1].width, 3840, "refresh lost NEW-1 width");
        eq(ds.monList[1].scale, 1.5, "refresh lost NEW-1 scale");
        eq(ds.monitorFor("DP-1"), null,
           "the old monitor is still in the refreshed snapshot");

        var snapshot = JSON.stringify(ds.monList);
        HyprlandRequest.monitorsReply = "{";
        ds.refresh();
        HyprlandRequest.flush();
        eq(JSON.stringify(ds.monList), snapshot,
           "a malformed monitors reply replaced the previous snapshot");
        HyprlandRequest.monitorsReply = "";

        HyprlandRequest.throwNext = true;
        ds.refresh();
        HyprlandRequest.flush();
        eq(JSON.stringify(ds.monList), snapshot,
           "a failing monitors request replaced the previous snapshot");
    }

    function checkCompositorEvents(ds) {
        HyprlandRequest.monitors = monitorFixture;
        FileDisk.write(filePath, JSON.stringify({
            primary: "DP-2",
            modes: { "DP-1": "2560x1440@144.00" },
            geometry: { "DP-1": { pos: "0x0", scale: 1.6 } }
        }));
        FileDisk.reload(filePath);
        HyprlandRequest.flush();
        TestClock.advance(700);
        HyprlandRequest.flush();
        resetCalls();

        // Reload re-applies saved rules after debounce when no preview is pending.
        Hyprland.rawEvent({ name: "configreloaded" });
        TestClock.advance(199);
        eq(evalCommands().length, 0, "configreloaded fired before debounce");
        TestClock.advance(1);
        HyprlandRequest.flush();
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "2560x1440@144.00", position = "0x0", scale = 1.6 })'],
           "configreloaded did not re-apply saved monitor scale");
        TestClock.advance(700);
        HyprlandRequest.flush();
        resetCalls();

        // Monitor hotplug re-applies saved rules too.
        Hyprland.rawEvent({ name: "monitoraddedv2" });
        TestClock.advance(200);
        HyprlandRequest.flush();
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "2560x1440@144.00", position = "0x0", scale = 1.6 })'],
           "monitoraddedv2 did not re-apply saved monitor scale");
        TestClock.advance(700);
        HyprlandRequest.flush();
        resetCalls();

        // Active preview must not be stomped by a compositor reload event.
        ds.tryScale("DP-1", 1.25);
        HyprlandRequest.flush();
        resetCalls();
        Hyprland.rawEvent({ name: "configreloaded" });
        TestClock.advance(200);
        HyprlandRequest.flush();
        eq(evalCommands().length, 0,
           "configreloaded stomped an active pending preview");
        eq(refreshCalls(), 1, "configreloaded during preview did not refresh");
        ds.revertMode();
        HyprlandRequest.flush();
        TestClock.advance(700);
        HyprlandRequest.flush();
        resetCalls();

        // Monitor removal triggers a delayed refresh without re-emitting rules.
        Hyprland.rawEvent({ name: "monitorremoved" });
        TestClock.advance(700);
        HyprlandRequest.flush();
        eq(evalCommands().length, 0, "monitorremoved re-emitted saved rules");
        eq(refreshCalls(), 1, "monitorremoved did not refresh monitors");
        resetCalls();

        // Missing displays.json on load still refreshes monList, and empty monList refreshes on demand.
        ds.monList = [];
        FileDisk.remove(filePath);
        FileDisk.reload(filePath);
        HyprlandRequest.flush();
        eq(ds.monList.length, 3, "loadFailed did not populate monList");

        ds.monList = [];
        resetCalls();
        ds.tryScale("DP-1", 1.25);
        eq(refreshCalls(), 1, "tryScale with empty monList did not trigger an async refresh");
        HyprlandRequest.flush();
        eq(ds.monList.length, 3, "async on-demand refresh did not populate monList");
        ds.tryScale("DP-1", 1.25);
        HyprlandRequest.flush();
        eq(ds.pendingOut, "DP-1", "tryScale after on-demand refresh did not start preview");
        ds.revertMode();
        HyprlandRequest.flush();
        TestClock.advance(700);
        HyprlandRequest.flush();
        resetCalls();

        // setScale applies immediately and persists without starting an auto-revert countdown.
        ds.revertLeft = 0;
        ds.setScale("DP-1", 2);
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "2560x1440@143.90", position = "1920x0", scale = 2 })'],
           "setScale did not apply the requested scale");
        eq(ds.pendingOut, "", "setScale started an auto-revert preview");
        eq(ds.revertLeft, 0, "setScale started a revert countdown");
        var persisted = JSON.parse(FileDisk.read(filePath));
        eq(persisted.geometry["DP-1"].scale, 2, "setScale did not persist scale to displays.json");
        eq(persisted.modes["DP-1"], "2560x1440@143.90", "setScale did not persist mode to displays.json");
        TestClock.advance(20000);
        eq(evalCommands().length, 1, "setScale reverted after 15 seconds");
        resetCalls();

        // setScale during an active mode preview on the same output stays in preview mode.
        ds.tryMode("DP-1", "1920x1080@60.00");
        resetCalls();
        ds.setScale("DP-1", 1.5);
        eq(ds.pendingOut, "DP-1", "setScale cleared an active mode preview");
        eq(ds.pendingScale, 1.5, "setScale did not update pendingScale during mode preview");
        eq(evalCommands(),
           ['eval hl.monitor({ output = "DP-1", mode = "1920x1080@60.00", position = "1920x0", scale = 1.5 })'],
           "setScale during mode preview did not keep pending mode");
        ds.revertMode();
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-display: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-display: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-display: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        setup();
        var ds = DisplayService;
        checkStartup(ds);
        checkPure(ds);
        checkApply(ds);
        checkPending(ds);
        checkKeep(ds);
        checkRevertBranches(ds);
        checkCorrupt(ds);
        checkPrimary(ds);
        checkSavedModes(ds);
        checkSparseSaveShape(ds);
        checkHotplug(ds);
        checkCompositorEvents(ds);
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-display: exception: " + e);
            Qt.exit(2);
        }
    }
}
