import QtQuick
import Quickshell
import Quickshell.Io
import LerpSystem
import LerpCore.I18n
import "settings/PageHelpers.js" as Helpers

// Dock facade for Settings: store-backed settings plus display and pin state over shell IPC.
QtObject {
    id: facade

    property var store: null
    property var settingsWindow: null
    property var bar: null
    property bool eagerRefresh: true
    readonly property string activeRoute: settingsWindow && settingsWindow.routeId !== undefined
        ? String(settingsWindow.routeId) : ""

    readonly property var dockData: (store && store.dock) || ({})
    readonly property var barData: (store && store.bar) || ({})

    // Per-screen auto-scale; global autoUiScale tracks the primary screen so a small secondary display does not shrink it.
    function autoUiScaleFor(screen) {
        if (!screen || !(screen.width > 0) || !(screen.height > 0)) return 1;
        return Math.max(0.7, Math.min(1, Math.min(screen.width / 1024, screen.height / 600)));
    }
    function primaryScreen() {
        var screens = Quickshell.screens;
        if (!screens || screens.length === 0) return null;
        var primaryName = facade.monitorPrimary || "";
        if (primaryName !== "") {
            for (var i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name === primaryName) return screens[i];
            }
        }
        return screens[0];
    }
    function uiScaleFor(screen) {
        var autoS = barData.uiScaleAuto !== false ? autoUiScaleFor(screen || primaryScreen()) : 1;
        return Math.max(0.5, Math.min(1.25, autoS * (barData.uiScaleManual !== undefined ? barData.uiScaleManual : 1)));
    }
    readonly property real autoUiScale: autoUiScaleFor(primaryScreen())
    readonly property real uiS: uiScaleFor(primaryScreen())
    readonly property bool darkMode: barData.darkMode !== false
    readonly property string fontFamily: barData.fontFamily || "Inter"
    readonly property string accent: barData.accent || "#0a84ff"
    readonly property string appearanceMode: barData.appearanceMode || "dark"
    readonly property string userName: Quickshell.env("USER") || ""
    readonly property bool dockDark: darkMode
    readonly property bool dockEnabled: dockData.dockEnabled !== false
    readonly property bool desktopIcons: dockData.desktopIcons === true
    readonly property int desktopIconSize: dockData.desktopIconSize || 64
    readonly property int iconSize: dockData.iconSize || 52
    readonly property real magnification: dockData.magnification || 1.7
    readonly property bool magnificationEnabled: dockData.magnificationEnabled !== false
    readonly property real spacing: dockData.spacing !== undefined ? dockData.spacing : 6
    readonly property real margin: dockData.margin !== undefined ? dockData.margin : 6
    readonly property real cornerRadius: dockData.cornerRadius !== undefined ? dockData.cornerRadius : 18
    readonly property string hideMode: dockData.hideMode || "smart"
    readonly property int hideDelay: dockData.hideDelay !== undefined ? dockData.hideDelay : 450
    readonly property bool showTrash: dockData.showTrash !== false
    readonly property bool showLabels: dockData.showLabels !== false
    readonly property bool showIndicators: dockData.showIndicators !== false
    readonly property bool showThumbs: dockData.showThumbs !== false
    readonly property bool windowCapture: dockData.windowCapture !== false
    readonly property bool bounceOnLaunch: dockData.bounceOnLaunch !== false
    readonly property bool iconTint: dockData.iconTint === true
    readonly property string iconTintColor: dockData.iconTintColor || "#0a84ff"
    readonly property real iconTintStrength: dockData.iconTintStrength || 1.0
    readonly property var pinnedFolders: dockData.pinnedFolders || []
    property var items: []
    readonly property string monitor: dockData.monitor || ""
    readonly property string wallpaperPath: barData.wallpaperPath || ""
    readonly property var tintChoices: ["#0a84ff", "#bf5af2", "#ff375f", "#30d158", "#ff9f0a", "#64d2ff", "#8e8e93"]

    readonly property var glassOpacity: store && store.glass && store.glass.opacity !== undefined
        ? store.glass.opacity : 0.42

    property string pinError: ""
    property string pickerError: ""
    property int _portalPickId: 0
    function pickFolderToPin() {
        facade.pickerError = "";
        if (typeof PortalDialogs !== "undefined" && PortalDialogs
                && typeof PortalDialogs.pickFolder === "function") {
            var id = PortalDialogs.pickFolder(I18n.tr("Choose folder"), Quickshell.env("HOME") || "");
            if (id > 0) {
                facade._portalPickId = id;
                return;
            }
        }
        if (!pickProc.running) pickProc.running = true;
    }
    property Connections portalPickConnections: Connections {
        target: PortalDialogs
        ignoreUnknownSignals: true
        function onFolderPicked(requestId, path, ok) {
            if (requestId !== facade._portalPickId) return;
            facade._portalPickId = 0;
            if (ok && path !== "") facade.pinFolder(path);
        }
    }
    function pinFolder(path) {
        if (!facade.store || !path) return;
        var list = (dockData.pinnedFolders || []).slice();
        if (list.indexOf(path) < 0) list.push(path);
        facade.store.patch("dock", { pinnedFolders: list });
    }
    function unpinFolder(path) {
        if (!facade.store) return;
        facade.store.patch("dock", {
            pinnedFolders: (dockData.pinnedFolders || []).filter(x => x !== path)
        });
    }
    function resetPins() { dockCall(["reset"]); pinRefresh.restart(); }
    function togglePin(item) {
        if (!item || !item.key) return;
        dockCall(["unpin", String(item.key)]);
        pinRefresh.restart();
    }
    function iconSrc(icon) {
        var fallback = "application-x-executable";
        if (!icon) return Quickshell.iconPath(fallback);
        if (icon.indexOf("/") === 0) return "file://" + icon;
        return Quickshell.iconPath(icon, fallback);
    }

    function setAppearance(mode) {
        if (["light", "dark", "auto"].indexOf(mode) < 0) return;
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "appearance", "set", mode]);
    }
    function setLook(key, value) {
        if (!facade.store) return;
        if (key === "glassOpacity") {
            facade.store.patch("glass", { opacity: value });
            return;
        }
        facade.store.patch("bar", { [key]: value });
    }
    // Cache last display IPC snapshot so property reads never spawn a process.
    property var displayState: ({})
    property string displayError: ""
    readonly property var monList: displayState.monList || []
    readonly property string monitorPrimary: displayState.monitorPrimary || ""
    readonly property string pendingOut: displayState.pendingOut || ""
    readonly property real pendingScale: Number(displayState.pendingScale) || 0
    readonly property int revertLeft: displayState.revertLeft || 0
    readonly property bool settingsOpen: facade.settingsWindow
        ? facade.settingsWindow.visible === true : false

    function cleanText(raw) {
        return String(raw || "").replace(/\s+/g, " ").trim();
    }
    function applyDisplaySnapshot(text) {
        try {
            var o = Helpers.parseIpcJson(text);
            if (!o || typeof o !== "object") throw new Error("not an object");
            facade.displayState = o;
            facade.displayError = "";
            return true;
        } catch (e) {
            facade.displayError = I18n.tr("The desktop shell returned an unreadable display snapshot.");
            return false;
        }
    }
    function liveCall(args) {
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "live"].concat(args));
    }
    function dockCall(args) {
        Quickshell.execDetached(["qs", "-c", "Lerp", "ipc", "call", "dock"].concat(args));
    }
    function refreshPins() { if (!pinQuery.running) pinQuery.running = true; }
    property Process pinQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "dock", "pinDetails"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var rows = Helpers.parseIpcJson(text);
                    if (!Array.isArray(rows)) throw new Error("not a list");
                    facade.items = rows;
                    facade.pinError = "";
                } catch (e) {
                    facade.pinError = I18n.tr("The desktop shell returned an unreadable Dock pin list.");
                }
            }
        }
        stderr: StdioCollector { id: pinErr }
        onExited: (code, status) => {
            if (code === 0) return;
            facade.pinError = facade.cleanText(pinErr.text)
                || I18n.tr("The desktop shell did not answer the Dock pin query.");
        }
    }
    property Timer pinRefresh: Timer { interval: 700; onTriggered: facade.refreshPins() }
    function refreshDisplays() {
        if (!displayQuery.running) displayQuery.running = true;
    }
    // Fast refresh surfaces pending/keep banner state immediately; settled refresh catches Hyprland's post-commit snapshot.
    function scheduleDisplayRefresh(settled) {
        displayRefreshFast.restart();
        if (settled) displayRefresh.restart();
    }
    function refreshMons() { facade.liveCall(["displayRefresh"]); scheduleDisplayRefresh(false); }
    function tryMode(out, mode) {
        facade.liveCall(["displayTryMode", String(out), String(mode)]);
        scheduleDisplayRefresh(true);
    }
    function tryPosition(out, pos) {
        facade.liveCall(["displayTryPosition", String(out), String(pos)]);
        scheduleDisplayRefresh(true);
    }
    function tryScale(out, scale) {
        facade.liveCall(["displayTryScale", String(out), String(scale)]);
        scheduleDisplayRefresh(true);
    }
    function setScale(out, scale) {
        facade.liveCall(["displaySetScale", String(out), String(scale)]);
        scheduleDisplayRefresh(true);
    }
    function keepMode() { facade.liveCall(["displayKeep"]); scheduleDisplayRefresh(false); }
    function revertMode() { facade.liveCall(["displayRevert"]); scheduleDisplayRefresh(true); }
    function setPrimary(name) {
        facade.liveCall(["displaySetPrimary", String(name)]);
        scheduleDisplayRefresh(false);
    }

    function routeNeedsDisplays(route) {
        return route === "displays" || route === "display-monitor" || route === "dock" || route === "dock-behavior";
    }
    function routeNeedsPins(route) {
        return route === "apps" || route === "dock-appearance";
    }
    function syncRouteRefresh() {
        if (!facade.settingsOpen) return;
        if (facade.eagerRefresh || routeNeedsDisplays(facade.activeRoute))
            facade.refreshDisplays();
        if (facade.eagerRefresh || routeNeedsPins(facade.activeRoute))
            facade.refreshPins();
    }

    // Poll only while a display/dock/apps route is active; tick at 1s during a mode-revert countdown.
    onActiveRouteChanged: if (!facade.eagerRefresh) facade.syncRouteRefresh()
    onSettingsOpenChanged: if (facade.settingsOpen) facade.syncRouteRefresh()
    property Connections screenConnections: Connections {
        target: Quickshell
        ignoreUnknownSignals: true
        function onScreensChanged() {
            if (facade.settingsOpen && (facade.eagerRefresh || facade.routeNeedsDisplays(facade.activeRoute)))
                facade.refreshDisplays();
        }
    }
    property Timer displayPoll: Timer {
        interval: 7000
        repeat: true
        running: facade.settingsOpen
            && (facade.eagerRefresh || facade.routeNeedsDisplays(facade.activeRoute) || facade.routeNeedsPins(facade.activeRoute))
        onTriggered: facade.syncRouteRefresh()
    }
    property Timer displayCountdown: Timer {
        interval: 1000
        repeat: true
        running: facade.settingsOpen && facade.pendingOut !== ""
        onTriggered: facade.refreshDisplays()
    }
    property Timer displayRefreshFast: Timer {
        interval: 250
        onTriggered: facade.refreshDisplays()
    }
    property Timer displayRefresh: Timer {
        interval: 1100
        onTriggered: facade.refreshDisplays()
    }
    property Process displayQuery: Process {
        command: ["qs", "-c", "Lerp", "ipc", "call", "live", "displays"]
        stdout: StdioCollector {
            onStreamFinished: facade.applyDisplaySnapshot(text)
        }
        stderr: StdioCollector { id: displayErr }
        onExited: (code, status) => {
            if (code === 0) return;
            facade.displayError = facade.cleanText(displayErr.text)
                || I18n.tr("The desktop shell did not answer the display query.");
        }
    }

    property Process pickProc: Process {
        command: Helpers.pickFileCommand(I18n.tr("Choose folder"), "directory")
        stdout: StdioCollector {
            id: pickOut
            onStreamFinished: {
                var p = text.trim();
                if (p === "__NOPICKER__") {
                    facade.pickerError = I18n.tr("No file picker is installed. Install zenity or kdialog to add a folder.");
                    return;
                }
                if (p !== "" && p !== "__CANCEL__") facade.pinFolder(p);
            }
        }
        stderr: StdioCollector { id: pickErr }
        onExited: (code, status) => {
            if (code === 0) return;
            var detail = facade.cleanText(pickErr.text);
            if (detail !== "") facade.pickerError = detail;
        }
    }

    Component.onCompleted: {
        if (facade.eagerRefresh) {
            facade.refreshDisplays();
            facade.refreshPins();
        }
    }
}
