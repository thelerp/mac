// Offscreen behavioural harness for SettingsContext.qml (B5 / §7.2).
//
// settings-nav.test.sh copies the real context into four temporary trees so version
// loading can be exercised with a non-empty, empty, missing and
// space-containing path. The context talks to recording fake store/bar/router
// objects and a read-only FileView stub; no shell process is started.
import QtQuick
import Quickshell
import LerpB5Probe 1.0

Item {
    id: host
    width: 800
    height: 600
    visible: false

    property var contextComponents: ({})
    property var owned: []
    property int testIndex: 0
    property string currentTest: ""
    property bool testActive: false
    property bool bootPending: true
    property int checks: 0
    property var failures: []
    property int exitCode: 0

    property var waitPredicate: null
    property var waitCallback: null
    property string waitLabel: ""
    property int waitTicks: 0
    property int waitLimit: 300

    property var testNames: [
        "surface", "allow-lists", "store-replacement", "per-screen-titlebar",
        "return-values", "reset-all", "version", "face", "plugin-data",
        "theme-ipc", "router-facade", "no-file-io"
    ]

    property var tests: [
        testSurface, testAllowLists, testStoreReplacement, testPerScreenTitlebar,
        testReturnValues, testResetAll, testVersion, testFace, testPluginData,
        testThemeIpc, testRouterFacade, testNoFileIo
    ]

    Component { id: storeComponent; FakeStore {} }
    Component { id: barComponent; FakeBar {} }
    Component { id: routerComponent; FakeRouter {} }
    Component { id: plainComponent; QtObject {} }

    Timer {
        id: poll
        interval: 10
        repeat: true
        running: false
        onTriggered: host.pollTick()
    }

    Timer {
        id: cleanupTimer
        interval: 40
        repeat: false
        onTriggered: host.runNext()
    }

    Timer {
        id: exitTimer
        interval: 80
        repeat: false
        onTriggered: Qt.exit(host.exitCode)
    }

    Timer {
        id: bootTimer
        interval: 20
        repeat: true
        running: bootPending
        onTriggered: host.bootTick()
    }

    function show(value) {
        try { return JSON.stringify(value); }
        catch (e) { return String(value); }
    }

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(currentTest + ": " + message);
    }

    function eq(actual, expected, message) {
        checks++;
        if (actual !== expected)
            failures.push(currentTest + ": " + message + " | expected " + show(expected) + " | got " + show(actual));
    }

    function jeq(actual, expected, message) {
        eq(JSON.stringify(actual), JSON.stringify(expected), message);
    }

    function fail(message) {
        failures.push(currentTest + ": " + message);
    }

    function own(object) {
        if (object) owned.push(object);
        return object;
    }

    function makeStore(props) {
        return own(storeComponent.createObject(host, props ? props : {}));
    }

    function makeBar(props) {
        return own(barComponent.createObject(host, props ? props : {}));
    }

    function makeRouter(props) {
        return own(routerComponent.createObject(host, props ? props : {}));
    }

    function makePlain(props) {
        return own(plainComponent.createObject(host, props ? props : {}));
    }

    function makeCtx(key, props) {
        var component = contextComponents[key];
        if (!component || component.status !== Component.Ready) {
            fail("context component " + key + " is not ready");
            return null;
        }
        var object = component.createObject(host, props ? props : {});
        if (!object) {
            fail("context component " + key + " createObject failed");
            return null;
        }
        return own(object);
    }

    function calls(name) {
        var out = [];
        for (var i = 0; i < Probe.calls.length; i++)
            if (Probe.calls[i].name === name) out.push(JSON.parse(Probe.calls[i].args));
        return out;
    }

    function callNames() {
        var out = [];
        for (var i = 0; i < Probe.calls.length; i++) out.push(Probe.calls[i].name);
        return out;
    }

    function resetCalls() {
        Probe.calls = [];
    }

    function waitFor(predicate, label, done) {
        waitPredicate = predicate;
        waitCallback = done;
        waitLabel = label;
        waitTicks = 0;
        poll.start();
        pollTick();
    }

    function waitMs(ms, done) {
        var until = Date.now() + ms;
        waitFor(function () { return Date.now() >= until; }, ms + "ms", done);
    }

    function pollTick() {
        if (!waitPredicate) return;
        waitTicks++;
        var ok = false;
        try {
            ok = waitPredicate();
        } catch (e) {
            fail("wait predicate threw: " + e);
        }
        if (ok) {
            var callback = waitCallback;
            waitPredicate = null;
            waitCallback = null;
            poll.stop();
            callback();
            return;
        }
        if (waitTicks > waitLimit) {
            var timedOut = waitCallback;
            waitPredicate = null;
            waitCallback = null;
            poll.stop();
            fail("timeout waiting for " + waitLabel);
            timedOut();
        }
    }

    function endTest() {
        if (!testActive) return;
        testActive = false;
        for (var i = owned.length - 1; i >= 0; i--) {
            if (owned[i]) owned[i].destroy();
        }
        owned = [];
        cleanupTimer.start();
    }

    function bootTick() {
        if (!contextComponents.normal) {
            contextComponents.normal = Qt.createComponent("LerpSettings/settings/SettingsContext.qml");
            contextComponents.empty = Qt.createComponent("empty/LerpSettings/settings/SettingsContext.qml");
            contextComponents.missing = Qt.createComponent("missing/LerpSettings/settings/SettingsContext.qml");
            contextComponents.spaced = Qt.createComponent("space dir/LerpSettings/settings/SettingsContext.qml");
        }
        var ready = 0;
        for (var key in contextComponents) {
            var component = contextComponents[key];
            if (component.status === Component.Error) {
                bootPending = false;
                bootTimer.stop();
                fail("SettingsContext (" + key + ") did not compile: " + component.errorString());
                finish();
                return;
            }
            if (component.status === Component.Ready) ready++;
        }
        if (ready === 4) {
            bootPending = false;
            bootTimer.stop();
            runNext();
        }
    }

    function runNext() {
        Probe.reset();
        if (testIndex >= testNames.length) {
            finish();
            return;
        }
        currentTest = testNames[testIndex];
        var fn = tests[testIndex];
        testIndex++;
        testActive = true;
        try {
            fn(endTest);
        } catch (e) {
            fail("test threw: " + e);
            endTest();
        }
    }

    function finish() {
        for (var i = owned.length - 1; i >= 0; i--) {
            if (owned[i]) owned[i].destroy();
        }
        owned = [];
        if (failures.length > 0) {
            for (var j = 0; j < failures.length; j++) console.error("settings-nav-context: FAIL " + failures[j]);
            console.log("settings-nav-context: " + checks + " checks, " + failures.length + " failed");
            exitCode = 1;
        } else {
            console.log("settings-nav-context: PASS " + checks + " checks");
            exitCode = 0;
        }
        exitTimer.start();
    }

    function testSurface(done) {
        var store = makeStore();
        var bar = makeBar();
        var dock = makePlain();
        var router = makeRouter();
        var ctx = makeCtx("normal", {
            store: store, sourceBar: bar, sourceDock: dock,
            router: router
        });
        eq(ctx.sourceBar, bar, "sourceBar is exposed");
        eq(ctx.sourceDock, dock, "sourceDock is exposed");
        eq(ctx.router, router, "router is exposed");
        eq(ctx.store, store, "store is exposed");
        check(ctx.bar !== null, "bar model exists");
        eq(ctx.bar.target, bar, "bar model targets sourceBar");
        check(ctx.dock !== null, "dock model exists");
        eq(ctx.dock.target, dock, "dock model targets sourceDock");
        eq(ctx.settings, store, "settings is the raw store");
        eq(ctx.configDir, store.configHome + "/lerp", "configDir appends /lerp");
        eq(ctx.faceVersion, 0, "faceVersion starts at 0");
        eq(ctx.routeId, "alpha", "routeId follows the router");
        eq(typeof ctx.push, "function", "push is a function");
        eq(typeof ctx.pop, "function", "pop is a function");
        eq(typeof ctx.bumpFace, "function", "bumpFace is a function");
        eq(typeof ctx.setBar, "function", "setBar is a function");
        eq(typeof ctx.setDock, "function", "setDock is a function");
        eq(typeof ctx.setDockForScreen, "function", "setDockForScreen is a function");
        eq(typeof ctx.setTitlebars, "function", "setTitlebars is a function");
        eq(typeof ctx.resetAll, "function", "resetAll is a function");
        eq(typeof ctx.setPluginEnabled, "function", "setPluginEnabled is a function");
        eq(typeof ctx.setPluginTheme, "function", "setPluginTheme is a function");
        var absent = ["back", "forward", "openSearch", "closeSearch", "canBack", "canForward",
                      "route", "routeProps", "searchQuery"];
        for (var i = 0; i < absent.length; i++)
            eq(typeof ctx[absent[i]], "undefined", "context must not expose " + absent[i]);

        var empty = makeCtx("normal", {});
        eq(empty.sourceBar, null, "missing sourceBar is null");
        check(empty.bar !== null, "bar model exists with a null source");
        eq(empty.bar.target, null, "bar model has a null target");
        eq(empty.bar.icons.length, 0, "bar model is readable with a null target");
        check(empty.dock !== null, "dock model exists with a null source");
        eq(empty.dock.target, null, "dock model has a null target");
        eq(empty.settings, null, "missing store is null");
        eq(empty.configDir, "", "configDir is empty without a store");
        eq(empty.plugins.length, 0, "plugins is empty without a bar");
        eq(empty.pluginThemes.length, 0, "pluginThemes is empty without a bar");
        eq(empty.pluginTheme, "", "pluginTheme is empty without a store");
        eq(empty.pluginsGeneration, 0, "pluginsGeneration is 0 without a store");
        eq(Object.keys(empty.barKeys).length, 0, "barKeys is empty without a store");
        eq(Object.keys(empty.dockKeys).length, 0, "dockKeys is empty without a store");
        eq(Object.keys(empty.titlebarKeys).length, 0, "titlebarKeys is empty without a store");
        eq(empty.routeId, "", "routeId is empty without a router");
        eq(empty.push("alpha"), false, "push without a router is false");
        eq(empty.pop(), false, "pop without a router is false");
        empty.resetAll();
        empty.setBar("clock", true);
        empty.setDock("iconSize", 48);
        empty.setDockForScreen("DP-1", "iconSize", 48);
        empty.setTitlebars("hidden", true);
        empty.setPluginEnabled("a.b", true);
        eq(empty.faceVersion, 0, "null inputs do not change faceVersion");
        done();
    }

    function testAllowLists(done) {
        var store = makeStore();
        var bar = makeBar();
        var ctx = makeCtx("normal", { store: store, sourceBar: bar });
        eq(ctx.barKeys.clock, true, "barKeys contains a bar default");
        eq(ctx.barKeys.showSeconds, true, "barKeys contains every bar default");
        eq(Object.keys(ctx.barKeys).length, 2, "barKeys has exactly the defaults keys");
        eq(ctx.dockKeys.iconSize, true, "dockKeys contains a dock default");
        eq(Object.keys(ctx.dockKeys).length, 2, "dockKeys has exactly the defaults keys");
        eq(ctx.titlebarKeys.hidden, true, "titlebarKeys contains a titlebar default");
        eq(Object.keys(ctx.titlebarKeys).length, 2, "titlebarKeys has exactly the defaults keys");

        resetCalls();
        ctx.setBar("clock", false);
        var set = calls("set");
        eq(set.length, 1, "known bar key reaches the store");
        jeq(set[0], ["bar", "clock", false], "setBar uses the bar section and exact value");
        ctx.setBar("not-a-key", true);
        ctx.setBar("", true);
        ctx.setBar(42, true);
        ctx.setBar(null, true);
        eq(calls("set").length, 1, "unknown, empty, non-string and null keys never reach the store");
        var value = { nested: 1 };
        ctx.setBar("showSeconds", value);
        eq(calls("set").length, 2, "known key with an object value is passed through");
        jeq(calls("set")[1], ["bar", "showSeconds", { nested: 1 }], "setBar does not pre-validate the value");
        store.setResult = false;
        eq(ctx.setBar("clock", true), undefined, "a store rejection is not surfaced");
        eq(calls("set").length, 3, "a store rejection still attempts the write");

        resetCalls();
        ctx.setDock("magnification", false);
        jeq(calls("set")[0], ["dock", "magnification", false], "setDock uses the dock section");
        ctx.setDock("missing", true);
        eq(calls("set").length, 1, "unknown dock keys never reach the store");
        ctx.setTitlebars("hidden", true);
        jeq(calls("set")[1], ["titlebars", "hidden", true], "setTitlebars uses the titlebars section");
        ctx.setTitlebars("missing", true);
        eq(calls("set").length, 2, "unknown titlebar keys never reach the store");

        // Historical HEAD defect (pre-fix): _knownKey used `key in map`, so
        // Object.prototype names such as "toString" were accepted as schema
        // keys and reached the store. The fixed contract is own-property
        // membership; these assertions now run by default.
        resetCalls();
        ctx.setBar("toString", 1);
        eq(calls("set").length, 0, "inherited Object prototype names are not bar keys");
        ctx.setDock("toString", 1);
        ctx.setTitlebars("toString", 1);
        ctx.setDockForScreen("DP-1", "toString", 1);
        eq(calls("set").length + calls("setForScreen").length, 0,
            "every guarded setter rejects inherited Object prototype names");

        var bare = makeCtx("normal", {});
        resetCalls();
        bare.setBar("clock", true);
        bare.setDock("iconSize", 48);
        bare.setDockForScreen("DP-1", "iconSize", 48);
        bare.setTitlebars("hidden", true);
        eq(Probe.calls.length, 0, "guarded setters are silent without a store");
        done();
    }

    function testStoreReplacement(done) {
        var store = makeStore();
        var ctx = makeCtx("normal", { store: store });
        eq(ctx.barKeys.clock, true, "initial store contributes bar keys");
        var store2 = makeStore();
        store2.barDefaults = { newBar: true };
        store2.dockDefaults = { newDock: true };
        store2.titlebarDefaults = { newTitlebar: true };
        ctx.store = store2;
        waitFor(function () { return ctx.barKeys.newBar === true; }, "store replacement", function () {
            eq(ctx.barKeys.clock, undefined, "an old bar key becomes unwritable after replacement");
            eq(ctx.dockKeys.newDock, true, "dockKeys is recomputed");
            eq(ctx.titlebarKeys.newTitlebar, true, "titlebarKeys is recomputed");
            resetCalls();
            ctx.setBar("clock", true);
            eq(calls("set").length, 0, "a key removed from the new defaults never reaches the store");
            ctx.setBar("newBar", true);
            jeq(calls("set")[0], ["bar", "newBar", true], "a key from the new defaults writes");

            store2.barDefaults.extra = true;
            store2.generation = 2;
            waitMs(60, function () {
                eq(ctx.barKeys.extra, undefined, "a generation change alone does not re-read the defaults");
                resetCalls();
                ctx.setBar("extra", true);
                eq(calls("set").length, 0, "a key added without store replacement never reaches the store");

                ctx.store = null;
                waitMs(40, function () {
                    eq(Object.keys(ctx.barKeys).length, 0, "removing the store empties barKeys");
                    resetCalls();
                    ctx.setBar("newBar", true);
                    eq(Probe.calls.length, 0, "no store means no bar write");
                    done();
                });
            });
        });
    }

    function testPerScreenTitlebar(done) {
        var store = makeStore();
        var ctx = makeCtx("normal", { store: store });
        resetCalls();
        ctx.setDockForScreen("DP-1", "iconSize", 60);
        var perScreen = calls("setForScreen");
        eq(perScreen.length, 1, "a valid per-screen dock write reaches the store");
        jeq(perScreen[0], ["dock", "DP-1", "iconSize", 60], "screen name and key are passed raw");
        ctx.setDockForScreen("", "iconSize", 60);
        ctx.setDockForScreen(42, "iconSize", 60);
        ctx.setDockForScreen(null, "iconSize", 60);
        eq(calls("setForScreen").length, 1, "empty and non-string screen names are silent");
        ctx.setDockForScreen("DP-1", "not-a-key", 60);
        eq(calls("setForScreen").length, 1, "unknown dock keys never reach per-screen writes");
        ctx.setDockForScreen("DP-1", "", 60);
        eq(calls("setForScreen").length, 1, "an empty per-screen key is rejected");
        ctx.setDockForScreen("DP-1", "iconSize", 72);
        eq(calls("setForScreen").length, 2, "a global-only dock key is not blocked by the context");
        jeq(calls("setForScreen")[1], ["dock", "DP-1", "iconSize", 72], "global-only key follows the store forwarding rule");

        resetCalls();
        ctx.setTitlebars("forced", true);
        jeq(calls("set")[0], ["titlebars", "forced", true], "a known titlebar key writes");
        ctx.setTitlebars("not-a-key", true);
        ctx.setTitlebars("", true);
        ctx.setTitlebars(7, true);
        eq(calls("set").length, 1, "unknown, empty and non-string titlebar keys are rejected");

        var bare = makeCtx("normal", {});
        resetCalls();
        bare.setDockForScreen("DP-1", "iconSize", 60);
        bare.setTitlebars("hidden", true);
        eq(Probe.calls.length, 0, "per-screen and titlebar writes are silent without a store");
        done();
    }

    function testReturnValues(done) {
        var store = makeStore();
        var ctx = makeCtx("normal", { store: store });
        resetCalls();
        eq(ctx.setBar("clock", true), undefined, "setBar returns undefined");
        eq(ctx.setDock("iconSize", 48), undefined, "setDock returns undefined");
        eq(ctx.setDockForScreen("DP-1", "iconSize", 48), undefined, "setDockForScreen returns undefined");
        eq(ctx.setTitlebars("hidden", true), undefined, "setTitlebars returns undefined");
        eq(ctx.resetAll(), undefined, "resetAll returns undefined");
        store.setResult = false;
        eq(ctx.setBar("clock", false), undefined, "a rejected store write is still undefined");
        store.resetResult = false;
        store.patchResult = false;
        eq(ctx.resetAll(), undefined, "rejected reset/patch results are not surfaced");
        var allowed = ["set", "setForScreen", "reset", "patch"];
        var names = callNames();
        for (var i = 0; i < names.length; i++)
            check(allowed.indexOf(names[i]) >= 0, "unexpected store call " + names[i]);
        done();
    }

    function testResetAll(done) {
        var store = makeStore();
        var ctx = makeCtx("normal", { store: store });
        store.widgets = { widgets: ["a", "b"], widgetScale: 3, cityName: "X" };
        resetCalls();
        ctx.resetAll();
        var resets = calls("reset");
        var sections = [];
        for (var i = 0; i < resets.length; i++) sections.push(resets[i][0]);
        jeq(sections, ["appearance", "bar", "input", "power", "notifications", "spotlight", "system",
            "dock", "widgets", "tokens", "glass", "plugins", "titlebars"],
            "resetAll resets the thirteen canonical sections in order");
        var patches = calls("patch");
        eq(patches.length, 1, "resetAll applies exactly one patch");
        eq(patches[0][0], "widgets", "the patch targets widgets");
        jeq(patches[0][1], { widgets: ["a", "b"] }, "only the widget list is restored");
        jeq(Object.keys(patches[0][1]), ["widgets"], "widget-section scalars are not restored");
        eq(calls("reload").length, 0, "resetAll does not reload the store");

        store.widgets = { widgets: [] };
        resetCalls();
        ctx.resetAll();
        eq(calls("patch").length, 1, "an empty widget array is still captured");
        jeq(calls("patch")[0][1], { widgets: [] }, "an empty widget array is restored");

        store.widgets = { widgets: "not-an-array", widgetScale: 2 };
        resetCalls();
        ctx.resetAll();
        eq(calls("patch").length, 0, "a non-array widget layout is not restored");
        eq(calls("reset").length, 13, "the section reset still happens for a non-array layout");

        store.widgets = {};
        resetCalls();
        ctx.resetAll();
        eq(calls("patch").length, 0, "a missing widget layout is not restored");
        eq(calls("reset").length, 13, "all sections reset without a widget layout");

        var bare = makeCtx("normal", {});
        resetCalls();
        bare.resetAll();
        eq(Probe.calls.length, 0, "resetAll is a no-op without a store");

        store.widgets = { widgets: ["keep"] };
        store.resetResult = false;
        store.patchResult = false;
        resetCalls();
        ctx.resetAll();
        eq(calls("reset").length, 13, "rejected resets still issue every section reset");
        eq(calls("patch").length, 1, "a rejected patch is still attempted");
        eq(calls("reload").length, 0, "resetAll never reloads");
        done();
    }

    function testVersion(done) {
        var expectedNormal = decodeURIComponent(String(Qt.resolvedUrl("LerpSettings/VERSION")).replace(/^file:\/\//, ""));
        var normal = makeCtx("normal", {});
        eq(normal.version, "0.7.2", "a non-empty VERSION is trimmed into version");
        eq(normal.versionPath, expectedNormal, "versionPath is the decoded absolute VERSION path");
        eq(normal.versionPath.indexOf("file://"), -1, "versionPath has no file:// prefix");
        check(normal.versionPath.charAt(0) === "/", "versionPath is absolute");

        var empty = makeCtx("empty", {});
        check(typeof empty.version === "string" && empty.version.length > 0,
            "an empty VERSION keeps a non-empty fallback");
        empty.version = "previous";
        empty.versionFile.reload();
        eq(empty.version, "previous", "an empty VERSION keeps the previous value");
        var expectedEmpty = decodeURIComponent(String(Qt.resolvedUrl("empty/LerpSettings/VERSION")).replace(/^file:\/\//, ""));
        eq(empty.versionPath, expectedEmpty, "the empty tree resolves its own VERSION");

        var missing = makeCtx("missing", {});
        check(typeof missing.version === "string" && missing.version.length > 0,
            "a missing VERSION keeps a non-empty fallback");
        missing.version = "kept";
        missing.versionFile.reload();
        eq(missing.version, "kept", "an unreadable VERSION keeps the previous value");

        var spaced = makeCtx("spaced", {});
        eq(spaced.version, "9.9.9", "a VERSION in a path with spaces loads");
        var expectedSpaced = decodeURIComponent(String(Qt.resolvedUrl("space dir/LerpSettings/VERSION")).replace(/^file:\/\//, ""));
        eq(spaced.versionPath, expectedSpaced, "versionPath decodes a space-containing path");
        check(spaced.versionPath.indexOf("%20") === -1, "versionPath is decoded, not percent-encoded");
        check(spaced.versionPath.indexOf("space dir") >= 0, "versionPath keeps the decoded directory name");

        normal.version = "custom";
        eq(normal.version, "custom", "version remains writable");
        normal.versionFile.reload();
        eq(normal.version, "0.7.2", "a non-empty reload wins over a custom value");
        done();
    }

    function testFace(done) {
        var ctx = makeCtx("normal", {});
        var changes = 0;
        ctx.faceVersionChanged.connect(function () { changes++; });
        eq(ctx.faceVersion, 0, "faceVersion starts at 0");
        ctx.bumpFace();
        ctx.bumpFace();
        eq(ctx.faceVersion, 2, "two bumps increment twice");
        eq(changes, 2, "each bump notifies");
        ctx.faceVersion = 10;
        ctx.bumpFace();
        eq(ctx.faceVersion, 11, "bumpFace increments from any writable value");
        eq(changes, 4, "the direct assignment and bump notify");
        eq(typeof ctx.resetFace, "undefined", "there is no face reset path");
        done();
    }

    function testPluginData(done) {
        var store = makeStore();
        var bar = makeBar();
        var ctx = makeCtx("normal", { store: store, sourceBar: bar });
        check(ctx.plugins === bar.pluginStates, "plugins is the bar's list, not a copy");
        check(ctx.pluginThemes === bar.pluginThemes, "pluginThemes is the bar's list, not a copy");
        eq(ctx.pluginTheme, "theme.selected", "pluginTheme is the selected store theme");
        eq(ctx.pluginsGeneration, 1, "pluginsGeneration follows the store");
        store.plugins = { theme: "theme.other" };
        eq(ctx.pluginTheme, "theme.other", "pluginTheme follows the store");
        store.plugins = {};
        eq(ctx.pluginTheme, "", "a missing selected theme is empty, not a fallback");
        store.plugins = { theme: "missing.theme" };
        eq(ctx.pluginTheme, "missing.theme", "theme fallback is not implemented in the context");
        store.plugins = null;
        eq(ctx.pluginTheme, "", "a null plugins section yields an empty theme");
        store.generation = 7;
        eq(ctx.pluginsGeneration, 7, "pluginsGeneration follows generation changes");
        bar.pluginStates = [{ id: "changed.plugin" }];
        eq(ctx.plugins.length, 1, "plugins follows the bar list");
        eq(ctx.plugins[0].id, "changed.plugin", "plugins passes ids through");

        resetCalls();
        ctx.setPluginEnabled("lerp.clock", true);
        var enabled = calls("bar.setPluginEnabled");
        eq(enabled.length, 1, "setPluginEnabled delegates to the bar");
        jeq(enabled[0], ["lerp.clock", true], "setPluginEnabled does not filter built-ins");

        var barlessStore = makeStore();
        var barless = makeCtx("normal", { store: barlessStore });
        eq(barless.plugins.length, 0, "a missing bar yields an empty plugin list");
        eq(barless.pluginThemes.length, 0, "a missing bar yields an empty theme list");
        eq(barless.pluginTheme, "theme.selected", "the selected theme still comes from the store");
        resetCalls();
        barless.setPluginEnabled("a.b", true);
        eq(Probe.calls.length, 0, "setPluginEnabled is a no-op without a bar");
        done();
    }

    function testThemeIpc(done) {
        var store = makeStore();
        var bar = makeBar();
        var ctx = makeCtx("normal", { store: store, sourceBar: bar });

        resetCalls();
        ctx.setPluginTheme("");
        var commands = calls("execDetached");
        eq(commands.length, 1, "an empty theme sends one IPC command");
        jeq(commands[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "themeoff"],
            "empty theme sends themeoff as an argv array");
        eq(calls("bar.pluginRefresh.restart").length, 1, "the theme change restarts the plugin refresh");
        var names = callNames();
        check(names.indexOf("execDetached") < names.indexOf("bar.pluginRefresh.restart"),
            "IPC is sent before the refresh restarts");
        eq(calls("set").length + calls("patch").length + calls("reset").length, 0,
            "setPluginTheme does not write the store");

        resetCalls();
        ctx.setPluginTheme("org.example.theme");
        commands = calls("execDetached");
        jeq(commands[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "theme", "org.example.theme"],
            "a selected theme is one argv element");
        eq(calls("bar.pluginRefresh.restart").length, 1, "the selected theme also refreshes");

        resetCalls();
        ctx.setPluginTheme(null);
        jeq(calls("execDetached")[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "themeoff"],
            "null theme means themeoff");
        resetCalls();
        ctx.setPluginTheme(0);
        jeq(calls("execDetached")[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "themeoff"],
            "falsy numeric theme means themeoff");
        resetCalls();
        ctx.setPluginTheme("a b");
        jeq(calls("execDetached")[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "theme", "a b"],
            "spaces are not split into extra argv elements");
        resetCalls();
        ctx.setPluginTheme(42);
        jeq(calls("execDetached")[0][0], ["qs", "-c", "Lerp", "ipc", "call", "plugins", "theme", "42"],
            "a truthy non-string theme is stringified");

        var barlessStore = makeStore();
        var barless = makeCtx("normal", { store: barlessStore });
        resetCalls();
        barless.setPluginTheme("org.example.theme");
        eq(calls("execDetached").length, 1, "the IPC is still sent without a bar facade");
        eq(calls("bar.pluginRefresh.restart").length, 0, "no refresh starts without a bar facade");
        done();
    }

    function testRouterFacade(done) {
        var bare = makeCtx("normal", {});
        eq(bare.routeId, "", "routeId is empty without a router");
        eq(bare.push("alpha"), false, "push without a router is false");
        eq(bare.pop(), false, "pop without a router is false");

        var router = makeRouter();
        var ctx = makeCtx("normal", { router: router });
        eq(ctx.routeId, "alpha", "routeId follows the router");
        router.currentId = "beta";
        eq(ctx.routeId, "beta", "routeId follows currentId changes");
        resetCalls();
        eq(ctx.push("gamma", { marker: 1 }), true, "push delegates and returns the router result");
        jeq(calls("router.push")[0], ["gamma", { marker: 1 }], "push forwards id and props");
        router.pushResult = false;
        eq(ctx.push("delta"), false, "a rejected router push returns false");
        eq(ctx.pop(), true, "pop delegates and returns the router result");
        eq(calls("router.pop").length, 1, "pop forwards to the router");
        router.popResult = false;
        eq(ctx.pop(), false, "a rejected router pop returns false");
        var absent = ["back", "forward", "openSearch", "closeSearch", "canBack", "canForward",
                      "route", "routeProps", "searchQuery"];
        for (var i = 0; i < absent.length; i++)
            eq(typeof ctx[absent[i]], "undefined", "no router member " + absent[i] + " leaks into the context");
        done();
    }

    function testNoFileIo(done) {
        resetCalls();
        var store = makeStore();
        var bar = makeBar();
        var ctx = makeCtx("normal", { store: store, sourceBar: bar });
        var reads = calls("fileview");
        eq(reads.length, 1, "the context reads exactly one file");
        eq(reads[0][0], ctx.versionPath, "the only file read is VERSION");
        check(reads[0][0].indexOf("/VERSION") >= 0, "the file is the VERSION resource");
        resetCalls();
        ctx.setBar("clock", true);
        ctx.setDock("iconSize", 48);
        ctx.setTitlebars("hidden", true);
        ctx.setPluginTheme("org.example.theme");
        eq(calls("fileview").length, 0, "guarded writes and theme IPC do not read files");
        var storeCalls = callNames().filter(function (name) {
            return name === "set" || name === "setForScreen" || name === "reset" || name === "patch";
        });
        eq(storeCalls.length, 3, "only the expected store writes happened");
        eq(calls("reload").length, 0, "no store reload is attempted");
        done();
    }
}
