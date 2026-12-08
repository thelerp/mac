// Offscreen Settings page smoke.
//
// Loads every route from the Settings registry (and GroupPage for hub routes)
// under a real Qt Quick runtime, with a stub ctx and stub Quickshell modules
// from tests/qml-stubs. It proves pages compile and instantiate; it is not a
// visual, Wayland or Quickshell-API test.
//
// Coverage is registry-driven: 29 native pages plus 7 hub/GroupPage routes.
// Pages that import Quickshell run against the stubs:
//   About, MenuBar, WifiDetails, WiredVpn, Notifications, Printers, LockScreen,
//   Users, Sound, Battery, Diagnostics, General, Wallpaper, and Plugins (via
//   PluginSettings). No registry route is skipped. The stubs define only the
//   API those pages touch, so this pass does not prove Quickshell compatibility.
//
// Run through tests/qml-runtime.test.sh, not directly: that script provides the
// UI import path, the Quickshell stubs and the offscreen platform.
import QtQuick
import UI
import "../../LerpSettings/settings" as SettingsUI
import "../../LerpSettings/settings/SettingsRegistry.js" as Registry
import "../../LerpSettings/settings/PageHelpers.js" as Helpers

Item {
    id: host
    width: 800
    height: 880
    visible: false

    readonly property string pagesBase: Qt.resolvedUrl("../../LerpSettings/settings/")

    QtObject {
        id: stubBar
        property string fontFamily: "Inter"
        property string language: "auto"
        property string terminal: "kitty"
        property bool uiScaleAuto: true
        property real uiScaleManual: 1.0
        property bool uiSounds: true
        property bool brightnessAvailable: false
        property real brightness: 0.5
        property bool nightOn: false
        property int nightTemp: 4000
        property bool keepAwake: false
        property bool centerNewWindows: true
        property bool windowPlacementSupported: false
        property bool gamingMode: false
        property bool gamingAuto: true
        property bool clipHistory: true
        property bool clipAutoPaste: true

        property bool barEnabled: true
        property int barHeight: 28
        property string barBackgroundMode: "transparent"
        property string barLogoMode: "arch"
        property string barCustomLogoPath: ""
        property bool showBatteryPercent: true
        property bool showDate: true
        property bool showSearch: true
        property bool showSeconds: false
        property bool showTray: true
        property bool use24h: true
        property bool weekStartsMonday: false
        property bool pluginsAvailable: false
        property var barPluginWidgets: []
        property var ccCatalog: []
        property var ccControls: Helpers.defaultCcControls

        property var sink: null
        property real volume: 0.5
        property bool muted: false
        property var audioOutputs: []
        property var audioInputs: []
        property var micSource: null
        property real micVolume: 0
        property bool micMuted: true
        property var appAudioKeys: []

        property bool btOn: false
        property bool btScanning: false
        property var btDevices: []
        property string btBusy: ""
        property string btBusyAction: ""
        property string btError: ""

        property bool wifiOn: false
        property bool wifiScanning: false
        property string wifiSsid: ""
        property var wifiNets: []

        property bool spotlightEnabled: true
        property bool spotlightApps: true
        property bool spotlightFiles: true
        property bool spotlightCalc: true
        property bool spotlightActions: true
        property bool spotlightWindows: true
        property bool spotlightWeb: true

        property string keyboardLayout: ""
        property int kbRepeatDelay: 250
        property int kbRepeatRate: 35
        property bool mouseNatural: false
        property real mouseSens: 0
        property bool tpTap: true
        property bool tpNatural: true
        property real tpScroll: 0.7
        property bool tpDwt: true
        property bool tpClickfinger: true
        property bool tpTapAndDrag: true
        property int tpDragLock: 0
        property bool tpThreeFingerDrag: false
        property bool tpDisableOnMouse: false
        property int tpSwipeDistance: 700
        property bool tpSwipeInvert: false
        property string tpThreeFingerTap: "middle"
        property bool tpGestureSpaces: true
        property bool tpGestureMissionControl: true
        property bool tpGestureAppExpose: true
        property bool tpGestureSwitcher: true
        property bool tpGestureVolume: true
        property bool tpGestureAppsGrid: true
        property bool tpGestureShowDesktop: true
        property bool tpGestureNotifications: true

        property string lockClockDate: "long"
        property string lockClockFont: "rounded"
        property string lockClockMaterial: "glass"
        property string lockClockStyle: "glass"
        property string lockClockTint: "#FFFFFF"
        property int lockClockWeight: 680

        property bool screenshotClipboard: true
        property string screenshotDir: ""
        property bool screenshotNotify: true
        property bool screenshotSave: true
        property bool recordAudio: false
        property bool recordAllOutputs: false
        property string recordDir: ""

        property string wallpaperAppearance: "auto"
        property string wallpaperPath: ""
        property string wallpaperVideo: ""
        property string wpDirEff: "/tmp"
        property bool wpHasPair: false
        property var wpFiles: []
        property bool notifDnd: false

        function appByKey() { return null; }
        function setAppVolume() {}
        function setMicVolume() {}
        function toggleMicMute() {}
        function setVolume() {}
        function toggleMute() {}
        function setBrightness() {}
        function barWidgetEnabled() { return true; }
        function setBarWidget() {}
        function pluginEnabled() { return false; }
        function setPluginEnabled() {}
        function refreshPlugins() {}
        function refreshPluginThemes() {}
        function barPluginPlacement() { return null; }
        function setBarPluginPlacement() {}
        function connectBt() {}
        function forgetBt() {}
        function refreshBt() {}
        function scanBt() {}
        function stopBtScan() {}
        function toggleBt() {}
        function connectWifi() {}
        function scanWifi() {}
        function stopWifiScan() {}
        function toggleWifi() {}
        function wifiJoin() {}
        function notifClearAnimated() {}
        function wpApply() {}
        function wpApplyPair() {}
        function wpSetAppearance() {}
        function wpRefresh() {}
        function wpToggleFav() {}
    }

    QtObject {
        id: stubDock
        property var items: []
        property var monList: []
        property var pinnedFolders: []
        property var tintChoices: []

        property string accent: "#0a84ff"
        property string appearanceMode: "dark"
        property bool bounceOnLaunch: true
        property int cornerRadius: 18
        property int desktopIconSize: 48
        property bool desktopIcons: true
        property bool dockDark: true
        property bool dockEnabled: true
        property string fontFamily: "Inter"
        property real glassOpacity: 0.42
        property int hideDelay: 450
        property string hideMode: "never"
        property int iconSize: 52
        property bool iconTint: false
        property string iconTintColor: "#0a84ff"
        property real iconTintStrength: 1.0
        property real magnification: 1.7
        property bool magnificationEnabled: true
        property int margin: 6
        property string monitor: ""
        property string monitorPrimary: ""
        property string pendingOut: ""
        property int revertLeft: 0
        property bool showIndicators: true
        property bool showLabels: true
        property bool showThumbs: true
        property bool showTrash: true
        property int spacing: 6
        property string userName: "test"
        property string wallpaperPath: ""
        property bool windowCapture: true
        property string pinError: ""
        property string pickerError: ""

        function iconSrc() { return ""; }
        function refreshPins() {}
        function keepMode() {}
        function unpinFolder() {}
        function pickFolderToPin() {}
        function refreshMons() {}
        function resetPins() {}
        function revertMode() {}
        function setAppearance() {}
        function setLook() {}
        function setPrimary() {}
        function setScale() {}
        function togglePin() {}
        function tryMode() {}
        function tryPosition() {}
        function tryScale() {}
    }

    SettingsUI.BarModel { id: barModel; target: stubBar }
    SettingsUI.DockModel { id: dockModel; target: stubDock }

    QtObject {
        id: stubCtx
        property var sourceBar: stubBar
        property var sourceDock: stubDock
        property var router: null
        property var store: null
        property var plugins: [{ id: "example.plugin", name: "Example", version: "1",
            builtin: false, required: false, enabled: true, error: "",
            manifest: { capabilities: [], settings: { defaults: { enabled: true },
                schema: [{ key: "enabled", type: "bool", label: "Enabled" }] } } }]
        property var pluginThemes: []
        property string pluginTheme: ""
        property int pluginsGeneration: 0
        property int faceVersion: 0
        readonly property var bar: barModel
        readonly property var dock: dockModel
        readonly property var settings: null
        readonly property var defaultCcControls: Helpers.defaultCcControls
        readonly property string configDir: ""
        readonly property string version: "test"
        function asset(name) { return "/tmp/assets/" + name; }
        function parseKeyValues(text, multiKeys) { return Helpers.parseKeyValues(text, multiKeys); }
        function formatDateTime(dt, use24h, showSeconds) { return Helpers.formatDateTime(dt, use24h, showSeconds); }
        function pickFile() { return false; }
        function openTerminal() {}
        function bumpFace() {}
        function push() { return false; }
        function pop() { return false; }
        function setBar() {}
        function setInput() {}
        function setPower() {}
        function setNotifications() {}
        function setSpotlight() {}
        function setSystem() {}
        function setState() {}
        function setDock() {}
        function setDockForScreen() {}
        function setTitlebars() {}
        function setPluginEnabled() {}
        function setPluginTheme() {}
        function resetAll() {}
    }

    property var queue: []
    property int cursor: 0
    property int passed: 0
    property var failures: []
    property int exitCode: 0

    // Qt.exit() during Component.onCompleted drops buffered console output.
    // Let the event loop turn once so the per-page lines and the summary flush.
    Timer {
        id: exitTimer
        interval: 50
        onTriggered: Qt.exit(host.exitCode)
    }

    Component.onCompleted: {
        var q = [];
        for (var i = 0; i < Registry.routes.length; i++) {
            var route = Registry.routes[i];
            var source = Registry.sourceFor(route);
            var item = { id: route.id, source: source, route: route };
            if (source === "") fail(item, "registry route has no QML source");
            else q.push(item);
        }
        queue = q;
        next();
    }

    function next() {
        if (cursor >= queue.length) { finish(); return; }
        var item = queue[cursor++];
        var component = Qt.createComponent(pagesBase + item.source);
        if (component.status === Component.Error) {
            fail(item, component.errorString());
            component.destroy();
            next();
            return;
        }
        if (component.status === Component.Loading) {
            component.statusChanged.connect(function () {
                if (component.status === Component.Ready) instantiate(component, item);
                else if (component.status === Component.Error) {
                    fail(item, component.errorString());
                    component.destroy();
                    next();
                }
            });
            return;
        }
        instantiate(component, item);
    }

    function instantiate(component, item) {
        var object = component.createObject(host, {
            ctx: stubCtx,
            route: item.route,
            routeProps: ({})
        });
        if (!object) {
            fail(item, "createObject returned null");
        } else {
            passed++;
            console.log("PAGE OK " + item.id + " " + item.source);
            object.destroy();
        }
        component.destroy();
        next();
    }

    function fail(item, message) {
        failures.push(item.id);
        console.error("PAGE FAIL " + item.id + " " + item.source + ": " + message);
    }

    function finish() {
        if (queue.length === 0 || passed !== queue.length || failures.length > 0) {
            console.error("settings-pages: " + passed + " of " + queue.length + " planned pages loaded, " + failures.length
                + " failed (" + failures.join(", ") + ")");
            exitCode = 1;
        } else {
            console.log("settings-pages: " + passed + " pages loaded");
        }
        exitTimer.running = true;
    }
}
