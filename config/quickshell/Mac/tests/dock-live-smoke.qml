// Fake-qs behavior smoke for the standalone Settings app's display bridge.
//
// Loads the real LerpSettings/DockFacade.qml against a recording Quickshell
// stub and a fake `live displays` process. It proves the app parses the shell
// snapshot, delegates actions to the shell's IPC methods, and only polls while
// the Settings window is open. No Wayland, no shell process, no hyprctl.
//
// Run through tests/qml-runtime.test.sh with qml-stubs-live on the import path.
// DockFacade is created by URL instead of by directory import so the app's
// SettingsFacade singleton is not loaded; SettingsCore below is the fixture
// module from qml-stubs-live, not the built C++ plugin.
import QtQuick
import Quickshell
import LerpSystem
import SettingsCore 1.0

Item {
    id: host
    width: 320
    height: 200
    visible: false

    // Store-backed values are mostly not the subject here; the display bridge
    // is. The four zeros are schema-valid minima and must read back as 0.
    QtObject {
        id: fakeStore
        readonly property var dock: ({
            monitor: "DP-1",
            hideDelay: 0,
            spacing: 0,
            margin: 0,
            cornerRadius: 0
        })
        readonly property var glass: ({})
        readonly property var bar: ({})
        readonly property string configHome: "/tmp"
        property var patches: []
        function patch(section, values) { patches.push([section, values]); }
        function reset() {}
    }

    // The Settings window: polling must follow this visibility.
    QtObject {
        id: fakeWindow
        property bool visible: true
    }

    property var dock: null
    property var failures: []
    property int exitCode: 0

    function check(cond, msg) { if (!cond) failures.push(msg); }
    function jsonEquals(value, expected) { return JSON.stringify(value) === JSON.stringify(expected); }

    Timer {
        interval: 50
        running: true
        onTriggered: Qt.exit(host.exitCode)
    }

    Component.onCompleted: {
        var component = Qt.createComponent("../../LerpSettings/DockFacade.qml");
        if (component.status === Component.Error) {
            console.error("dock-live: " + component.errorString());
            exitCode = 1;
            return;
        }
        host.dock = component.createObject(host, { store: fakeStore, settingsWindow: fakeWindow });
        if (!host.dock) {
            console.error("dock-live: could not create DockFacade");
            exitCode = 1;
            return;
        }
        var dock = host.dock;
        check(dock.monitor === "DP-1", "Dock monitor preference was not read from the store");

        // Per-screen autoUiScaleFor scales each screen independently; attaching a
        // small secondary screen must not shrink the primary display's autoUiScale.
        check(dock.autoUiScale === 1, "primary 2560x1440 screen should stay at 1.0");
        check(dock.uiS === 1, "uiS did not follow the automatic scale");
        var smallScreen = { name: "DSI-1", width: 700, height: 400 };
        Quickshell.screens = Quickshell.screens.concat([smallScreen]);
        check(dock.autoUiScale === 1, "attaching a small secondary screen shrank primary autoUiScale");
        check(dock.uiS === 1, "attaching a small secondary screen shrank primary uiS");
        check(dock.autoUiScaleFor(smallScreen) === 0.7, "autoUiScaleFor did not clamp sub-1024x600 screen to 0.7");
        check(dock.uiScaleFor(smallScreen) === 0.7, "uiScaleFor did not follow clamped autoUiScaleFor");
        var origScreens = Quickshell.screens.slice(0, 3);
        Quickshell.screens = [smallScreen];
        check(dock.autoUiScale === 0.7, "primary sub-1024x600 screen did not drive autoUiScale to 0.7");
        check(dock.uiS === 0.7, "uiS did not follow primary clamped autoUiScale");
        Quickshell.screens = origScreens;

        // The fixture SettingsCore module must resolve to its singleton.
        check(SettingsStore.schemaVersion === 1, "SettingsCore stub schemaVersion is wrong");
        check(SettingsStore.ready === true, "SettingsCore stub is not ready");

        // The fixture's public surface must mirror SettingsStore.h:34-99.
        // Fixture-only `_` members and generated change signals are skipped.
        var declared = {
            appearance: "object", glass: "object", bar: "object", input: "object",
            power: "object", notifications: "object", spotlight: "object", system: "object",
            dock: "object", widgets: "object", tokens: "object", plugins: "object", titlebars: "object",
            configHome: "string", path: "string", ready: "boolean",
            generation: "number", schemaVersion: "number", diagnostics: "object"
        };
        var seen = [];
        for (var name in SettingsStore) {
            if (name === "objectName" || name.charAt(0) === "_" || /Changed$/.test(name)
                || typeof SettingsStore[name] === "function") continue;
            seen.push(name);
            check(Object.prototype.hasOwnProperty.call(declared, name),
                  "SettingsStore stub has a property missing from SettingsStore.h: " + name);
        }
        for (var expected in declared) {
            check(seen.indexOf(expected) >= 0,
                  "SettingsStore stub is missing header property: " + expected);
            check(typeof SettingsStore[expected] === declared[expected],
                  "SettingsStore stub has the wrong type for " + expected);
        }
        check(Array.isArray(SettingsStore.diagnostics),
              "SettingsStore stub diagnostics is not a QVariantList");
        check(Array.isArray(SettingsStore.globalOnly("dock"))
              && SettingsStore.globalOnly("dock").length === 0,
              "SettingsStore stub globalOnly is not a QStringList");
        check(SettingsStore.forScreen("dock", "DP-1")._screen === "DP-1",
              "SettingsStore stub forScreen ignores the screen name");
        var stubSignals = ["changed", "readyChanged", "generationChanged",
                           "diagnosticsChanged", "screenChanged"];
        for (var s = 0; s < stubSignals.length; s++) {
            check(typeof SettingsStore[stubSignals[s]].connect === "function",
                  "SettingsStore stub is missing signal: " + stubSignals[s]);
        }

        // The fake Process reports a clean exit exactly once per query.
        var displayExits = [];
        dock.displayQuery.exited.connect(function (code, status) {
            displayExits.push([code, status]);
        });
        dock.refreshDisplays();
        check(displayExits.length === 1 && displayExits[0][0] === 0 && displayExits[0][1] === 0,
              "fake display Process did not emit one clean exited");
        check(dock.displayQuery.running === false, "display Process stayed running after exit");

        // Schema minima are 0, so a stored zero must not fall back to the default.
        check(dock.spacing === 0, "zero spacing fell back to the default");
        check(dock.margin === 0, "zero margin fell back to the default");
        check(dock.cornerRadius === 0, "zero cornerRadius fell back to the default");
        check(dock.hideDelay === 0, "zero hideDelay fell back to the default");

        Quickshell.displaysReply = {
            monList: [
                {
                    name: "DP-1",
                    description: "Test Display",
                    width: 2560,
                    height: 1440,
                    refreshRate: 144,
                    scale: 1.5,
                    x: 0,
                    y: 0,
                    availableModes: ["2560x1440@144.00Hz", "1920x1080@60.00Hz"],
                    transform: 0,
                    disabled: false
                },
                {
                    name: "HDMI-A-1",
                    description: "Second Display",
                    width: 1920,
                    height: 1080,
                    refreshRate: 60,
                    scale: 1,
                    x: 2560,
                    y: 0,
                    availableModes: ["1920x1080@60.00Hz"],
                    transform: 1,
                    disabled: false
                }
            ],
            monitorPrimary: "DP-1",
            pendingOut: "DP-1",
            pendingScale: 1.6,
            revertLeft: 12
        };
        Quickshell.pinsReply = [{ kind: "app", key: "org.test.App.desktop", name: "Test App",
                                icon: "test-icon", pinned: true, special: false }];

        // ── snapshot parsing ──────────────────────────────────────────
        dock.refreshDisplays();
        check(dock.monList.length === 2, "monList length is not 2");
        check(dock.monList[0].name === "DP-1", "first monitor name is wrong");
        check(dock.monList[0].description === "Test Display", "description is wrong");
        check(dock.monList[0].width === 2560 && dock.monList[0].height === 1440,
              "resolution is wrong");
        check(dock.monList[0].refreshRate === 144, "refresh rate is wrong");
        check(dock.monList[0].scale === 1.5, "scale is wrong");
        check(dock.monList[0].x === 0 && dock.monList[0].y === 0, "position is wrong");
        check(dock.monList[0].availableModes.length === 2, "availableModes are missing");
        check(dock.monList[1].transform === 1, "transform is missing");
        check(dock.monitorPrimary === "DP-1", "monitorPrimary is wrong");
        check(dock.pendingOut === "DP-1", "pendingOut is wrong");
        check(dock.pendingScale === 1.6, "pendingScale is wrong");
        check(dock.revertLeft === 12, "revertLeft is wrong");
        dock.refreshPins();
        check(dock.items.length === 1 && dock.items[0].name === "Test App",
              "Dock pins did not reach Applications Settings");
        check(dock.iconSrc(dock.items[0].icon) === "icon:test-icon", "Dock icon was not resolved");

        // Malformed JSON must not erase the last good snapshot.
        check(dock.applyDisplaySnapshot("{not json") === false, "bad JSON was accepted");
        check(dock.monList.length === 2, "bad JSON clobbered the snapshot");

        // ── property reads are free ───────────────────────────────────
        Quickshell.reset();
        var names = dock.monList.map(function (m) { return m.name; }).join(",");
        var primary = dock.monitorPrimary, pending = dock.pendingOut, left = dock.revertLeft;
        check(names === "DP-1,HDMI-A-1", "monList read is wrong");
        check(primary === "DP-1" && pending === "DP-1" && left === 12, "state reads are wrong");
        check(Quickshell.calls.length === 0, "property reads spawned the shell");

        // ── actions delegate to the shell's live IPC ──────────────────
        dock.tryMode("DP-1", "1920x1080@60.00");
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "live",
               "displayTryMode", "DP-1", "1920x1080@60.00"]),
              "tryMode does not delegate to displayTryMode");

        dock.tryPosition("HDMI-A-1", "2560x0");
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "live",
               "displayTryPosition", "HDMI-A-1", "2560x0"]),
              "tryPosition does not delegate to displayTryPosition");

        dock.tryScale("DP-1", 1.25);
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "live",
               "displayTryScale", "DP-1", "1.25"]),
              "tryScale does not delegate to displayTryScale");

        dock.setScale("DP-1", 2);
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "live",
               "displaySetScale", "DP-1", "2"]),
              "setScale does not delegate to displaySetScale");

        dock.keepMode();
        check(Quickshell.calls[Quickshell.calls.length - 1][6] === "displayKeep",
              "keepMode does not delegate to displayKeep");

        dock.revertMode();
        check(Quickshell.calls[Quickshell.calls.length - 1][6] === "displayRevert",
              "revertMode does not delegate to displayRevert");

        dock.setPrimary("HDMI-A-1");
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "live",
               "displaySetPrimary", "HDMI-A-1"]),
              "setPrimary does not delegate to displaySetPrimary");

        dock.refreshMons();
        check(Quickshell.calls[Quickshell.calls.length - 1][6] === "displayRefresh",
              "refreshMons does not delegate to displayRefresh");
        dock.togglePin(dock.items[0]);
        check(jsonEquals(Quickshell.calls[Quickshell.calls.length - 1],
              ["qs", "-c", "Lerp", "ipc", "call", "dock", "unpin", "org.test.App.desktop"]),
              "Applications Remove did not unpin the app");
        dock.resetPins();
        check(Quickshell.calls[Quickshell.calls.length - 1][6] === "reset",
              "Applications Reset did not reset Dock pins");

        // ── polling follows the Settings window, not the app process ──
        check(dock.settingsOpen === true, "settingsOpen did not follow the window");
        check(dock.displayPoll.running === true, "display poll is not running while open");
        check(dock.displayCountdown.running === true,
              "countdown poll is not running while a change is pending");
        fakeWindow.visible = false;
        check(dock.displayPoll.running === false, "display poll keeps running when closed");
        check(dock.displayCountdown.running === false,
              "countdown poll keeps running when closed");
        fakeWindow.visible = true;
        check(dock.displayPoll.running === true, "display poll did not resume when reopened");

        // PortalDialogs folder picker + fallback when pickFolder returns <= 0.
        PortalDialogs.reset();
        fakeStore.patches = [];
        dock.pickFolderToPin();
        check(PortalDialogs.calls.length === 1, "pickFolderToPin did not call PortalDialogs.pickFolder");
        PortalDialogs.folderPicked(999, "/tmp/wrong", true);
        check(fakeStore.patches.length === 0, "mismatched portal requestId pinned a folder");
        PortalDialogs.folderPicked(1, "/tmp/my-folder", true);
        check(fakeStore.patches.length === 1
              && fakeStore.patches[0][0] === "dock"
              && jsonEquals(fakeStore.patches[0][1].pinnedFolders, ["/tmp/my-folder"]),
              "folderPicked(ok=true) did not pin the chosen folder");
        fakeStore.patches = [];
        PortalDialogs.nextReturnId = 0;
        dock.pickFolderToPin();
        check(fakeStore.patches.length === 1
              && jsonEquals(fakeStore.patches[0][1].pinnedFolders, ["{}"]),
              "pickFolderToPin did not fall back to pickProc when PortalDialogs returned 0");

        if (failures.length > 0) {
            for (var i = 0; i < failures.length; i++)
                console.error("dock-live: " + failures[i]);
            exitCode = 1;
        } else {
            console.log("dock-live: ok");
        }
    }
}
