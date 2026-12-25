pragma ComponentBehavior: Bound

import QtQuick
import UI
import Quickshell
import Lerp.Core
import Lerp.Settings
import "components"
import "components/dock"
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Lerp.Files
import "components/DockCycle.js" as DockCycle

Scope {
    id: root

    property ShellState hub: null
    property bool dockEnabled: true
    property bool settingsEnabled: true
    property bool desktopIcons: true
    property int desktopIconSize: 64
    property Bar bar: hub ? (hub.bar as Bar) : null
    readonly property string userName: XdgDirs.userName

    readonly property var monList: DisplayService.monList
    readonly property var monitorPrimary: DisplayService.monitorPrimary

    function refreshMons(): void { DisplayService.refresh(); }
    function setPrimary(name: string): void { DisplayService.setPrimary(name); }

    readonly property var dockCfgCache: ({})

    function dockForScreen(name: string): var { return dockCfgFor(name); }

    function dockCfgFor(name) {
        var gen = Settings.generation;
        if (root.dockCfgCache._gen !== gen) {
            for (var ck in root.dockCfgCache) delete root.dockCfgCache[ck];
            root.dockCfgCache._gen = gen;
        }
        var key = String(name || "");
        if (root.dockCfgCache[key] === undefined) {
            var raw = Settings.forScreen("dock", key);
            root.dockCfgCache[key] = (raw && typeof raw === "object") ? raw : ({});
        }
        var base = root.dockCfgCache[key], eff = ({});
        for (var k in base) eff[k] = base[k];
        if (root.litePolicy) { eff.desktopIcons = false; eff.showThumbs = false; eff.windowCapture = false; }
        if (Settings.glass && Settings.glass.reduceTransparency === true) eff.windowCapture = false;
        if (root.reduceMotionPolicy) { eff.magnificationEnabled = false; eff.bounceOnLaunch = false; }
        return eff;
    }

    readonly property bool previewHold: hub ? !!hub.previewHold : false

    function setAppearance(mode: string): void { AppearanceService.setAppearance(mode); }
    function setLook(k: string, v: var): void { var o = {}; o[k] = v; Settings.patch("bar", o); }

    property string monitor: ""
    property int iconSize: 52
    property real magnification: 1.7
    property int spacing: 6
    property int hPad: 10
    property int topPad: 8
    property int bottomPad: 9
    property int cornerRadius: 26
    readonly property real uiS: bar ? bar.uiScale : 1
    function uiScaleFor(screen: ShellScreen): real {
        return (bar && bar.uiScaleFor) ? bar.uiScaleFor(screen) : uiS;
    }
    property int margin: 6
    readonly property bool darkMode: AppearanceService.darkMode
    readonly property bool dockDark: root.darkMode
    readonly property string appearanceMode: AppearanceService.appearanceMode

    property string dockStyle: "blur"
    readonly property real glassRim: GlassPolicy.rim
    readonly property real glassGrain: GlassPolicy.grain
    readonly property real glassLiquid: GlassPolicy.liquid
    readonly property real glassOpacity: GlassPolicy.opacity
    property real glassBlur: 5
    property bool glassDebug: false
    readonly property string wallpaperPath: WallpaperService.wallpaperPath

    property string hideMode: "smart"
    property bool showTrash: true
    readonly property string fontFamily: Settings.barTyped.fontFamily || "Inter"
    readonly property string boldFontFamily: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"

    function fontForWeight(weight: int, regularFamily: var): string { return Theme.fontForWeight(weight, regularFamily); }

    property bool magnificationEnabled: true
    property bool showLabels: true
    property bool showIndicators: true
    property bool bounceOnLaunch: true
    property bool showThumbs: true
    property bool windowCapture: true
    property int hideDelay: 450

    readonly property color accent: Settings.barTyped.accent || "#FF402C"
    property bool iconTint: false
    property string iconTintColor: "#FF402C"
    property real iconTintStrength: 1.0

    readonly property var tintChoices: [
        { name: "Blue", c: "#0a84ff" }, { name: "Purple", c: "#bf5af2" }, { name: "Pink", c: "#ff375f" }, { name: "Red", c: "#ff453a" },
        { name: "Orange", c: "#ff9f0a" }, { name: "Yellow", c: "#ffd60a" }, { name: "Green", c: "#30d158" }, { name: "Teal", c: "#40c8e0" },
        { name: "Graphite", c: "#8e8e93" }, { name: "White", c: "#ffffff" }, { name: "Black", c: "#1c1c1e" }
    ]

    property var pinnedFolders: []

    readonly property real effMag: (magnificationEnabled && !root.reduceMotionPolicy) ? magnification : 1
    readonly property real labelK: Math.max(0.7, Math.min(2.2, iconSize / 52))
    readonly property int bgHeight: iconSize + topPad + bottomPad
    readonly property int sepWidth: 9
    readonly property real magRadius: (iconSize + spacing) * 2.6
    readonly property int menuRoom: 0
    readonly property int windowHeight: Math.ceil((margin + bgHeight + iconSize * (effMag - 1) + 72 + menuRoom) / 4) * 4
    readonly property string configDir: Paths.config("lerp/dock")

    readonly property var dockPluginItems: Plugins.dockItems
    readonly property bool hasDockPlugins: !!(dockPluginItems && dockPluginItems.length > 0)
    readonly property int dockPluginSpacing: Math.max(2, Math.round(spacing / 2))
    readonly property real dockPluginsWidth: hasDockPlugins ? dockPluginItems.length * iconSize + (dockPluginItems.length - 1) * dockPluginSpacing : 0
    readonly property real dockPluginsRoom: hasDockPlugins ? dockPluginsWidth + spacing : 0

    property var launching: ({})
    readonly property int leaveMs: 340
    property int rebuildTick: 0
    property var items: []
    property string itemsSig: ""
    property string _winsSig: ""
    property var dockAppPrefix: []
    property var dockAppTail: []
    property var dockWins: ({})

    function markLaunching(key: string): void {
        if (!key) return;
        var next = ({});
        for (var lk in launching) next[lk] = launching[lk];
        next[key] = Date.now();
        launching = next;
        pruneTimer.restart();
    }

    function openPrefs(pane: var): void {
        if (!settingsEnabled) return;
        Surfaces.openSettings(pane || "general");
    }

    function togglePrefs(pane: var): void {
        if (!settingsEnabled) return;
        if (pane === undefined || pane === "") { Surfaces.toggleSettings(); return; }
        Surfaces.openSettings(pane);
    }

    DockPinStore { id: pinStore; host: root }
    readonly property alias defaultPinned: pinStore.defaultPinned
    property alias pinned: pinStore.pinned
    property alias writingPins: pinStore.writingPins
    property alias pinReloadPending: pinStore.pinReloadPending
    property alias dockDropRects: pinStore.dockDropRects
    function pinKey(v: var): string { return pinStore.pinKey(v); }
    function dedupePins(list: var): var { return pinStore.dedupePins(list); }
    function pinEntry(id: var): DesktopEntry { return pinStore.pinEntry(id); }
    function canonicalPins(list: var): var { return pinStore.canonicalPins(list); }
    function persistPins(list: var): void { pinStore.persistPins(list); }
    function resetPins(): void { pinStore.resetPins(); }
    function isPinned(id: string): bool { return pinStore.isPinned(id); }
    function togglePin(item: var): void { pinStore.togglePin(item); }
    function setDockDropRect(name: string, rect: var): void { pinStore.setDockDropRect(name, rect); }
    function canPinAt(name: string, x: real, y: real): bool { return pinStore.canPinAt(name, x, y); }
    function pinApp(entry: var, at: var): bool { return pinStore.pinApp(entry, at); }
    function reorderPinned(source: var, from: var, to: var): void { pinStore.reorderPinned(source, from, to); }
    function resetAppsSlot(): void { pinStore.resetAppsSlot(); }

    DockPinDragState { id: pinDrag; host: root }
    property alias pinDragActive: pinDrag.pinDragActive
    property alias pinDragScreen: pinDrag.pinDragScreen
    property alias pinDragX: pinDrag.pinDragX
    property alias pinDragEntry: pinDrag.pinDragEntry
    property alias pinDropIndexes: pinDrag.pinDropIndexes
    property alias pinDropCommit: pinDrag.pinDropCommit
    property alias pinDropFull: pinDrag.pinDropFull
    function beginPinDrag(screenName: string, globalX: real, entry: var): void { pinDrag.beginPinDrag(screenName, globalX, entry); }
    function updatePinDrag(screenName: string, globalX: real): void { pinDrag.updatePinDrag(screenName, globalX); }
    function setPinDropIndex(screenName: string, idx: int): void { pinDrag.setPinDropIndex(screenName, idx); }
    function dropPin(screenName: string): bool { return pinDrag.dropPin(screenName); }
    function clearPinDrag(defer: bool): void { pinDrag.clearPinDrag(defer); }
    function beginDropCommit(): void { pinDrag.beginDropCommit(); }
    function endDropCommit(): void { pinDrag.endDropCommit(); }

    function raiseWindow(tl) {
        if (!tl) return;
        var h = hyprFor(tl), raw = h && h.address ? String(h.address).trim().toLowerCase() : "";
        if (raw && raw.indexOf("0x") !== 0) raw = "0x" + raw;
        var addr = /^0x[0-9a-f]+$/.test(raw) ? raw : "";
        if (addr && (h.minimized === true || (h.lastIpcObject && h.lastIpcObject.minimized === true))) {
            Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
            return;
        }
        if (tl.activate) { tl.activate(); return; }
        if (addr) Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
    }

    function springApp(item, screenName) {
        if (!item) return;
        if (item.kind === "win") {
            if (item.tl) raiseWindow(item.tl);
            return;
        }
        var de = item;
        if (item.kind === "app") {
            if (item.special) return;
            var wins = orderWindows(windowsFor(item.key), screenName);
            if (wins.length > 0) {
                var target = wins[0];
                if (target.activated && wins.length > 1) {
                    for (var i = 1; i < wins.length; i++) {
                        if (wins[i] && !wins[i].activated) { target = wins[i]; break; }
                    }
                }
                raiseWindow(target);
                return;
            }
            de = lookup(item.entry && item.entry.id ? item.entry.id : item.key) || item.entry;
            if (!de) {
                if (item.key) Quickshell.execDetached(["gtk-launch", item.key]);
                return;
            }
        }
        var k = pinKey(de.id || item.key || de);
        if (k) {
            var next = ({});
            for (var lk in launching) next[lk] = launching[lk];
            next[k] = Date.now(); launching = next; pruneTimer.restart();
        }
        launchDesktopEntry(de);
    }

    function openDroppedFiles(entry, urls) {
        if (!entry) return;
        var de = entry;
        if (entry.kind === "app") {
            if (entry.special) return;
            de = lookup(entry.entry && entry.entry.id ? entry.entry.id : entry.key) || entry.entry;
        } else if (entry.kind === "win") {
            de = entry.tl ? lookup(appOf(entry.tl)) : null;
        }
        if (!de) return;
        var paths = [], arr = Array.isArray(urls) ? urls : [];
        for (var i = 0; i < arr.length; i++) { var p = urlToPath(arr[i]); if (p) paths.push(p); }
        if (paths.length === 0) { launchDesktopEntry(de); return; }
        var cmd = de.command || [];
        if (cmd && cmd.length > 0) {
            var argv = [], substituted = false;
            for (var j = 0; j < cmd.length; j++) {
                var tok = String(cmd[j]);
                if (tok === "%f" || tok === "%u") { argv.push(paths[0]); substituted = true; }
                else if (tok === "%F" || tok === "%U") { for (var pi = 0; pi < paths.length; pi++) argv.push(paths[pi]); substituted = true; }
                else if (tok === "%i" || tok === "%c" || tok === "%k") continue;
                else if (tok.indexOf("%") >= 0) {
                    var rep = tok.replace(/%[fFuU]/g, paths[0]).replace(/%[ick]/g, "");
                    if (rep) argv.push(rep);
                    if (/%[fFuU]/.test(tok)) substituted = true;
                } else argv.push(tok);
            }
            if (!substituted) for (var pk = 0; pk < paths.length; pk++) argv.push(paths[pk]);
            if (argv.length > 0) { Quickshell.execDetached(argv); return; }
        }
        if (de.id) {
            var args = ["gtk-launch", de.id];
            for (var a = 0; a < paths.length; a++) args.push(paths[a]);
            Quickshell.execDetached(args);
        }
    }

    readonly property var _dockKeys: [
        "dockEnabled", "settingsEnabled", "desktopIcons", "desktopIconSize", "iconSize", "magnification",
        "magnificationEnabled", "spacing", "margin", "cornerRadius", "hideMode", "hideDelay", "monitor",
        "showTrash", "showLabels", "showIndicators", "bounceOnLaunch", "showThumbs", "windowCapture",
        "iconTint", "iconTintColor", "iconTintStrength", "pinnedFolders"
    ]
    property var _storeSnapshot: ({})
    property var _dirtyKeys: ({})
    property bool _flushingDirty: false

    function _serializeDockVal(v: var): string {
        return Array.isArray(v) ? JSON.stringify(v) : String(v);
    }

    function _captureSnapshot(): void {
        var snap = ({});
        for (var i = 0; i < _dockKeys.length; i++) {
            var k = _dockKeys[i];
            snap[k] = _serializeDockVal(root[k]);
        }
        _storeSnapshot = snap;
    }

    function _markDirtyFromLocal(): void {
        if (!settingsReady || applyingStore) return;
        var dirty = Object.assign({}, _dirtyKeys);
        var any = false;
        for (var i = 0; i < _dockKeys.length; i++) {
            var k = _dockKeys[i];
            if (_serializeDockVal(root[k]) !== _storeSnapshot[k]) {
                dirty[k] = true;
                any = true;
            }
        }
        if (any) {
            _dirtyKeys = dirty;
            saveTimer.restart();
        }
    }

    readonly property string settingsSig: [
        dockEnabled, settingsEnabled, desktopIcons, desktopIconSize, iconSize, magnification, magnificationEnabled,
        spacing, margin, cornerRadius, hideMode, hideDelay, monitor, showTrash,
        showLabels, showIndicators, bounceOnLaunch, showThumbs, windowCapture, iconTint, iconTintColor,
        iconTintStrength, JSON.stringify(pinnedFolders)
    ].join("|")

    onSettingsSigChanged: _markDirtyFromLocal()
    onShowTrashChanged: { rebuild(); if (showTrash) trashCheck(); }
    onPinnedFoldersChanged: { probePinnedPaths(); rebuild(); _markDirtyFromLocal(); }
    onShowThumbsChanged: rebuild()
    onWindowCaptureChanged: rebuild()

    property bool settingsReady: false
    property bool applyingStore: false

    function saveSettings(): void {
        var keys = Object.keys(_dirtyKeys);
        if (keys.length === 0) return;
        var o = ({});
        var snap = Object.assign({}, _storeSnapshot);
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i];
            o[k] = root[k];
            snap[k] = _serializeDockVal(root[k]);
        }
        _dirtyKeys = ({});
        _storeSnapshot = snap;
        Settings.patch("dock", o);
    }

    function applySettings(o: var): void {
        if (!o || typeof o !== "object") return;
        var keys = _dockKeys;
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i];
            if (o[k] !== undefined) { try { root[k] = o[k]; } catch (err) {} }
        }
        _captureSnapshot();
    }

    function applyGlass(): void {
        var m = GlassPolicy.mode;
        root.dockStyle = m === "liquid" ? "liquid" : (m === "frost" ? "blur" : "off");
        root.glassBlur = Settings.glassTyped.blur;
        root.glassDebug = Settings.glassTyped.debug;
    }

    function loadSettings(): void {
        if (!Settings.ready || root.settingsReady) return;
        root.applyFromStore(); root.applyGlass(); root.settingsReady = true;
        if (root.dockStyle !== "off") root.startGlass();
    }

    readonly property bool litePolicy: Settings.barTyped.profile === "lite"
    readonly property bool reduceMotionPolicy: Settings.barTyped.reduceMotion
    readonly property bool capturePolicy: !root.litePolicy && !Settings.glassTyped.reduceTransparency
    onLitePolicyChanged: if (settingsReady) rebuild()
    onCapturePolicyChanged: if (settingsReady) rebuild()

    function applyFromStore(): void {
        root.applyingStore = true; root.applySettings(Settings.dock);
        root.applyingStore = false; root.rebuild();
    }

    Connections {
        target: SettingsStore
        function onDockChanged() {
            if (!root.settingsReady || root.applyingStore || root._flushingDirty) return;
            if (saveTimer.running) {
                saveTimer.stop();
                root._flushingDirty = true;
                root.saveSettings();
                root._flushingDirty = false;
            }
            root.applyFromStore();
        }
        function onGlassChanged(): void {
            if (!root.settingsReady) return;
            root.applyGlass();
        }
    }

    Connections {
        target: GlassPolicy
        function onModeChanged(): void {
            if (!root.settingsReady) return;
            root.applyGlass();
        }
    }

    Timer { id: loadTimer; interval: 0; repeat: false; running: true; onTriggered: root.loadSettings() }
    Timer { id: saveTimer; interval: 400; repeat: false; onTriggered: root.saveSettings() }

    readonly property string appsIconPath: Paths.asset("apps-dock.svg")
    readonly property string logoPath: Paths.asset("lerp-logo.svg")

    readonly property bool trashFull: Trash.full
    function trashCheck(): void { Trash.refresh(); }
    function emptyTrash(): void { if (Trash.empty()) AppHelpers.playSound("trash", 0.8); }

    DockWindowController {
        id: winCtrl
        host: root
        iconSize: root.iconSize
        uiS: root.uiS
        appsIconPath: root.appsIconPath
        logoPath: root.logoPath
        trashFull: root.trashFull
        litePolicy: root.litePolicy
        capturePolicy: root.capturePolicy
    }
    property alias winIdList: winCtrl.winIdList
    property alias winIdNext: winCtrl.winIdNext
    property alias windowTick: winCtrl.windowTick
    onWindowTickChanged: root.rebuild()
    function scheduleWindowTick(): void { winCtrl.scheduleWindowTick(); }
    function isShellApp(appId: string): bool { return winCtrl.isShellApp(appId); }
    function lookup(appId: string): DesktopEntry { return winCtrl.lookup(appId); }
    function keyOf(appId: string): string { return winCtrl.keyOf(appId); }
    function winIdFor(tl: Toplevel): int { return winCtrl.winIdFor(tl); }
    function winAge(tl: Toplevel): real { return winCtrl.winAge(tl); }
    function iconSrc(icon: string, logicalPx: real): string { return winCtrl.iconSrc(icon, logicalPx); }
    function cellIconSrc(it: var, logicalPx: real): string { return winCtrl.cellIconSrc(it, logicalPx); }
    function appOf(tl: Toplevel): string { return winCtrl.appOf(tl); }
    function hyprFor(tl: Toplevel): var { return winCtrl.hyprFor(tl); }
    function windowsFor(key: string): var { return winCtrl.windowsFor(key); }
    function focusOrToggleWindow(tl: Toplevel): void { winCtrl.focusOrToggleWindow(tl); }
    function launchDesktopEntry(entry: var): void { winCtrl.launchDesktopEntry(entry); }
    function activate(item: var, forceNew: bool, screenName: string): void { winCtrl.activate(item, forceNew, screenName); }
    function menuFor(item: var, screenName: string): var { return winCtrl.menuFor(item, screenName); }

    DockMonitorTracker { id: monitorTracker; host: root }
    property alias busyMonitors: monitorTracker.busyMonitors
    property alias monData: monitorTracker.monData
    property alias winOwner: monitorTracker.winOwner
    function refreshBusy(): void { monitorTracker.refreshBusy(false); }
    function computeBusy(clients: var): void { monitorTracker.computeBusy(clients); }
    function setDockRect(monName: string, x: real, w: real, h: real): void { monitorTracker.setDockRect(monName, x, w, h); }
    function clearDockRect(monName: string): void { monitorTracker.clearDockRect(monName); }
    function monitorSnapshot(name: string): var { return monitorTracker.monitorSnapshot(name); }
    function screenForName(name: string): ShellScreen { return monitorTracker.screenForName(name); }
    function previewWorkspaceId(name: string): int { return monitorTracker.previewWorkspaceId(name); }
    function activeWorkspaceIds(name: string): var { return monitorTracker.activeWorkspaceIds(name); }
    function workspaceIdOf(tl: Toplevel): int { return monitorTracker.workspaceIdOf(tl); }
    function monitorNameOf(tl: Toplevel): string { return monitorTracker.monitorNameOf(tl); }
    function orderWindows(wins: var, screenName: string): var { return monitorTracker.orderWindows(wins, screenName); }
    function preferredWindow(key: string, screenName: string): Toplevel { return monitorTracker.preferredWindow(key, screenName); }

    property var wheelAcc: DockCycle.wheelState()

    function wheelCycle(item: var, ev: var, screenName: string): bool {
        if (!item || !item.key || item.special || (item.kind !== "app" && item.kind !== "win")) return false;
        var stepRes = DockCycle.wheelStep(wheelAcc, DockCycle.wheelUnits(ev), Date.now());
        wheelAcc = stepRes.state;
        var wins = windowsFor(item.key);
        if (!stepRes.steps || wins.length < 2) return false;
        var addrs = [], byAddr = ({}), active = "";
        for (var i = 0; i < wins.length; i++) {
            var h = hyprFor(wins[i]);
            if (!h) continue;
            var a = AppHelpers.normalizeAddress(h.address, true);
            if (!a) continue;
            addrs.push(a); byAddr[a] = h;
            if (wins[i].activated) active = a;
        }
        var target = DockCycle.cycleTarget(addrs, active, stepRes.steps);
        if (!target) return false;
        var ipc = byAddr[target].lastIpcObject, sel = 'window = "address:' + target + '"';
        if (ipc && ipc.minimized === true) {
            Hyprland.dispatch('hl.dsp.window.minimize({ action = "unset", ' + sel + ' })');
            Hyprland.dispatch('hl.dsp.focus({ ' + sel + ' })');
        } else {
            Hyprland.dispatch('hl.dsp.focus({ ' + sel + ' })');
        }
        return true;
    }

    signal stackRequest(string path)

    DockFolderStore { id: folderStore; host: root }
    property alias stackPath: folderStore.stackPath
    property alias stackFiles: folderStore.stackFiles
    property alias pinnedPathInfo: folderStore.pinnedPathInfo
    function loadStack(path: string): void { folderStore.loadStack(path); }
    function pinFolder(p: string): void { folderStore.pinFolder(p); }
    function unpinFolder(p: string): void { folderStore.unpinFolder(p); }
    function openPinnedFile(p: string): void { folderStore.openPinnedFile(p); }
    function probePinnedPaths(): void { folderStore.probePinnedPaths(); }
    function probeDragUrls(urls: var): void { folderStore.probeDragUrls(urls); }
    function typeIcon(icon: string, generic: string): string { return folderStore.typeIcon(icon, generic); }
    function pickFolderToPin(cb: var): void { folderStore.pickFolderToPin(cb); }

    function urlToPath(u) {
        var s = String(u || "");
        if (s.indexOf("file://") !== 0) return "";
        s = s.substring(7);
        try { s = decodeURIComponent(s); } catch (e) {}
        return s.length > 1 ? s.replace(/\/+$/, "") : s;
    }

    function pinDroppedUrls(urls, at) {
        var add = [], pinnedAny = false, arr = Array.isArray(urls) ? urls : [];
        for (var i = 0; i < arr.length; i++) {
            var p = urlToPath(arr[i]);
            if (p === "") continue;
            if (/\.desktop$/i.test(p)) { var e = pinEntry(p.split("/").pop()); if (e) { pinApp(e); pinnedAny = true; continue; } }
            if (pinnedFolders.indexOf(p) < 0 && add.indexOf(p) < 0) add.push(p);
        }
        if (add.length > 0) {
            var out = pinnedFolders.slice(), pos = (at === undefined || at === null || at < 0) ? out.length : Math.min(out.length, at);
            Array.prototype.splice.apply(out, [pos, 0].concat(add));
            pinnedFolders = out; pinnedAny = true;
        }
        return pinnedAny;
    }

    function describePath(p: string): var {
        var o = PathInfo.info(p);
        if (o.kind === "f" && !o.thumb) PathInfo.requestThumbnail(p);
        return { kind: o.kind, icon: o.kind !== "f" ? "folder" : (o.thumb ? o.thumb : typeIcon(o.icon, o.genericIcon)) };
    }

    Connections {
        target: PathInfo
        function onThumbnailReady(path: string, thumb: string): void { folderStore.applyThumbnailReady(path, thumb); }
    }

    function rebuild(): void {
        var built = winCtrl.buildPrefixAndWins(pinned, launching);
        if (built.launchingChanged) launching = built.nextLaunching;
        winOwner = built.owner;

        var tail = [];
        for (var pf = 0; pf < pinnedFolders.length; pf++) {
            var fp = pinnedFolders[pf], pInfo = pinnedPathInfo[fp], isFile = !!pInfo && pInfo.kind === "f";
            tail.push({
                kind: isFile ? "file" : "folder", key: "folder:" + fp, path: fp, name: fp.split("/").pop(),
                icon: isFile ? pInfo.icon : "folder", entry: null, running: false, pinned: true, tail: true
            });
        }
        if (!built.appsPlaced) { built.appsItem.tail = true; tail.push(built.appsItem); }
        if (showTrash) tail.push({ kind: "app", key: "__trash", name: "Trash", icon: "user-trash", entry: null, running: false, pinned: true, special: "trash", tail: true });

        var appParts = built.prefix.concat(tail), appSig = [];
        for (var ai = 0; ai < appParts.length; ai++) {
            var it = appParts[ai];
            appSig.push(it.kind + ":" + (it.key || "") + ":" + (it.name || "") + ":" + (it.entry ? "E" : "") + ":" + it.running + ":" + (it.pinned ? "P" : "") + ":" + (it.icon || ""));
        }
        var nextSig = appSig.join("|");
        var winParts = [];
        for (var wm in built.winsByMon) {
            var wl = built.winsByMon[wm];
            if (!wl || wl.length === 0) continue;
            var wKeys = [];
            for (var wi = 0; wi < wl.length; wi++) wKeys.push(wl[wi].key + ":" + (wl[wi].name || "") + ":" + (wl[wi].icon || ""));
            winParts.push(wm + "=" + wKeys.join(","));
        }
        winParts.sort();
        var nextWinsSig = winParts.join(";");
        var changed = false;
        if (nextSig !== itemsSig) {
            itemsSig = nextSig;
            items = appParts;
            dockAppPrefix = built.prefix;
            dockAppTail = tail;
            changed = true;
        }
        if (nextWinsSig !== _winsSig) {
            _winsSig = nextWinsSig;
            dockWins = built.winsByMon;
            changed = true;
        }
        if (changed) rebuildTick++;
    }

    readonly property string glassState: bar ? bar.glassState : "idle"
    readonly property bool nativeActive: GlassPolicy.nativeLiquid && !(bar && bar.gaming)
    readonly property bool frostActive: GlassPolicy.mode === "frost" && glassState === "ready" && !(bar && bar.gaming)
    readonly property url glassShaderUrl: bar ? bar.glassShaderUrl : Paths.fileUrl(Paths.config("lerp/liquidglass.frag.qsb"))

    Binding { target: GlassPolicy; property: "shaderReady"; value: root.glassState === "ready" }
    Binding { target: GlassPolicy; property: "shaderUrl"; value: root.glassShaderUrl }

    onDockStyleChanged: if (dockStyle !== "off") startGlass()

    function startGlass(): void {
        if (GlassPolicy.mode === "none") return;
        if (bar && bar.startGlass) bar.startGlass();
        refreshBusy();
    }

    readonly property var glassClients: hub ? hub.glassClients : []

    Component.onCompleted: { Quickshell.execDetached(["mkdir", "-p", configDir]); rebuild(); refreshBusy(); trashCheck(); }

    IpcHandler {
        target: "dock"

        function pins(): string { return JSON.stringify(root.pinned); }

        function pinDetails(): string {
            var out = [];
            for (var i = 0; i < root.items.length; i++) {
                var item = root.items[i];
                if (item.kind === "app" && item.pinned && !item.special)
                    out.push({ kind: "app", key: item.key, name: item.name, icon: item.icon, pinned: true, special: false });
            }
            return JSON.stringify(out);
        }

        function pinfolder(p: string): void { root.pinFolder(p); }
        function unpinfolder(p: string): void { root.unpinFolder(p); }
        function stack(p: string): void { root.stackRequest(p); }
        function fan(p: string): void { root.stackRequest(p); }

        function pin(id: string): void {
            var e = root.pinEntry(id);
            if (!e) return;
            var key = root.pinKey(e.id), out = root.pinned.slice(), have = false;
            for (var i = 0; i < root.pinned.length; i++) if (root.pinKey(root.pinned[i]) === key) { have = true; break; }
            if (!have) out.push(e.id);
            root.persistPins(out);
        }

        function unpin(id: string): void {
            var key = root.pinKey(id), out = [];
            for (var i = 0; i < root.pinned.length; i++) if (root.pinKey(root.pinned[i]) !== key) out.push(root.pinned[i]);
            root.persistPins(out);
        }

        function reset(): void { root.resetPins(); }
    }

    Connections { target: ToplevelManager.toplevels; function onValuesChanged(): void { root.rebuild(); settle.restart(); root.scheduleWindowTick(); } }
    Connections { target: DesktopEntries.applications; function onValuesChanged(): void { root.rebuild(); } }
    Connections { target: Quickshell; function onScreensChanged(): void { root.refreshBusy(); root.rebuild(); } }

    Timer { id: settle; interval: 350; repeat: false; onTriggered: { root.rebuild(); root.refreshBusy(); } }
    Timer { id: pruneTimer; interval: 8200; repeat: false; onTriggered: root.rebuild() }

    Variants {
        model: (root.settingsReady && root.dockEnabled) ? Quickshell.screens : []
        DockWindow {
            required property var modelData
            host: root
            screenInfo: modelData
        }
    }
}
