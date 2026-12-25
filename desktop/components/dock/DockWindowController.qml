import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.Core
import Lerp.System

Scope {
    id: ctrl

    required property var host
    required property int iconSize
    required property real uiS
    required property string appsIconPath
    required property string logoPath
    required property bool trashFull
    required property bool litePolicy
    required property bool capturePolicy

    property var winIdList: []
    property int winIdNext: 1
    property int windowTick: 0
    property int _clickReqId: 0
    property string _clickStep: ""
    property string _clickAddr: ""
    property Toplevel _clickTl: null

    Timer { id: youngWin; interval: 250; repeat: false; onTriggered: if (ctrl.host) ctrl.host.rebuild() }
    Timer { id: tickDebounce; interval: 120; repeat: false; onTriggered: ctrl.windowTick++ }

    function scheduleWindowTick(): void { tickDebounce.restart(); }

    function isShellApp(appId: string): bool { return appId === "org.quickshell"; }
    function lookup(appId: string): DesktopEntry { return AppHelpers.lookup(appId) as DesktopEntry; }
    function keyOf(appId: string): string { var e = lookup(appId); return (e ? e.id : appId).toLowerCase(); }

    function winIdFor(tl: Toplevel): int {
        for (var i = 0; i < winIdList.length; i++) if (winIdList[i].tl === tl) return winIdList[i].id;
        var id = winIdNext++;
        winIdList.push({ tl: tl, id: id, born: Date.now() });
        return id;
    }

    function winAge(tl: Toplevel): real {
        for (var i = 0; i < winIdList.length; i++) if (winIdList[i].tl === tl) return Date.now() - winIdList[i].born;
        return 0;
    }

    function iconSrc(icon: string, logicalPx: real): string {
        var px = Math.max(16, Math.round((logicalPx || iconSize) * uiS));
        if (icon) {
            var s = Icons.src(icon, px);
            if (s) return s;
            if (icon === "view-app-grid" && appsIconPath) return appsIconPath;
        }
        return Icons.src("application-x-executable", px) || "image://icon/application-x-executable";
    }

    function cellIconSrc(it: var, logicalPx: real): string {
        if (!it) return iconSrc("", logicalPx);
        if (it.special === "trash") return iconSrc(trashFull ? "user-trash-full" : "user-trash", logicalPx);
        return it.iconPath ? String(it.iconPath) : iconSrc(String(it.icon || ""), logicalPx);
    }

    function appOf(tl: Toplevel): string { return tl ? (tl.appId || "") : ""; }

    function hyprFor(tl: Toplevel): HyprlandToplevel {
        if (!tl || !Hyprland.toplevels) return null;
        var list = Hyprland.toplevels.values;
        for (var i = 0; i < list.length; i++) if (list[i] && list[i].wayland === tl) return list[i];
        return null;
    }

    function windowsFor(key: string): var {
        var k = keyOf(key);
        if (!k || !ToplevelManager.toplevels) return [];
        var out = [], tls = ToplevelManager.toplevels.values;
        for (var i = 0; i < tls.length; i++) if (tls[i] && keyOf(appOf(tls[i])) === k) out.push(tls[i]);
        return out;
    }

    function normalizeAddress(raw: var): string {
        return AppHelpers.normalizeAddress(raw, true);
    }

    function _dispatchFocus(addr: string): void {
        Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })');
    }

    function _dispatchMinimize(addr: string): void {
        Hyprland.dispatch('hl.dsp.window.minimize({ action = "set", window = "address:' + addr + '" })');
    }

    function _fallbackFocusOrToggle(tl: Toplevel, addr: string): void {
        var h = hyprFor(tl);
        var minimized = Boolean(h && (h.lastIpcObject && h.lastIpcObject.minimized === true));
        if (minimized) _dispatchFocus(addr);
        else if (tl && tl.activated) _dispatchMinimize(addr);
        else _dispatchFocus(addr);
    }

    function focusOrToggleWindow(tl: Toplevel): void {
        if (!tl) return;
        var h = hyprFor(tl), addr = normalizeAddress(h ? h.address : "");
        if (!addr) {
            tl.activate();
            return;
        }
        // Use compositor-pushed toplevel state to avoid two IPC round-trips on click.
        if (typeof tl.minimized === "boolean" && typeof tl.activated === "boolean") {
            if (!tl.minimized && tl.activated) _dispatchMinimize(addr);
            else _dispatchFocus(addr);
            return;
        }
        var sock = Hyprland.requestSocketPath;
        if (!sock) {
            _fallbackFocusOrToggle(tl, addr);
            return;
        }
        if (_clickReqId > 0) HyprlandRequest.cancel(_clickReqId);
        _clickStep = "clients";
        _clickAddr = addr;
        _clickTl = tl;
        _clickReqId = HyprlandRequest.requestAsync(sock, "j/clients");
    }

    Connections {
        target: HyprlandRequest
        function onFinished(requestId: int, reply: string, ok: bool): void {
            if (requestId !== ctrl._clickReqId) return;
            var step = ctrl._clickStep;
            var addr = ctrl._clickAddr;
            var tl = ctrl._clickTl;
            ctrl._clickReqId = 0;
            ctrl._clickStep = "";
            ctrl._clickAddr = "";
            ctrl._clickTl = null;
            if (!addr) return;
            if (!ok) {
                ctrl._fallbackFocusOrToggle(tl, addr);
                return;
            }
            if (step === "clients") {
                var minimized = false;
                try {
                    var clients = JSON.parse(reply);
                    if (Array.isArray(clients)) {
                        for (var i = 0; i < clients.length; i++) {
                            var c = clients[i];
                            if (c && ctrl.normalizeAddress(c.address) === addr) {
                                minimized = c.minimized === true;
                                break;
                            }
                        }
                    }
                } catch (e) {}
                if (minimized) {
                    ctrl._dispatchFocus(addr);
                    return;
                }
                var sock = Hyprland.requestSocketPath;
                if (!sock) {
                    ctrl._fallbackFocusOrToggle(tl, addr);
                    return;
                }
                ctrl._clickStep = "active";
                ctrl._clickAddr = addr;
                ctrl._clickTl = tl;
                ctrl._clickReqId = HyprlandRequest.requestAsync(sock, "j/activewindow");
                return;
            }
            if (step === "active") {
                var activeAddr = "";
                try {
                    var active = JSON.parse(reply);
                    if (active && active.address) activeAddr = ctrl.normalizeAddress(active.address);
                } catch (e) {}
                if (activeAddr === addr) ctrl._dispatchMinimize(addr);
                else ctrl._dispatchFocus(addr);
            }
        }
    }

    function launchDesktopEntry(entry: var): void {
        if (!entry) return;
        if (entry.execute) { entry.execute(); return; }
        var cmd = entry.command || [];
        if (cmd.length > 0) {
            var argv = [];
            for (var i = 0; i < cmd.length; i++) {
                var tok = String(cmd[i]);
                if (/^%[fFuUick]$/.test(tok)) continue;
                tok = tok.replace(/%[fFuUick]/g, "").trim();
                if (tok) argv.push(tok);
            }
            if (argv.length > 0) { Quickshell.execDetached(argv); return; }
        }
        if (entry.id) Quickshell.execDetached(["gtk-launch", entry.id]);
    }

    function activate(item: var, forceNew: bool, screenName: string): void {
        if (!item) return;
        if (item.kind === "win") { if (item.tl) focusOrToggleWindow(item.tl); return; }
        if (item.special === "apps") { if (host.bar && host.bar.spotOpen) host.bar.spotOpen("apps"); return; }
        if (item.special === "trash") {
            Quickshell.execDetached(["sh", "-c",
                "for fm in dolphin nautilus thunar nemo pcmanfm-qt; do command -v \"$fm\" >/dev/null 2>&1 || continue; " +
                "if [ \"$fm\" = dolphin ]; then exec dolphin trash:/; else exec \"$fm\" trash:///; fi; done; exec xdg-open trash:///"]);
            return;
        }
        if (item.kind === "folder") { Surfaces.openFiles(item.path); return; }
        if (item.kind === "file") { host.openPinnedFile(item.path); return; }

        if (!forceNew) {
            var inApp = windowsFor(item.key);
            var wins = host.orderWindows(inApp, screenName);
            if (wins.length > 0) {
                var current = -1;
                for (var ci = 0; ci < inApp.length; ci++) if (inApp[ci] && inApp[ci].activated) { current = ci; break; }
                if (inApp.length > 1 && current >= 0) {
                    focusOrToggleWindow(inApp[(current + 1) % inApp.length]);
                    return;
                }
                focusOrToggleWindow(wins[0]);
                return;
            }
        }

        host.markLaunching(item.key);

        var fresh = lookup(item.entry && item.entry.id ? item.entry.id : item.key) || item.entry;
        if (fresh) launchDesktopEntry(fresh);
        else if (item.key) Quickshell.execDetached(["gtk-launch", item.key]);
    }

    function menuFor(item: var, screenName: string): var {
        var m = [];
        if (!item) return m;
        var prefsEntry = { kind: "item", label: I18n.tr("Settings\u2026"), run: function () { host.openPrefs(); } };
        if (item.kind === "folder") {
            m.push({ kind: "item", label: I18n.tr("Open"), run: function () { Surfaces.openFiles(item.path); } });
            m.push({ kind: "item", label: I18n.tr("Remove from Dock"), run: function () { host.unpinFolder(item.path); } });
            m.push({ kind: "sep" }); m.push(prefsEntry); return m;
        }
        if (item.kind === "file") {
            m.push({ kind: "item", label: I18n.tr("Open"), run: function () { host.openPinnedFile(item.path); } });
            m.push({ kind: "item", label: I18n.tr("Show in Files"), run: function () { Surfaces.openFiles(item.path.replace(/\/[^\/]*$/, "") || "/"); } });
            m.push({ kind: "item", label: I18n.tr("Remove from Dock"), run: function () { host.unpinFolder(item.path); } });
            m.push({ kind: "sep" }); m.push(prefsEntry); return m;
        }
        if (item.kind === "win") {
            m.push({ kind: "item", label: I18n.tr("Show"), run: function () { activate(item, false, screenName); } });
            m.push({ kind: "item", label: I18n.tr("Close"), run: function () {
                var t = item.tl; if (!t) return;
                if (host.hub) host.hub.closeQuietly(function () { if (t) t.close(); }); else t.close();
            } });
            m.push({ kind: "sep" }); m.push(prefsEntry); return m;
        }
        if (item.special === "apps") {
            m.push({ kind: "item", label: I18n.tr("Open"), run: function () { activate(item, false, screenName); } });
            if (item.pinned) m.push({ kind: "item", label: I18n.tr("Reset Position"), run: function () { host.resetAppsSlot(); } });
            m.push({ kind: "sep" }); m.push(prefsEntry); return m;
        }
        if (item.special === "trash") {
            m.push({ kind: "item", label: I18n.tr("Open"), run: function () { activate(item, false, screenName); } });
            m.push({ kind: "item", label: I18n.tr("Empty Trash"), confirm: true, disabled: !trashFull, run: function () { host.emptyTrash(); } });
            m.push({ kind: "sep" }); m.push(prefsEntry); return m;
        }

        var wins = host.orderWindows(windowsFor(item.key), screenName);
        if (wins.length > 0) {
            for (var i = 0; i < wins.length && i < 8; i++) {
                (function (w) {
                    var title = (w.title && w.title.length > 0) ? w.title : item.name;
                    m.push({ kind: "item", label: (w.activated ? "\u2713  " : "") + title, run: function () { w.activate(); } });
                })(wins[i]);
            }
            m.push({ kind: "sep" });
        }
        if (item.entry) {
            m.push({ kind: "item", label: item.pinned ? I18n.tr("Remove from Dock") : I18n.tr("Keep in Dock"), run: function () { host.togglePin(item); } });
            m.push({ kind: "item", label: wins.length > 0 ? I18n.tr("New Window") : I18n.tr("Open"), run: function () { activate(item, true, screenName); } });
        }
        if (wins.length > 0) {
            m.push({ kind: "sep" });
            m.push({ kind: "item", label: I18n.tr("Quit"), run: function () {
                var ws = windowsFor(item.key);
                var closeAll = function () { for (var j = 0; j < ws.length; j++) { try { if (ws[j]) ws[j].close(); } catch (err) {} } };
                if (host.hub) host.hub.closeQuietly(closeAll); else closeAll();
            } });
        }
        m.push({ kind: "sep" }); m.push(prefsEntry);
        return m;
    }

    function buildPrefixAndWins(pinned: var, launching: var): var {
        var tls = ToplevelManager.toplevels ? ToplevelManager.toplevels.values : [];
        var running = ({}), runOrder = [];
        for (var ti = 0; ti < tls.length; ti++) {
            var appId = appOf(tls[ti]);
            if (!appId) continue;
            var rk = keyOf(appId);
            if (!running[rk]) { running[rk] = true; runOrder.push({ key: rk, appId: appId }); }
        }

        var nextLaunching = ({}), now = Date.now(), launchingChanged = false;
        for (var lk in launching) {
            if (!running[lk] && now - launching[lk] < 8000) nextLaunching[lk] = launching[lk];
            else launchingChanged = true;
        }

        var prefix = [], seen = ({}), seenPin = ({});
        var appsItem = { kind: "app", key: "__apps", name: I18n.tr("Apps"), icon: "view-app-grid", entry: null, running: false, pinned: false, special: "apps" };
        var appsPlaced = false;
        var pinnedList = Array.isArray(pinned) ? pinned : [];
        for (var pi = 0; pi < pinnedList.length; pi++) {
            if (host.pinKey(pinnedList[pi]) === "__apps") {
                if (!appsPlaced) { appsItem.pinned = true; prefix.push(appsItem); appsPlaced = true; }
                continue;
            }
            var entry = host.pinEntry(pinnedList[pi]);
            if (!entry) continue;
            var ek = entry.id.toLowerCase(), pk = host.pinKey(entry.id);
            if (seenPin[pk]) continue;
            seenPin[pk] = true; seen[ek] = true;
            prefix.push({ kind: "app", key: ek, appId: entry.id, name: entry.name, icon: entry.icon, entry: entry, running: !!running[ek], pinned: true });
        }

        var extras = [];
        for (var ri = 0; ri < runOrder.length; ri++) if (!seen[runOrder[ri].key]) extras.push(runOrder[ri]);
        if (extras.length > 0 && prefix.length > 0) prefix.push({ kind: "sep", key: "sep:run" });
        for (var xi = 0; xi < extras.length; xi++) {
            var e2 = lookup(extras[xi].appId), own = isShellApp(extras[xi].appId);
            prefix.push({
                kind: "app", key: extras[xi].key, appId: e2 ? e2.id : extras[xi].appId,
                name: own ? "Lerp" : (e2 ? e2.name : extras[xi].appId),
                icon: own ? logoPath : (e2 ? e2.icon : extras[xi].appId.toLowerCase()),
                entry: e2, running: true, pinned: false
            });
        }

        var screens = Quickshell.screens, owner = ({}), winsByMon = ({}), cfgByMon = ({});
        for (var si = 0; si < screens.length; si++) {
            var nm = screens[si] ? screens[si].name : "";
            if (!nm) continue;
            winsByMon[nm] = []; cfgByMon[nm] = host.dockCfgFor(nm);
            var wid = host.previewWorkspaceId(nm);
            if (wid >= 0 && owner[wid] === undefined) owner[wid] = nm;
        }

        var liveWins = [];
        for (var wIdx = 0; wIdx < tls.length; wIdx++) {
            var tl = tls[wIdx];
            if (!tl || !tl.appId) continue;
            var tlHypr = hyprFor(tl);
            var wsObj = tlHypr && tlHypr.lastIpcObject ? tlHypr.lastIpcObject.workspace : null;
            if (!wsObj || wsObj.id === undefined) continue;
            var monName = owner[wsObj.id];
            if (monName === undefined) continue;
            var monCfg = cfgByMon[monName] || ({});
            if (litePolicy || monCfg.showThumbs === false) continue;
            if ((!capturePolicy || monCfg.windowCapture === false) && seen[keyOf(appOf(tl))]) continue;
            var e3 = lookup(appOf(tl)), winId = winIdFor(tl);
            liveWins.push(tl);
            if (winAge(tl) < 200) { if (!youngWin.running) youngWin.start(); continue; }
            var own3 = isShellApp(tl.appId);
            winsByMon[monName].push({
                kind: "win", key: "win:" + winId, tl: tl, name: own3 ? (tl.title || "Lerp") : (e3 ? e3.name : tl.appId),
                icon: own3 ? logoPath : (e3 ? e3.icon : tl.appId.toLowerCase()), entry: null, running: false, pinned: false
            });
        }
        var keep = [];
        for (var ki = 0; ki < winIdList.length; ki++) if (tls.indexOf(winIdList[ki].tl) >= 0) keep.push(winIdList[ki]);
        winIdList = keep;

        return {
            prefix: prefix,
            winsByMon: winsByMon,
            owner: owner,
            appsItem: appsItem,
            appsPlaced: appsPlaced,
            nextLaunching: nextLaunching,
            launchingChanged: launchingChanged
        };
    }
}
