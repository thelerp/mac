// Behaviour smoke for the real services/SwitcherService.qml.
//
// Run by backend-switcher.test.sh with a temporary import path: a fake Timer
// driven by TestClock, writable ToplevelManager and Hyprland models, recording
// icon/exec helpers and the real SwitcherService singleton. No Wayland
// session, compositor, shell, IPC socket or global shortcut is involved.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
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
        if (a !== e)
            failures.push(message + " | expected " + e + " | got " + a);
    }

    function toplevel(appId, title, extra) {
        var t = {
            appId: appId, title: title, address: "",
            workspace: { id: 0 }, lastIpcObject: {},
            closeCount: 0, activateCount: 0
        };
        t.close = function() { t.closeCount++; };
        t.activate = function() { t.activateCount++; };
        if (extra) for (var k in extra) t[k] = extra[k];
        return t;
    }

    function appRecord(appId, cls, name, icon, win, count) {
        return { appId: appId, cls: cls, name: name, icon: icon, win: win, count: count };
    }

    function ids(apps) {
        var out = [];
        for (var i = 0; i < apps.length; i++) out.push(apps[i].appId);
        return out;
    }

    function names(apps) {
        var out = [];
        for (var i = 0; i < apps.length; i++) out.push(apps[i].name);
        return out;
    }

    function counts(apps) {
        var out = [];
        for (var i = 0; i < apps.length; i++) out.push(apps[i].count);
        return out;
    }

    function reset() {
        SwitcherService.pending = null;
        TestClock.advance(1000);
        SwitcherService.swOpen = false;
        SwitcherService.swApps = [];
        SwitcherService.swIndex = 0;
        SwitcherService.swMru = [];
        ToplevelManager.activeToplevel = null;
        ToplevelManager.toplevels = ({ values: [] });
        Hyprland.toplevels = ({ values: [] });
        Hyprland.dispatches = [];
        Hyprland.refreshes = 0;
        AppHelpers.apps = ({});
        AppHelpers.iconCalls = [];
        Quickshell.iconMap = ({});
        Quickshell.iconCalls = [];
        Quickshell.calls = [];
    }

    function openWith(records, index) {
        SwitcherService.swApps = records;
        SwitcherService.swIndex = index === undefined ? 0 : index;
        SwitcherService.swOpen = true;
    }

    function checkInitial() {
        eq(SwitcherService.swOpen, false, "swOpen does not start false");
        eq(SwitcherService.swApps, [], "swApps does not start empty");
        eq(SwitcherService.swIndex, 0, "swIndex does not start at zero");
        eq(SwitcherService.swMru, [], "swMru does not start empty");
        eq(SwitcherService.pending, null, "pending does not start null");
        check(SwitcherService.host === undefined, "the switcher service exposes host");
    }

    function checkTrack() {
        reset();
        SwitcherService.track();
        eq(SwitcherService.swMru, [], "track with no active toplevel changed the MRU");

        var one = toplevel("org.one", "One");
        var two = toplevel("org.two", "Two");
        ToplevelManager.activeToplevel = one;
        SwitcherService.track();
        eq(SwitcherService.swMru, [one], "the first active toplevel was not prepended");

        ToplevelManager.activeToplevel = two;
        SwitcherService.track();
        eq(SwitcherService.swMru, [two, one], "a new toplevel was not prepended");

        SwitcherService.track();
        eq(SwitcherService.swMru, [two, one],
           "re-tracking the active toplevel duplicated it or moved the older entry");

        reset();
        var many = [];
        for (var i = 0; i < 65; i++) many.push(toplevel("org.app" + i, "App " + i));
        for (var j = 0; j < many.length; j++) {
            ToplevelManager.activeToplevel = many[j];
            SwitcherService.track();
        }
        eq(SwitcherService.swMru.length, 60, "the MRU was not capped at 60");
        eq(SwitcherService.swMru[0], many[64], "the newest MRU entry is not first");
        check(SwitcherService.swMru.indexOf(many[4]) < 0,
              "an MRU entry older than the 60 window survived");
    }

    function checkBuildOrder() {
        reset();
        var a = toplevel("org.a", "A");
        var b = toplevel("org.b", "B");
        var c = toplevel("org.c", "C");
        ToplevelManager.toplevels = ({ values: [a, b, c] });
        ToplevelManager.activeToplevel = b;
        SwitcherService.swMru = [c, a];
        var apps = SwitcherService.build();
        eq(ids(apps), ["org.b", "org.c", "org.a"],
           "build did not order active, then MRU, then model order");
        eq(SwitcherService.swApps, [], "build() updated swApps by itself");
    }

    function checkBuildLerp() {
        reset();
        var win1 = toplevel("org.quickshell", "Files");
        var win2 = toplevel("org.quickshell", "Other");
        ToplevelManager.toplevels = ({ values: [win1, win2] });
        var apps = SwitcherService.build();
        eq(ids(apps), ["org.quickshell"], "org.quickshell windows were not grouped");
        eq(names(apps), ["Lerp"], "the Lerp app name changed");
        eq(counts(apps), [2], "grouped Lerp windows did not increment count");
        eq(apps[0].cls, "org.quickshell", "Lerp lost the original compositor class");
        eq(apps[0].icon, AppHelpers.logoPath, "Lerp did not use the Lerp logo");
        eq(apps[0].win, win1, "the first Lerp window was not kept");
    }

    function checkBuildEntries() {
        reset();
        AppHelpers.apps = ({ "org.alpha": { name: "Alpha", icon: "alpha-icon" } });
        var first = toplevel("org.alpha", "Alpha One");
        var second = toplevel("org.alpha", "Alpha Two");
        var missing = toplevel("org.missing", "Missing");
        var empty = toplevel("", "No app");
        ToplevelManager.toplevels = ({ values: [first, second, missing, empty] });
        var apps = SwitcherService.build();
        eq(ids(apps), ["org.alpha", "org.missing"],
           "build did not skip empty app ids or merge duplicate ids");
        eq(names(apps), ["Alpha", "org.missing"],
           "an entry name or id fallback changed");
        eq(apps[0].icon, "alpha-icon", "the desktop-entry icon was not kept raw");
        eq(apps[0].count, 2, "duplicate app ids were not counted");
        eq(apps[0].win, first, "a later duplicate replaced the first window");
        eq(apps[1].icon, "", "an entry-less app did not keep an empty raw icon");
    }

    function checkNext() {
        reset();
        ToplevelManager.toplevels = ({ values: [] });
        SwitcherService.next(1);
        eq(SwitcherService.swOpen, false, "next opened the panel with no apps");
        eq(SwitcherService.swApps, [], "next stored apps with no apps");

        var one = toplevel("org.one", "One");
        ToplevelManager.toplevels = ({ values: [one] });
        SwitcherService.next(1);
        eq(SwitcherService.swOpen, true, "next did not open the panel");
        eq(SwitcherService.swIndex, 0, "a single app did not stay on index 0");

        reset();
        var a = toplevel("org.a", "A");
        var b = toplevel("org.b", "B");
        var c = toplevel("org.c", "C");
        ToplevelManager.toplevels = ({ values: [a, b, c] });
        SwitcherService.next(1);
        eq(SwitcherService.swOpen, true, "the first next did not open the panel");
        eq(SwitcherService.swApps.length, 3, "the panel did not receive three apps");
        eq(SwitcherService.swIndex, 1, "the first Tab did not land on the previous app");
        SwitcherService.next(1);
        eq(SwitcherService.swIndex, 2, "next(1) did not advance");
        SwitcherService.next(1);
        eq(SwitcherService.swIndex, 0, "next(1) did not wrap");
        SwitcherService.next(-1);
        eq(SwitcherService.swIndex, 2, "next(-1) did not wrap backwards");
        SwitcherService.next(undefined);
        eq(SwitcherService.swIndex, 1, "an undefined direction did not take the previous branch");

        ToplevelManager.toplevels = ({ values: [a] });
        SwitcherService.next(1);
        eq(SwitcherService.swApps.length, 3,
           "an open panel rebuilt its app list on the next cycle");
        eq(SwitcherService.swIndex, 2, "an open panel did not cycle its stored list");
    }

    function checkSelection() {
        reset();
        var a = toplevel("org.a", "A");
        var b = toplevel("org.b", "B");
        var recA = appRecord("org.a", "org.a", "A", "", a, 1);
        var recB = appRecord("org.b", "org.b", "B", "", b, 1);
        openWith([recA, recB], 0);
        SwitcherService.select(99);
        eq(SwitcherService.swIndex, 99, "select did not store the raw index");
        SwitcherService.select(-3);
        eq(SwitcherService.swIndex, -3, "select did not store a negative index");

        var pending = { addr: "0xabc", ws: 2, cls: "org.a" };
        SwitcherService.focus("0xabc", 2, "org.a");
        eq(SwitcherService.pending, pending, "focus did not queue the expected request");
        SwitcherService.cancel();
        eq(SwitcherService.swOpen, false, "cancel did not close the panel");
        eq(SwitcherService.swApps, [recA, recB], "cancel cleared swApps");
        eq(SwitcherService.swIndex, -3, "cancel cleared swIndex");
        eq(SwitcherService.pending, pending, "cancel cleared a pending focus");

        Hyprland.dispatches = [];
        TestClock.advance(60);
        eq(Hyprland.dispatches,
           ['hl.dsp.focus({ workspace = "2" })',
            'hl.dsp.focus({ window = "address:0xabc" })',
            'hl.dsp.window.bring_to_top()'],
           "a pending focus did not fire after cancel");

        reset();
        SwitcherService.swOpen = false;
        SwitcherService.pending = null;
        SwitcherService.commit();
        TestClock.advance(100);
        eq(Hyprland.dispatches, [], "commit while closed dispatched focus");
        eq(SwitcherService.pending, null, "commit while closed queued a focus");

        reset();
        openWith([recA], 99);
        SwitcherService.commit();
        eq(SwitcherService.swOpen, false, "commit did not close the panel");
        eq(SwitcherService.pending, null, "an invalid index queued a focus");
        TestClock.advance(100);
        eq(Hyprland.dispatches, [], "an invalid index dispatched focus");

        reset();
        var noWin = appRecord("org.a", "org.a", "A", "", null, 1);
        openWith([noWin], 0);
        SwitcherService.commit();
        eq(SwitcherService.pending, null, "a record without win queued a focus");
    }

    function checkCommitIdentity() {
        reset();
        var win = toplevel("org.a", "Window");
        var record = appRecord("org.a", "org.a", "A", "", win, 1);
        openWith([record], 0);
        var hit = {
            wayland: win, address: "abc", workspace: { id: 2 },
            lastIpcObject: {}
        };
        Hyprland.toplevels = ({ values: [hit] });
        Hyprland.dispatches = [];
        Hyprland.refreshes = 0;
        SwitcherService.commit();
        eq(SwitcherService.swOpen, false, "commit did not close before focusing");
        eq(Hyprland.refreshes, 1, "commit did not refresh the compositor toplevels");
        eq(SwitcherService.pending, { addr: "0xabc", ws: 2, cls: "org.a" },
           "the identity match produced the wrong pending record");
        eq(Hyprland.dispatches, [], "commit dispatched before the 60 ms delay");
        TestClock.advance(59);
        eq(Hyprland.dispatches, [], "commit dispatched before 60 ms");
        TestClock.advance(1);
        eq(Hyprland.dispatches,
           ['hl.dsp.focus({ workspace = "2" })',
            'hl.dsp.focus({ window = "address:0xabc" })',
            'hl.dsp.window.bring_to_top()'],
           "the identity focus dispatch order/content changed");
    }

    function checkCommitFallback() {
        reset();
        var win = toplevel("org.quickshell", "Special Title");
        var record = appRecord("org.quickshell", "org.quickshell", "Lerp", "", win, 1);
        openWith([record], 0);
        Hyprland.toplevels = ({ values: [{
            address: "def", workspace: { id: 4 },
            lastIpcObject: { "class": "ORG.QUICKSHELL", title: "Special Title" }
        }] });
        SwitcherService.commit();
        eq(SwitcherService.pending, { addr: "0xdef", ws: 4, cls: "org.quickshell" },
           "the class+title fallback did not match");

        reset();
        var looseWin = toplevel("org.loose", "Target");
        var looseRecord = appRecord("org.loose", "org.loose", "Loose", "", looseWin, 1);
        openWith([looseRecord], 0);
        Hyprland.toplevels = ({ values: [
            { address: "one", workspace: { id: 0 },
              lastIpcObject: { "class": "ORG.LOOSE", title: "Other title" } },
            { address: "two", workspace: { id: 0 },
              lastIpcObject: { "class": "org.loose", title: "Another title" } }
        ] });
        SwitcherService.commit();
        eq(SwitcherService.pending.addr, "0xone",
           "the loose class fallback did not keep the first class match");

        reset();
        var wsWin = toplevel("org.ws", "Target");
        var wsRecord = appRecord("org.ws", "org.ws", "WS", "", wsWin, 1);
        openWith([wsRecord], 0);
        Hyprland.toplevels = ({ values: [{
            address: "0xabc", workspace: { id: 0 },
            lastIpcObject: { "class": "org.ws", title: "Target", workspace: { id: 3 } }
        }] });
        SwitcherService.commit();
        eq(SwitcherService.pending.ws, 3,
           "the workspace did not fall back to lastIpcObject.workspace.id");

        reset();
        var ghost = toplevel("", "Ghost");
        var ghostRecord = appRecord("", "", "Ghost", "", ghost, 1);
        openWith([ghostRecord], 0);
        Hyprland.toplevels = ({ values: [] });
        SwitcherService.commit();
        eq(ghost.activateCount, 1,
           "a no-hit record without appId did not activate its window");
        eq(SwitcherService.pending, null,
           "a no-hit record without appId queued a focus");
        TestClock.advance(100);
        eq(Hyprland.dispatches, [], "a no-hit record without appId dispatched focus");

        reset();
        var oddWin = toplevel("org.odd", "Odd");
        var odd = appRecord("org.odd", "a\"b'c\\d", "Odd", "", oddWin, 1);
        openWith([odd], 0);
        Hyprland.toplevels = ({ values: [] });
        SwitcherService.commit();
        eq(SwitcherService.pending, { addr: "", ws: 0, cls: "abcd" },
           "the fallback class was not sanitized");
        TestClock.advance(60);
        eq(Hyprland.dispatches,
           ['hl.dsp.focus({ window = "class:^(abcd)$" })',
            'hl.dsp.window.bring_to_top()'],
           "an empty address did not use the sanitized class expression, or ws 0 emitted a workspace");
    }

    function checkFocus() {
        reset();
        SwitcherService.focus("a", 0, "x");
        SwitcherService.focus("b", 0, "y");
        TestClock.advance(59);
        eq(Hyprland.dispatches, [], "a coalesced focus fired before 60 ms");
        TestClock.advance(1);
        eq(Hyprland.dispatches,
           ['hl.dsp.focus({ window = "address:b" })',
            'hl.dsp.window.bring_to_top()'],
           "rapid focus calls did not coalesce to the last request");
        eq(SwitcherService.pending, null, "the focus timer did not clear pending");

        Hyprland.dispatches = [];
        SwitcherService.focus("", 5, "my class");
        TestClock.advance(60);
        eq(Hyprland.dispatches,
           ['hl.dsp.focus({ workspace = "5" })',
            'hl.dsp.focus({ window = "class:^(my class)$" })',
            'hl.dsp.window.bring_to_top()'],
           "focus did not dispatch workspace, class and bring_to_top in order");
    }

    function checkIcon() {
        reset();
        eq(SwitcherService.icon({ appId: "org.raw", icon: "raw-icon" }),
           "icon://raw-icon", "a raw icon was not passed through iconSrc");
        eq(AppHelpers.iconCalls, ["raw-icon"], "iconSrc was not called for the raw icon");
        eq(Quickshell.iconCalls, [], "iconPath was called despite a raw icon");

        Quickshell.iconMap = ({ "Org.App": "", "org.app": "/tmp/lerp-icon.svg" });
        Quickshell.iconCalls = [];
        eq(SwitcherService.icon({ appId: "Org.App", icon: "" }),
           "/tmp/lerp-icon.svg", "icon did not try the lowercased app id");
        eq(Quickshell.iconCalls,
           [["Org.App", true], ["org.app", true]],
           "icon did not probe the app id and its lowercase in order");

        Quickshell.iconMap = ({});
        Quickshell.iconCalls = [];
        eq(SwitcherService.icon({ appId: "org.none", icon: "" }),
           "icon://", "an icon-less app did not fall back to iconSrc('')");

        Quickshell.iconMap = ({ "Direct": "/direct.svg" });
        Quickshell.iconCalls = [];
        eq(SwitcherService.icon({ appId: "Direct", icon: "" }),
           "/direct.svg", "icon did not accept the first iconPath hit");
        eq(Quickshell.iconCalls, [["Direct", true]],
           "icon probed past a first iconPath hit");
    }

    function checkWorkspaceScoping() {
        reset();
        var w1a = toplevel("org.term", "Term WS1", { workspace: { id: 1 } });
        var w1b = toplevel("org.browser", "Browser WS1", { workspace: { id: 1 } });
        var w2a = toplevel("org.term", "Term WS2", { workspace: { id: 2 } });
        var w2c = toplevel("org.code", "Code WS2", { workspace: { id: 2 } });
        ToplevelManager.toplevels = ({ values: [w1a, w1b, w2a, w2c] });
        Hyprland.toplevels = ({ values: [
            { wayland: w1a, address: "0x11", workspace: { id: 1 }, lastIpcObject: { "class": "org.term", title: "Term WS1", workspace: { id: 1 } } },
            { wayland: w1b, address: "0x12", workspace: { id: 1 }, lastIpcObject: { "class": "org.browser", title: "Browser WS1", workspace: { id: 1 } } },
            { wayland: w2a, address: "0x21", workspace: { id: 2 }, lastIpcObject: { "class": "org.term", title: "Term WS2", workspace: { id: 2 } } },
            { wayland: w2c, address: "0x22", workspace: { id: 2 }, lastIpcObject: { "class": "org.code", title: "Code WS2", workspace: { id: 2 } } }
        ] });

        ToplevelManager.activeToplevel = w1a;
        var ws1Apps = SwitcherService.build();
        eq(ids(ws1Apps), ["org.term", "org.browser"],
           "workspace 1 switcher leaked windows from workspace 2");
        eq(ws1Apps[0].win, w1a, "workspace 1 switcher picked wrong same-app window");

        ToplevelManager.activeToplevel = w2c;
        var ws2Apps = SwitcherService.build();
        eq(ids(ws2Apps), ["org.code", "org.term"],
           "workspace 2 switcher leaked windows from workspace 1");
        eq(ws2Apps[1].win, w2a, "workspace 2 switcher did not keep workspace 2's same-app window");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-switcher: FAIL " + failures.length + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-switcher: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-switcher: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        checkInitial();
        checkTrack();
        checkBuildOrder();
        checkBuildLerp();
        checkBuildEntries();
        checkNext();
        checkSelection();
        checkCommitIdentity();
        checkCommitFallback();
        checkFocus();
        checkIcon();
        checkWorkspaceScoping();
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-switcher: exception: " + e);
            Qt.exit(2);
        }
    }
}
