import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Lerp.System

Scope {
    id: tracker

    required property var host

    property var busyMonitors: ({})
    property var monData: []
    property var winOwner: ({})
    property var dockRects: ({})
    property var lastClients: []
    property int _monReqId: 0
    property int _cliReqId: 0
    property bool _haveMon: false
    property bool _haveCli: false
    property bool _haveCliOnce: false
    property bool _needMonRefresh: true
    property bool _needCliRefresh: true
    property bool _needBusyRecompute: false
    property bool _compositorBusy: false
    property var _dockReqMon: ({})
    property var _dockReqByMon: ({})
    property var _busySeq: ({})
    property var _pendingClients: []

    function _setMonitorBusy(monName: string, busy: bool): void {
        if (!monName) return;
        var nextBusy = !!busy;
        if (!!busyMonitors[monName] === nextBusy) return;
        var next = Object.assign({}, busyMonitors);
        if (nextBusy) next[monName] = true;
        else delete next[monName];
        busyMonitors = next;
    }

    function _syncDockRect(monName: string, rect: var): void {
        var sock = Hyprland.requestSocketPath;
        if (!sock || !monName) return;
        var prevId = _dockReqByMon[monName];
        if (prevId > 0) {
            HyprlandRequest.cancel(prevId);
            delete _dockReqMon[prevId];
            delete _dockReqByMon[monName];
        }
        var seq = (_busySeq[monName] || 0) + 1;
        _busySeq[monName] = seq;
        var cmd = rect
            ? ("lerpdockrect " + monName + " " + Math.round(rect.x) + " " + Math.round(rect.w) + " " + Math.round(rect.h))
            : ("lerpdockrect " + monName + " clear");
        var id = HyprlandRequest.requestAsync(sock, cmd);
        if (id > 0) {
            _dockReqMon[id] = { mon: monName, clear: !rect, seq: seq };
            _dockReqByMon[monName] = id;
        }
    }

    function _syncAllDockRects(): void {
        var keys = Object.keys(dockRects);
        for (var i = 0; i < keys.length; i++)
            _syncDockRect(keys[i], dockRects[keys[i]]);
    }

    function setDockRect(monName: string, x: real, w: real, h: real): void {
        if (!monName) return;
        var prev = dockRects[monName];
        if (prev && Math.abs(prev.x - x) < 1 && Math.abs(prev.w - w) < 1 && Math.abs(prev.h - h) < 1)
            return;
        var next = Object.assign({}, dockRects);
        next[monName] = { x: x, w: w, h: h };
        dockRects = next;
        _syncDockRect(monName, next[monName]);
        if (!_compositorBusy && monData.length > 0) computeBusy(lastClients);
    }

    function clearDockRect(monName: string): void {
        if (!monName || !dockRects[monName]) return;
        var hadPendingReq = (_dockReqByMon[monName] || 0) > 0;
        var next = Object.assign({}, dockRects);
        delete next[monName];
        dockRects = next;
        _setMonitorBusy(monName, false);
        if (_compositorBusy || hadPendingReq) {
            _syncDockRect(monName, null);
        } else if (monData.length > 0) {
            computeBusy(lastClients);
        }
    }

    function refreshBusy(forceMon: bool): void {
        var sock = Hyprland.requestSocketPath;
        if (!sock) return;
        var wantMon = !!forceMon || _needMonRefresh || monData.length === 0;
        var wantCli = !_compositorBusy && (!!forceMon || _needCliRefresh || !_haveCliOnce);
        if (!wantMon && !wantCli) {
            if (!_compositorBusy && _needBusyRecompute) {
                _needBusyRecompute = false;
                if (monData.length > 0) computeBusy(lastClients);
            }
            return;
        }
        _needBusyRecompute = false;
        if (wantMon && _monReqId > 0) {
            HyprlandRequest.cancel(_monReqId);
            _monReqId = 0;
        }
        if (wantCli && _cliReqId > 0) {
            HyprlandRequest.cancel(_cliReqId);
            _cliReqId = 0;
        }
        if (wantMon) {
            _needMonRefresh = false;
            _haveMon = false;
            _monReqId = HyprlandRequest.requestAsync(sock, "j/monitors");
        } else {
            _haveMon = (_monReqId === 0);
        }
        if (wantCli) {
            _needCliRefresh = false;
            _haveCli = false;
            _pendingClients = [];
            _cliReqId = HyprlandRequest.requestAsync(sock, "j/clients");
        } else {
            _haveCli = (_cliReqId === 0);
            if (_haveCli) _pendingClients = lastClients;
        }
    }

    function _parseArray(ok: bool, reply: string): var {
        if (!ok || !reply) return [];
        try {
            var parsed = JSON.parse(reply);
            return Array.isArray(parsed) ? parsed : [];
        } catch (err) {
            return [];
        }
    }

    function _monLayoutEqual(a: var, b: var): bool {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false;
        for (var i = 0; i < a.length; i++) {
            var ma = a[i], mb = b[i];
            if (!ma || !mb) return false;
            if (ma.id !== mb.id || ma.name !== mb.name
                || ma.x !== mb.x || ma.y !== mb.y
                || ma.width !== mb.width || ma.height !== mb.height
                || ma.scale !== mb.scale || ma.transform !== mb.transform)
                return false;
        }
        return true;
    }

    function _monDataEqual(a: var, b: var): bool {
        if (!_monLayoutEqual(a, b)) return false;
        for (var i = 0; i < a.length; i++) {
            var ma = a[i], mb = b[i];
            var awA = ma.activeWorkspace ? ma.activeWorkspace.id : undefined;
            var awB = mb.activeWorkspace ? mb.activeWorkspace.id : undefined;
            var swA = ma.specialWorkspace ? ma.specialWorkspace.id : undefined;
            var swB = mb.specialWorkspace ? mb.specialWorkspace.id : undefined;
            if (awA !== awB || swA !== swB) return false;
        }
        return true;
    }

    function _busyEqual(a: var, b: var): bool {
        if (!a || !b) return a === b;
        var ka = Object.keys(a), kb = Object.keys(b);
        if (ka.length !== kb.length) return false;
        for (var i = 0; i < ka.length; i++) {
            if (!!a[ka[i]] !== !!b[ka[i]]) return false;
        }
        return true;
    }

    Connections {
        target: HyprlandRequest
        function onFinished(requestId: int, reply: string, ok: bool): void {
            var dockReq = tracker._dockReqMon[requestId];
            if (dockReq) {
                delete tracker._dockReqMon[requestId];
                if (tracker._dockReqByMon[dockReq.mon] === requestId)
                    delete tracker._dockReqByMon[dockReq.mon];
                var trimmed = ok && reply ? String(reply).trim() : "";
                if (!dockReq.clear && (trimmed === "ok:0" || trimmed === "ok:1")) {
                    tracker._compositorBusy = true;
                    tracker._needCliRefresh = false;
                    tracker._needBusyRecompute = false;
                    if (tracker._cliReqId > 0) {
                        HyprlandRequest.cancel(tracker._cliReqId);
                        tracker._cliReqId = 0;
                    }
                    if (tracker.dockRects[dockReq.mon] && (tracker._busySeq[dockReq.mon] || 0) === dockReq.seq)
                        tracker._setMonitorBusy(dockReq.mon, trimmed === "ok:1");
                }
                return;
            }
            if (requestId === tracker._monReqId) {
                tracker._monReqId = 0;
                tracker._haveMon = true;
                if (!ok) tracker._needMonRefresh = true;
                var parsedMon = tracker._parseArray(ok, reply);
                var layoutChanged = !tracker._monLayoutEqual(tracker.monData, parsedMon);
                if (!tracker._monDataEqual(tracker.monData, parsedMon))
                    tracker.monData = parsedMon;
                if (layoutChanged && tracker.host) tracker.host.rebuild();
                if (!tracker._compositorBusy && tracker._haveCli) tracker.computeBusy(tracker._pendingClients);
            } else if (requestId === tracker._cliReqId) {
                tracker._cliReqId = 0;
                tracker._haveCli = true;
                if (ok) tracker._haveCliOnce = true;
                else tracker._needCliRefresh = true;
                tracker._pendingClients = tracker._parseArray(ok, reply);
                if (!tracker._compositorBusy && tracker._haveMon) tracker.computeBusy(tracker._pendingClients);
            }
        }
    }

    Component.onDestruction: {
        if (_monReqId > 0) HyprlandRequest.cancel(_monReqId);
        if (_cliReqId > 0) HyprlandRequest.cancel(_cliReqId);
        var ids = Object.keys(_dockReqMon);
        for (var i = 0; i < ids.length; i++) HyprlandRequest.cancel(Number(ids[i]));
    }

    function computeBusy(clients: var): void {
        if (!Array.isArray(clients)) clients = [];
        lastClients = clients;
        var busy = ({});
        for (var mi = 0; mi < monData.length; mi++) {
            var mon = monData[mi];
            if (!mon || mon.id === undefined || !mon.name) continue;
            var scr = screenForName(mon.name);
            var scUi = (host && host.uiScaleFor) ? host.uiScaleFor(scr) : (host ? host.uiS : 1);
            var fallbackH = host ? Math.round((host.bgHeight + host.margin) * scUi) : 72;
            var hm = (scr && Hyprland.monitorFor) ? Hyprland.monitorFor(scr) : null;
            var activeWsId = (hm && hm.activeWorkspace && hm.activeWorkspace.id !== undefined)
                ? hm.activeWorkspace.id
                : (mon.activeWorkspace && mon.activeWorkspace.id !== undefined ? mon.activeWorkspace.id : -999);
            var hmSpecial = (hm && hm.lastIpcObject) ? hm.lastIpcObject.specialWorkspace : null;
            var specialWsId = (hmSpecial && hmSpecial.id !== undefined)
                ? hmSpecial.id
                : (mon.specialWorkspace && mon.specialWorkspace.id !== undefined ? mon.specialWorkspace.id : 0);
            var ids = [activeWsId];
            if (specialWsId !== 0)
                ids.push(specialWsId);
            var sc = (mon.scale && mon.scale > 0) ? mon.scale : 1;
            var rot = (mon.transform | 0) % 2 === 1;
            var monW = (rot ? mon.height : mon.width) / sc;
            var monH = (rot ? mon.width : mon.height) / sc;
            var monX = mon.x || 0;
            var monY = mon.y || 0;
            var dr = dockRects[mon.name];
            var dockH = (dr && dr.h > 0) ? dr.h : fallbackH;
            var dockX = (dr && dr.w > 0) ? (monX + dr.x) : monX;
            var dockW = (dr && dr.w > 0) ? dr.w : monW;
            var dockY = monY + monH - dockH;

            for (var ci = 0; ci < clients.length; ci++) {
                var cl = clients[ci];
                if (!cl || !cl.mapped || cl.hidden || cl.minimized || cl.monitor !== mon.id || !cl.workspace || cl.workspace.id === undefined) continue;
                if (ids.indexOf(cl.workspace.id) < 0) continue;
                if (!cl.floating || (cl.fullscreen | 0) !== 0) {
                    busy[mon.name] = true; break;
                }
                if (Array.isArray(cl.at) && Array.isArray(cl.size) && cl.size[0] > 0 && cl.size[1] > 0) {
                    var wx = cl.at[0], wy = cl.at[1], ww = cl.size[0], wh = cl.size[1];
                    if (wx < dockX + dockW && wx + ww > dockX && wy < dockY + dockH && wy + wh > dockY) {
                        busy[mon.name] = true; break;
                    }
                }
            }
        }
        if (!_busyEqual(busyMonitors, busy))
            busyMonitors = busy;
    }

    function monitorSnapshot(name: string): var {
        var list = Array.isArray(monData) ? monData : [];
        for (var i = 0; i < list.length; i++) if (list[i] && list[i].name === name) return list[i];
        return null;
    }

    function screenForName(name: string): ShellScreen {
        var list = Quickshell.screens;
        for (var i = 0; i < list.length; i++) if (list[i] && list[i].name === name) return list[i];
        return null;
    }

    function previewWorkspaceId(name: string): int {
        var scr = screenForName(name);
        if (scr) {
            var hm = Hyprland.monitorFor(scr);
            if (hm && hm.activeWorkspace) return hm.activeWorkspace.id;
        }
        var snap = monitorSnapshot(name);
        return (snap && snap.activeWorkspace && snap.activeWorkspace.id !== undefined) ? snap.activeWorkspace.id : -1;
    }

    function activeWorkspaceIds(name: string): var {
        var ids = [], scr = screenForName(name), liveActive = false;
        if (scr) {
            var hm = Hyprland.monitorFor(scr);
            if (hm) {
                if (hm.activeWorkspace && hm.activeWorkspace.id > 0) {
                    ids.push(hm.activeWorkspace.id);
                    liveActive = true;
                }
                var hmSpecial = hm.lastIpcObject ? hm.lastIpcObject.specialWorkspace : null;
                if (hmSpecial && hmSpecial.id > 0 && ids.indexOf(hmSpecial.id) < 0)
                    ids.push(hmSpecial.id);
            }
        }
        var snap = monitorSnapshot(name);
        if (snap) {
            if (!liveActive && snap.activeWorkspace && snap.activeWorkspace.id > 0 && ids.indexOf(snap.activeWorkspace.id) < 0)
                ids.push(snap.activeWorkspace.id);
            if (snap.specialWorkspace && snap.specialWorkspace.id > 0 && ids.indexOf(snap.specialWorkspace.id) < 0)
                ids.push(snap.specialWorkspace.id);
        }
        return ids;
    }

    function workspaceIdOf(tl: Toplevel): int {
        var h = host.hyprFor(tl), ws = h && h.lastIpcObject ? h.lastIpcObject.workspace : null;
        return (ws && ws.id !== undefined) ? ws.id : -1;
    }

    function monitorNameOf(tl: Toplevel): string {
        var wsId = workspaceIdOf(tl);
        if (wsId > 0 && winOwner && winOwner[wsId] !== undefined) return winOwner[wsId];
        var h = host.hyprFor(tl);
        if (h && h.monitor && h.monitor.name) return h.monitor.name;
        var monId = h && h.lastIpcObject ? h.lastIpcObject.monitor : undefined;
        if (monId !== undefined) {
            var list = Array.isArray(monData) ? monData : [];
            for (var i = 0; i < list.length; i++) if (list[i] && list[i].id === monId) return list[i].name || "";
        }
        return "";
    }

    function orderWindows(wins: var, screenName: string): var {
        if (!Array.isArray(wins) || wins.length <= 1) return wins ? wins.slice() : [];
        var wsIds = screenName ? activeWorkspaceIds(screenName) : [], copy = wins.slice();
        copy.sort(function (a, b) {
            var aWs = wsIds.indexOf(workspaceIdOf(a)) >= 0 ? 1 : 0, bWs = wsIds.indexOf(workspaceIdOf(b)) >= 0 ? 1 : 0;
            if (aWs !== bWs) return bWs - aWs;
            var aMon = (screenName && monitorNameOf(a) === screenName) ? 1 : 0, bMon = (screenName && monitorNameOf(b) === screenName) ? 1 : 0;
            if (aMon !== bMon) return bMon - aMon;
            return ((b && b.activated) ? 1 : 0) - ((a && a.activated) ? 1 : 0);
        });
        return copy;
    }

    function preferredWindow(key: string, screenName: string): Toplevel {
        var wins = orderWindows(host.windowsFor(key), screenName);
        return wins.length > 0 ? wins[0] : null;
    }

    readonly property var _monEvents: ({
        moveworkspace: true, moveworkspacev2: true,
        activespecial: true, activespecialv2: true,
        monitoradded: true, monitoraddedv2: true, monitorremoved: true, monitorremovedv2: true,
        configreloaded: true
    })

    readonly property var _wsOnlyEvents: ({
        workspace: true, workspacev2: true, focusedmon: true, focusedmonv2: true
    })

    readonly property var _cliEvents: ({
        openwindow: true, closewindow: true, movewindow: true, movewindowv2: true,
        fullscreen: true, changefloatingmode: true, minimize: true, minimized: true,
        showdesktop: true, pin: true, windowgeom: true, configreloaded: true
    })

    Connections {
        target: Hyprland
        function onRawEvent(event: HyprlandEvent): void {
            if (!event) return;
            if (event.name === "dockbusy") {
                var data = String(event.data || "");
                var comma = data.lastIndexOf(",");
                if (comma > 0) {
                    var monName = data.slice(0, comma);
                    tracker._compositorBusy = true;
                    tracker._busySeq[monName] = (tracker._busySeq[monName] || 0) + 1;
                    if (tracker.dockRects[monName])
                        tracker._setMonitorBusy(monName, data.slice(comma + 1) === "1");
                }
                return;
            }
            var needMon = tracker._monEvents[event.name] === true;
            var needWs = tracker._wsOnlyEvents[event.name] === true;
            var needCli = tracker._cliEvents[event.name] === true;
            if (!needMon && !needWs && !needCli) return;
            if (needMon) tracker._needMonRefresh = true;
            if (event.name === "configreloaded") tracker._syncAllDockRects();
            if (!tracker._compositorBusy) {
                if (needWs) tracker._needBusyRecompute = true;
                if (needCli) tracker._needCliRefresh = true;
                busyDebounce.interval = (event.name === "minimize" || event.name === "minimized") ? 180 : 80;
                busyDebounce.restart();
            } else if (needMon) {
                busyDebounce.interval = 80;
                busyDebounce.restart();
            }
            if (event.name !== "windowgeom" && tracker.host) tracker.host.scheduleWindowTick();
        }
    }

    Timer {
        id: busyDebounce
        interval: 80
        repeat: false
        onTriggered: tracker.refreshBusy()
    }
}
