// Behaviour smoke for the real LerpSettings/SettingsFacade.qml.
//
// Run by settings-store.test.sh with the B5 fakes: recording Process/FileView
// doubles, a SettingsStore double (modeling D-Bus forwarding in read-only mode),
// and a fake `qs` on PATH. Proves SettingsFacade delegates directly to
// SettingsStore with zero OS subprocesses, converts nested structures safely,
// surfaces D-Bus/store write failures, and preserves glassMode reactivity.
import QtQuick
import Quickshell
import Quickshell.Io
import SettingsCore
import B5Env
import "../app" as App
import "B5Assert.js" as B5

Item {
    id: smoke
    visible: false
    width: 1
    height: 1

    property int checks: 0
    property var failures: []
    property var steps: []
    property int stepIndex: 0
    property string observedGlass: App.SettingsFacade.glassMode()
    property int barNotifies: 0
    property int dockNotifies: 0

    Connections {
        target: App.SettingsFacade
        function onBarChanged() { smoke.barNotifies++; }
        function onDockChanged() { smoke.dockNotifies++; }
    }

    function check(condition, message) { B5.check(smoke, condition, message); }
    function eq(actual, expected, message) { B5.eq(smoke, actual, expected, message); }

    function facade() { return App.SettingsFacade; }
    function step(fn) { steps.push(fn); }

    function beginCase() {
        SettingsStore.resetFixture();
        SettingsStore.seed("bar", "showSeconds", false);
        SettingsStore.seed("dock", "iconSize", 48);
        SettingsStore.seedOverlay("dock", "DP-1", ({ iconSize: 60, _screen: "DP-1", _overlay: true }));
        var f = smoke.facade();
        f.writeError = "";
        B5Procs.reset();
    }

    function buildSurface() {
        step(function () {
            beginCase();
            var f = smoke.facade();
            eq(f.glassTintChoices,
               ["#17171a", "#f7f7f9", "#0a84ff", "#5e5ce6", "#bf5af2",
                "#ff375f", "#ff9f0a", "#ffd60a", "#30d158", "#64d2ff"],
               "the tint list or its order changed");
            eq(f.writeError, "", "writeError does not start empty");
            check(Array.isArray(f.glassTintChoices), "glassTintChoices is not an array");
            check(typeof f.configHome === "string", "configHome is not a string");
            check(typeof f.path === "string", "path is not a string");
            check(typeof f.ready === "boolean", "ready is not a bool");
            check(typeof f.generation === "number", "generation is not an int");
            check(typeof f.writeError === "string", "writeError is not a string");
            check(typeof f.writer === "undefined", "facade should not instantiate a subprocess writer");
            check(typeof f.writeQueue === "undefined", "facade should not carry a subprocess writeQueue");
            eq(B5Procs.processes.length, 0, "the facade created a Process");
            eq(B5Files.views, [], "the facade created a FileView");
            eq(f.configHome, SettingsStore.configHome, "configHome is not forwarded");
            eq(f.path, SettingsStore.path, "path is not forwarded");
            eq(f.ready, true, "ready is not forwarded");
            eq(SettingsStore.totalMutations, 0, "reading the surface called a store mutator");
            eq(f.generation, SettingsStore.generation, "generation is not forwarded");
            eq(f.appearance, SettingsStore.appearance, "appearance is not forwarded");
            eq(f.glass, SettingsStore.glass, "glass is not forwarded");
            eq(f.bar, SettingsStore.bar, "bar is not forwarded");
            eq(f.input, SettingsStore.input, "input is not forwarded");
            eq(f.power, SettingsStore.power, "power is not forwarded");
            eq(f.notifications, SettingsStore.notifications, "notifications is not forwarded");
            eq(f.spotlight, SettingsStore.spotlight, "spotlight is not forwarded");
            eq(f.system, SettingsStore.system, "system is not forwarded");
            eq(f.dock, SettingsStore.dock, "dock is not forwarded");
            eq(f.widgets, SettingsStore.widgets, "widgets is not forwarded");
            eq(f.tokens, SettingsStore.tokens, "tokens is not forwarded");
            eq(f.plugins, SettingsStore.plugins, "plugins is not forwarded");
            eq(f.titlebars, SettingsStore.titlebars, "titlebars is not forwarded");
            eq(f.diagnostics, [], "diagnostics is not forwarded");
            check(typeof f.glassLiquidOn === "undefined", "the app facade grew glassLiquidOn");
            check(typeof f.glassFrostOn === "undefined", "the app facade grew glassFrostOn");
            check(typeof f.screenChanged === "undefined", "the app facade exposed screenChanged");
        });
        step(function () {
            var f = smoke.facade();
            eq(f.defaults("bar"), SettingsStore.defaultsMap.bar, "defaults(section) is not forwarded");
            eq(f.defaultsAppearance(), SettingsStore.defaultsMap.appearance, "defaultsAppearance is not forwarded");
            eq(f.defaultsBar(), SettingsStore.defaultsMap.bar, "defaultsBar is not forwarded");
            eq(f.defaultsInput(), SettingsStore.defaultsMap.input, "defaultsInput is not forwarded");
            eq(f.defaultsPower(), SettingsStore.defaultsMap.power, "defaultsPower is not forwarded");
            eq(f.defaultsNotifications(), SettingsStore.defaultsMap.notifications, "defaultsNotifications is not forwarded");
            eq(f.defaultsSpotlight(), SettingsStore.defaultsMap.spotlight, "defaultsSpotlight is not forwarded");
            eq(f.defaultsSystem(), SettingsStore.defaultsMap.system, "defaultsSystem is not forwarded");
            eq(f.defaultsDock(), SettingsStore.defaultsMap.dock, "defaultsDock is not forwarded");
            eq(f.defaultGlass(), SettingsStore.defaultsMap.glass, "defaultGlass is not forwarded");
            eq(f.defaultsWidgets(), SettingsStore.defaultsMap.widgets, "defaultsWidgets is not forwarded");
            eq(f.defaultsTitlebars(), SettingsStore.defaultsMap.titlebars, "defaultsTitlebars is not forwarded");
            eq(f.defaultsPlugins(), SettingsStore.defaultsMap.plugins, "defaultsPlugins is not forwarded");
            eq(f.defaultTokens(), SettingsStore.defaultsMap.tokens, "defaultTokens is not forwarded");
            SettingsStore.seed("bar", "showSeconds", true);
            eq(f.get("bar", "showSeconds"), true, "get does not read the store");
            eq(f.get("bar", "absent"), undefined, "get invented a missing value");
            eq(f.forScreen("dock", "DP-1"), SettingsStore.overlays.dock["DP-1"],
               "forScreen does not forward the overlay snapshot");
            eq(f.forScreen("dock", "DP-9"),
               ({ _globalOnly: [], _screen: "DP-9", _overlay: false }),
               "forScreen metadata is wrong");
            var before = SettingsStore.generation;
            eq(f.reload(), true, "reload did not return the store result");
            eq(SettingsStore.reloadCalls, 1, "reload was not called exactly once");
            eq(SettingsStore.generation, before + 1, "reload did not bump generation");
            eq(B5Procs.processes.length, 0, "reload created a process");
            eq(SettingsStore.mutatorCalls, [], "a read called a store mutator");
        });
    }

    function buildWrites() {
        step(function () {
            beginCase();
            var f = smoke.facade();
            eq(f.set("bar", "showSeconds", true), true, "set(bool) failed");
            eq(f.set("bar", "name", "a b\"c\nd"), true, "set(string) failed");
            eq(f.set("num", "zero", 0), true, "set(0) failed");
            eq(f.set("num", "neg", -1.5), true, "set(-1.5) failed");
            eq(f.set("num", "nil", null), true, "set(null) failed");
            eq(f.set("num", "false", false), true, "set(false) failed");
            eq(f.set("obj", "nested", ({ a: 1, b: [true, null], c: { d: "x y" } })), true, "set(object) failed");
            eq(f.set("obj", "array", [1, "two", false]), true, "set(array) failed");
            eq(SettingsStore.mutatorCalls.length, 8, "not all set() calls reached SettingsStore");
            eq(SettingsStore.mutatorCalls[0], ["set", "bar", "showSeconds", true], "first set args wrong");
            eq(SettingsStore.mutatorCalls[1], ["set", "bar", "name", "a b\"c\nd"], "string set args wrong");
            eq(SettingsStore.mutatorCalls[2], ["set", "num", "zero", 0], "zero set args wrong");
            eq(SettingsStore.mutatorCalls[3], ["set", "num", "neg", -1.5], "negative set args wrong");
            eq(SettingsStore.mutatorCalls[4], ["set", "num", "nil", null], "null set args wrong");
            eq(SettingsStore.mutatorCalls[5], ["set", "num", "false", false], "false set args wrong");
            eq(SettingsStore.mutatorCalls[6], ["set", "obj", "nested", ({ a: 1, b: [true, null], c: { d: "x y" } })],
               "nested object set args wrong");
            eq(SettingsStore.mutatorCalls[7], ["set", "obj", "array", [1, "two", false]], "array set args wrong");
            eq(f.writeError, "", "successful sets populated writeError");
            eq(B5Procs.processes.length, 0, "set spawned a subprocess");
        });
        step(function () {
            beginCase();
            var f = smoke.facade();
            eq(f.set("bar", "undef", undefined), false, "set(undefined) was accepted");
            eq(f.setForScreen("dock", "DP-1", "iconSize", undefined), false, "setForScreen(undefined) was accepted");
            eq(f.patch("dock", ({})), false, "patch(empty) was accepted");
            eq(f.patch("dock", []), false, "patch(array) was accepted");
            eq(f.patch("dock", "text"), false, "patch(string) was accepted");
            eq(f.patch("dock", 7), false, "patch(number) was accepted");
            eq(f.patch("dock", null), false, "patch(null) was accepted");
            eq(f.patchBatch(({})), false, "patchBatch(empty) was accepted");
            eq(f.patchBatch([]), false, "patchBatch(array) was accepted");
            eq(f.patchBatch(null), false, "patchBatch(null) was accepted");
            eq(SettingsStore.mutatorCalls.length, 0, "invalid calls reached SettingsStore");
            eq(f.writeError, "", "invalid local argument set writeError");
        });
        step(function () {
            beginCase();
            var f = smoke.facade();
            eq(f.patch("dock", ({ iconSize: 64 })), true, "patch(object) failed");
            eq(f.patchBatch(({ bar: { showDate: false }, dock: { margin: 8 } })), true, "patchBatch failed");
            eq(f.reset("dock"), true, "reset failed");
            eq(f.setForScreen("dock", "DP-1", "iconSize", 64), true, "setForScreen failed");
            f.flush();
            eq(SettingsStore.mutatorCalls.length, 5, "expected 5 mutator calls");
            eq(SettingsStore.mutatorCalls[0], ["patch", "dock", ({ iconSize: 64 })], "patch args wrong");
            eq(SettingsStore.mutatorCalls[1], ["patchBatch", ({ bar: { showDate: false }, dock: { margin: 8 } })],
               "patchBatch args wrong");
            eq(SettingsStore.mutatorCalls[2], ["reset", "dock"], "reset args wrong");
            eq(SettingsStore.mutatorCalls[3], ["setForScreen", "dock", "DP-1", "iconSize", 64],
               "setForScreen args wrong");
            eq(SettingsStore.mutatorCalls[4], ["flush"], "flush args wrong");
            eq(f.writeError, "", "valid mutations set writeError");
            eq(B5Procs.processes.length, 0, "mutations spawned a subprocess");
        });
    }

    function buildErrors() {
        step(function () {
            beginCase();
            var f = smoke.facade();
            SettingsStore.writeOk = false;
            eq(f.set("bar", "showSeconds", true), false, "failed set returned true");
            eq(f.writeError, "shell-unavailable", "failed set did not set writeError");

            f.writeError = "";
            eq(f.patch("dock", ({ iconSize: 50 })), false, "failed patch returned true");
            eq(f.writeError, "shell-unavailable", "failed patch did not set writeError");

            f.writeError = "";
            eq(f.patchBatch(({ bar: { showDate: true } })), false, "failed patchBatch returned true");
            eq(f.writeError, "shell-unavailable", "failed patchBatch did not set writeError");

            f.writeError = "";
            eq(f.reset("dock"), false, "failed reset returned true");
            eq(f.writeError, "shell-unavailable", "failed reset did not set writeError");

            f.writeError = "";
            eq(f.setForScreen("dock", "DP-1", "iconSize", 60), false, "failed setForScreen returned true");
            eq(f.writeError, "shell-unavailable", "failed setForScreen did not set writeError");

            // Invalid call must not clear an existing error.
            eq(f.set("bar", "x", undefined), false, "set(undefined) was accepted");
            eq(f.writeError, "shell-unavailable", "set(undefined) cleared an existing writeError");

            // A subsequent successful write clears writeError.
            SettingsStore.writeOk = true;
            eq(f.set("bar", "showSeconds", false), true, "recovery set failed");
            eq(f.writeError, "", "recovery set did not clear writeError");

            // Unrelated diagnostics do not set writeError; dbus.call diagnostics do.
            SettingsStore.pushDiagnostic("config.parse", "/tmp/config.json", "warn");
            eq(f.writeError, "", "unrelated diagnostic set writeError");
            SettingsStore.pushDiagnostic("dbus.call", "Set", "ServiceUnknown");
            eq(f.writeError, "shell-unavailable", "dbus.call diagnostic did not set writeError");

            // A new successful write clears the diagnostic error.
            eq(f.set("bar", "showDate", true), true, "write after dbus error failed");
            eq(f.writeError, "", "write after dbus error did not clear writeError");
        });
    }

    function buildReactivity() {
        step(function () {
            beginCase();
            var f = smoke.facade();
            var arr = f.toJs([1, { a: [2, 3] }, "ok"]);
            check(Array.isArray(arr), "toJs did not preserve array");
            check(Array.isArray(arr[1].a), "toJs did not preserve nested array");
            eq(arr, [1, { a: [2, 3] }, "ok"], "toJs altered nested values");
            eq(f.toJs(null), null, "toJs(null) wrong");
            eq(f.toJs(undefined), undefined, "toJs(undefined) wrong");
            eq(f.toJs(42), 42, "toJs(42) wrong");
            eq(f.toJs("hi"), "hi", "toJs(string) wrong");

            smoke.barNotifies = 0;
            smoke.dockNotifies = 0;
            SettingsStore.bar = ({ barHeight: 32, barWidgets: ["wifi", "clock"] });
            eq(smoke.barNotifies, 1, "bar change did not notify bar once");
            eq(smoke.dockNotifies, 0, "bar change spuriously notified dock");
            eq(f.bar.barHeight, 32, "bar property did not reflect new value");
            check(Array.isArray(f.bar.barWidgets), "bar array was not converted to JS array");

            SettingsStore.dock = ({ iconSize: 60 });
            eq(smoke.dockNotifies, 1, "dock change did not notify dock once");
            eq(smoke.barNotifies, 1, "dock change spuriously notified bar");
            eq(f.dock.iconSize, 60, "dock property did not reflect new value");
        });
    }

    function buildGlass() {
        step(function () {
            var f = smoke.facade();
            eq(f.resolveGlassMode(null, "full"), "none", "null glass is not none");
            eq(f.resolveGlassMode(undefined, "full"), "none", "undefined glass is not none");
            eq(f.resolveGlassMode(({ enabled: false }), "full"), "none", "enabled:false is not none");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: false }), "full"), "none",
               "blurEnabled:false is not none");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true, reduceTransparency: true }), "full"),
               "frost", "reduceTransparency did not downgrade to frost");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true, style: "liquid" }), "lite"),
               "frost", "the lite profile did not downgrade to frost");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true, style: "frost" }), "full"),
               "frost", "style frost did not resolve to frost");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true, style: "unknown" }), "full"),
               "liquid", "an unknown style is not liquid");
            eq(f.resolveGlassMode(({}), "full"), "liquid", "empty glass is not liquid");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true }), undefined), "liquid",
               "a missing profile is not full/liquid");
            eq(f.resolveGlassMode(({ enabled: true, blurEnabled: true }), "full"), "liquid",
               "the full profile is not liquid");
        });
        step(function () {
            beginCase();
            var f = smoke.facade();
            SettingsStore.glass = ({ enabled: true, blurEnabled: true, style: "liquid" });
            SettingsStore.bar = ({ profile: "full" });
            eq(f.glassMode(), "liquid", "glassMode ignored the full profile");
            check(f.glassBlurOn(), "glassBlurOn is false for a liquid material");
            SettingsStore.bar = ({ profile: "lite" });
            eq(f.glassMode(), "frost", "glassMode ignored the lite profile");
            check(f.glassBlurOn(), "glassBlurOn is false for a frost material");
            SettingsStore.bar = ({ profile: "full" });
            SettingsStore.glass = ({ enabled: true, blurEnabled: false, style: "liquid" });
            eq(f.glassMode(), "none", "glassMode ignored blurEnabled:false");
            check(!f.glassBlurOn(), "glassBlurOn is true with blur disabled");
            SettingsStore.glass = ({ enabled: false, blurEnabled: true, style: "liquid" });
            eq(f.glassMode(), "none", "glassMode ignored enabled:false");
            check(!f.glassBlurOn(), "glassBlurOn is true with glass disabled");
            SettingsStore.glass = ({ enabled: true, blurEnabled: true, reduceTransparency: true });
            eq(f.glassMode(), "frost", "glassMode ignored reduceTransparency");
            check(f.glassBlurOn(), "glassBlurOn is false for accessibility frost");
            SettingsStore.bar = null;
            SettingsStore.glass = ({ enabled: true, blurEnabled: true, style: "liquid" });
            eq(f.glassMode(), "liquid", "missing bar did not default the profile to full");
            SettingsStore.glass = null;
            eq(f.glassMode(), "none", "glassMode(null glass) is not none");
            SettingsStore.glass = ({});
            eq(f.glassMode(), "liquid", "glassMode(empty glass) is not liquid");
            SettingsStore.bar = ({});
            SettingsStore.glass = ({ enabled: true, blurEnabled: true, style: "frost" });
            eq(f.glassMode(), "frost", "glassMode ignored style frost");
            SettingsStore.bar = ({ profile: "full" });
        });
        step(function () {
            beginCase();
            SettingsStore.glass = ({ enabled: true, blurEnabled: true, style: "liquid" });
            SettingsStore.bar = ({ profile: "full" });
        });
        step(function () {
            eq(observedGlass, "liquid", "the glass binding did not start at liquid");
            SettingsStore.bar.profile = "lite";
            SettingsStore.bumpGeneration();
        });
        step(function () {
            eq(observedGlass, "frost",
               "the glass binding did not re-evaluate after an in-place change plus a generation bump");
        });
    }

    function build() {
        buildSurface();
        buildWrites();
        buildErrors();
        buildReactivity();
        buildGlass();
        step(function () {
            eq(B5Procs.processes.length, 0, "SettingsFacade created a subprocess");
            eq(B5Files.views, [], "the facade created a FileView");
            eq(B5Files.writes, [], "the facade wrote through a FileView");
        });
    }

    function finishRun() {
        if (failures.length > 0) {
            console.error("settings-facade: FAIL " + failures.length + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("settings-facade: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("settings-facade: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function runStep() {
        if (failures.length > 0) {
            finishRun();
            return;
        }
        if (stepIndex >= steps.length) {
            finishRun();
            return;
        }
        var fn = steps[stepIndex++];
        try {
            fn();
        } catch (e) {
            failures.push("exception in step " + stepIndex + ": " + e);
        }
        if (failures.length > 0) {
            finishRun();
            return;
        }
        stepTimer.restart();
    }

    Timer {
        id: stepTimer
        interval: 1
        repeat: false
        onTriggered: smoke.runStep()
    }

    Component.onCompleted: {
        try {
            SettingsStore.resetFixture();
            build();
            stepTimer.start();
        } catch (e) {
            console.error("settings-facade: exception: " + e);
            Qt.exit(2);
        }
    }
}
