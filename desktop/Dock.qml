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

    property var hub: null
    property bool dockEnabled: true
    property bool settingsEnabled: true
    property bool desktopIcons: true
    property int desktopIconSize: 64
    property var bar: hub ? hub.bar : null
    readonly property string userName: XdgDirs.userName

    readonly property var monList: DisplayService.monList
    readonly property var pendingOut: DisplayService.pendingOut
    readonly property var pendingScale: DisplayService.pendingOut !== "" ? DisplayService.pendingScale : 0
    readonly property var revertLeft: DisplayService.revertLeft
    readonly property var monitorPrimary: DisplayService.monitorPrimary

    function refreshMons() { DisplayService.refresh(); }
    function tryMode(out, mode) { DisplayService.tryMode(out, mode); }
    function tryPosition(out, pos) { DisplayService.tryPosition(out, pos); }
    function tryScale(out, scale) { DisplayService.tryScale(out, scale); }
    function setScale(out, scale) { DisplayService.setScale(out, scale); }
    function keepMode() { DisplayService.keepMode(); }
    function revertMode() { DisplayService.revertMode(); }
    function setPrimary(name) { DisplayService.setPrimary(name); }

    readonly property var dockCfgCache: ({})

    function dockForScreen(name) { return dockCfgFor(name); }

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

    function setAppearance(mode) { AppearanceService.setAppearance(mode); }
    function setLook(k, v) { var o = {}; o[k] = v; Settings.patch("bar", o); }

    property string monitor: ""
    property int iconSize: 52
    property real magnification: 1.7
    property int spacing: 6
    property int hPad: 10
    property int topPad: 8
    property int bottomPad: 9
    property int cornerRadius: 26
    readonly property real uiS: bar ? bar.uiScale : 1
    function uiScaleFor(screen) {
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
    readonly property string fontFamily: (Settings.bar && Settings.bar.fontFamily) || "Inter"
    readonly property string boldFontFamily: hub && hub.boldFontFamily ? hub.boldFontFamily : "Open Runde Semibold"

    function fontForWeight(weight, regularFamily) { return Theme.fontForWeight(weight, regularFamily); }

    property bool magnificationEnabled: true
    property bool showLabels: true
    property bool showIndicators: true
    property bool bounceOnLaunch: true
    property bool showThumbs: true
    property bool windowCapture: true
    property int hideDelay: 450

    readonly property color accent: (Settings.bar && Settings.bar.accent) || "#0A84FF"
    property bool iconTint: false
    property string iconTintColor: "#0a84ff"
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

    function markLaunching(key) {
        if (!key) return;
        var next = ({});
        for (var lk in launching) next[lk] = launching[lk];
        next[key] = Date.now();
        launching = next;
        pruneTimer.restart();
    }

    function openPrefs(pane) {
        if (!settingsEnabled) return;
        Surfaces.openSettings(pane || "general");
    }

    function togglePrefs(pane) {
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
    function pinKey(v) { return pinStore.pinKey(v); }
    function dedupePins(list) { return pinStore.dedupePins(list); }
    function pinEntry(id) { return pinStore.pinEntry(id); }
    function canonicalPins(list) { return pinStore.canonicalPins(list); }
    function persistPins(list) { pinStore.persistPins(list); }
    function resetPins() { pinStore.resetPins(); }
    function isPinned(id) { return pinStore.isPinned(id); }
    function togglePin(item) { pinStore.togglePin(item); }
    function setDockDropRect(name, rect) { pinStore.setDockDropRect(name, rect); }
    function canPinAt(name, x, y) { return pinStore.canPinAt(name, x, y); }
    function pinApp(entry, at) { return pinStore.pinApp(entry, at); }
    function reorderPinned(source, from, to) { pinStore.reorderPinned(source, from, to); }
    function resetAppsSlot() { pinStore.resetAppsSlot(); }

    DockPinDragState { id: pinDrag; host: root }
    property alias pinDragActive: pinDrag.pinDragActive
    property alias pinDragScreen: pinDrag.pinDragScreen
    property alias pinDragX: pinDrag.pinDragX
    property alias pinDragEntry: pinDrag.pinDragEntry
    property alias pinDropIndexes: pinDrag.pinDropIndexes
    property alias pinDropCommit: pinDrag.pinDropCommit
    property alias pinDropFull: pinDrag.pinDropFull
    function beginPinDrag(screenName, globalX, entry) { pinDrag.beginPinDrag(screenName, globalX, entry); }
    function updatePinDrag(screenName, globalX) { pinDrag.updatePinDrag(screenName, globalX); }
    function setPinDropIndex(screenName, idx) { pinDrag.setPinDropIndex(screenName, idx); }
    function dropPin(screenName) { return pinDrag.dropPin(screenName); }
    function clearPinDrag(defer) { pinDrag.clearPinDrag(defer); }
    function beginDropCommit() { pinDrag.beginDropCommit(); }
    function endDropCommit() { pinDrag.endDropCommit(); }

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

    function _serializeDockVal(v) {
        return Array.isArray(v) ? JSON.stringify(v) : String(v);
    }

    function _captureSnapshot() {
        var snap = ({});
        for (var i = 0; i < _dockKeys.length; i++) {
            var k = _dockKeys[i];
            snap[k] = _serializeDockVal(root[k]);
        }
        _storeSnapshot = snap;
    }

    function _markDirtyFromLocal() {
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

    function saveSettings() {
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

    function applySettings(o) {
        if (!o || typeof o !== "object") return;
        var keys = _dockKeys;
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i];
            if (o[k] !== undefined) { try { root[k] = o[k]; } catch (err) {} }
        }
        _captureSnapshot();
    }

    function applyGlass() {
        var g = (Settings.glass && typeof Settings.glass === "object") ? Settings.glass : ({});
        var m = GlassPolicy.mode;
        root.dockStyle = m === "liquid" ? "liquid" : (m === "frost" ? "blur" : "off");
        root.glassBlur = (g.blur !== undefined) ? g.blur : 5;
        root.glassDebug = g.debug === true;
    }

    function loadSettings() {
        if (!Settings.ready || root.settingsReady) return;
        root.applyFromStore(); root.applyGlass(); root.settingsReady = true;
        if (root.dockStyle !== "off") root.startGlass();
    }

    readonly property bool litePolicy: Settings.bar ? Settings.bar.profile === "lite" : false
    readonly property bool reduceMotionPolicy: Settings.bar ? Settings.bar.reduceMotion === true : false
    readonly property bool capturePolicy: !root.litePolicy && !(Settings.glass && Settings.glass.reduceTransparency === true)
    onLitePolicyChanged: if (settingsReady) rebuild()
    onCapturePolicyChanged: if (settingsReady) rebuild()

    function applyFromStore() {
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
        function onGlassChanged() {
            if (!root.settingsReady) return;
            root.applyGlass();
        }
    }

    Connections {
        target: GlassPolicy
        function onModeChanged() {
            if (!root.settingsReady) return;
            root.applyGlass();
        }
    }

    Timer { id: loadTimer; interval: 0; repeat: false; running: true; onTriggered: root.loadSettings() }
    Timer { id: saveTimer; interval: 400; repeat: false; onTriggered: root.saveSettings() }

    readonly property string appsIconPath: Paths.asset("apps-dock.svg")
    readonly property string logoPath: Paths.asset("lerp-logo.svg")

    readonly property bool trashFull: Trash.full
    function trashCheck() { Trash.refresh(); }
    function emptyTrash() { if (Trash.empty()) AppHelpers.playSound("trash", 0.8); }

    DockWindowController { id: winCtrl; host: root }
    property alias winIdList: winCtrl.winIdList
    property alias winIdNext: winCtrl.winIdNext
    property alias windowTick: winCtrl.windowTick
    onWindowTickChanged: root.rebuild()
    function scheduleWindowTick() { winCtrl.scheduleWindowTick(); }
    function isShellApp(appId) { return winCtrl.isShellApp(appId); }
    function lookup(appId) { return winCtrl.lookup(appId); }
    function keyOf(appId) { return winCtrl.keyOf(appId); }
    function winIdFor(tl) { return winCtrl.winIdFor(tl); }
    function winAge(tl) { return winCtrl.winAge(tl); }
    function iconSrc(icon, logicalPx) { return winCtrl.iconSrc(icon, logicalPx); }
    function cellIconSrc(it, logicalPx) { return winCtrl.cellIconSrc(it, logicalPx); }
    function appOf(tl) { return winCtrl.appOf(tl); }
    function hyprFor(tl) { return winCtrl.hyprFor(tl); }
    function windowsFor(key) { return winCtrl.windowsFor(key); }
    function focusOrToggleWindow(tl) { winCtrl.focusOrToggleWindow(tl); }
    function launchDesktopEntry(entry) { winCtrl.launchDesktopEntry(entry); }
    function activate(item, forceNew, screenName) { winCtrl.activate(item, forceNew, screenName); }
    function menuFor(item, screenName) { return winCtrl.menuFor(item, screenName); }

    DockMonitorTracker { id: monitorTracker; host: root }
    property alias busyMonitors: monitorTracker.busyMonitors
    property alias monData: monitorTracker.monData
    property alias winOwner: monitorTracker.winOwner
    function refreshBusy() { monitorTracker.refreshBusy(); }
    function computeBusy(clients) { monitorTracker.computeBusy(clients); }
    function setDockRect(monName, x, w, h) { monitorTracker.setDockRect(monName, x, w, h); }
    function clearDockRect(monName) { monitorTracker.clearDockRect(monName); }
    function monitorSnapshot(name) { return monitorTracker.monitorSnapshot(name); }
    function screenForName(name) { return monitorTracker.screenForName(name); }
    function previewWorkspaceId(name) { return monitorTracker.previewWorkspaceId(name); }
    function activeWorkspaceIds(name) { return monitorTracker.activeWorkspaceIds(name); }
    function workspaceIdOf(tl) { return monitorTracker.workspaceIdOf(tl); }
    function monitorNameOf(tl) { return monitorTracker.monitorNameOf(tl); }
    function orderWindows(wins, screenName) { return monitorTracker.orderWindows(wins, screenName); }
    function preferredWindow(key, screenName) { return monitorTracker.preferredWindow(key, screenName); }

    property var wheelAcc: DockCycle.wheelState()

    function wheelCycle(item, ev, screenName) {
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
    function loadStack(path) { folderStore.loadStack(path); }
    function pinFolder(p) { folderStore.pinFolder(p); }
    function unpinFolder(p) { folderStore.unpinFolder(p); }
    function openPinnedFile(p) { folderStore.openPinnedFile(p); }
    function probePinnedPaths() { folderStore.probePinnedPaths(); }
    function probeDragUrls(urls) { folderStore.probeDragUrls(urls); }
    function typeIcon(icon, generic) { return folderStore.typeIcon(icon, generic); }
    function pickFolderToPin(cb) { folderStore.pickFolderToPin(cb); }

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

    function describePath(p) {
        var o = PathInfo.info(p);
        if (o.kind === "f" && !o.thumb) PathInfo.requestThumbnail(p);
        return { kind: o.kind, icon: o.kind !== "f" ? "folder" : (o.thumb ? o.thumb : typeIcon(o.icon, o.genericIcon)) };
    }

    Connections {
        target: PathInfo
        function onThumbnailReady(path, thumb) { folderStore.applyThumbnailReady(path, thumb); }
    }

    function rebuild() {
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

    function startGlass() {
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

    Connections { target: ToplevelManager.toplevels; function onValuesChanged() { root.rebuild(); settle.restart(); root.scheduleWindowTick(); } }
    Connections { target: DesktopEntries.applications; function onValuesChanged() { root.rebuild(); } }
    Connections { target: Quickshell; function onScreensChanged() { root.refreshBusy(); root.rebuild(); } }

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
