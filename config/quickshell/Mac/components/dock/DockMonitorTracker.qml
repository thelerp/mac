import QtQuick
import Quickshell
import Quickshell.Hyprland
import LerpSystem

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
    property var _pendingClients: []

    onMonDataChanged: if (host) host.rebuild()

    function setDockRect(monName, x, w, h) {
        if (!monName) return;
        var prev = dockRects[monName];
        if (prev && Math.abs(prev.x - x) < 1 && Math.abs(prev.w - w) < 1 && Math.abs(prev.h - h) < 1)
            return;
        var next = Object.assign({}, dockRects);
        next[monName] = { x: x, w: w, h: h };
        dockRects = next;
        if (monData.length > 0) computeBusy(lastClients);
    }

    function clearDockRect(monName) {
        if (!monName || !dockRects[monName]) return;
        var next = Object.assign({}, dockRects);
        delete next[monName];
        dockRects = next;
        if (monData.length > 0) computeBusy(lastClients);
    }

    function refreshBusy() {
        var sock = Hyprland.requestSocketPath;
        if (!sock) return;
        if (_monReqId > 0) HyprlandRequest.cancel(_monReqId);
        if (_cliReqId > 0) HyprlandRequest.cancel(_cliReqId);
        _haveMon = false;
        _haveCli = false;
        _pendingClients = [];
        _monReqId = HyprlandRequest.requestAsync(sock, "j/monitors");
        _cliReqId = HyprlandRequest.requestAsync(sock, "j/clients");
    }

    function _parseArray(ok, reply) {
        if (!ok || !reply) return [];
        try {
            var parsed = JSON.parse(reply);
            return Array.isArray(parsed) ? parsed : [];
        } catch (err) {
            return [];
        }
    }

    Connections {
        target: HyprlandRequest
        function onFinished(requestId, reply, ok) {
            if (requestId === tracker._monReqId) {
                tracker._monReqId = 0;
                tracker._haveMon = true;
                tracker.monData = tracker._parseArray(ok, reply);
                if (tracker._haveCli) tracker.computeBusy(tracker._pendingClients);
            } else if (requestId === tracker._cliReqId) {
                tracker._cliReqId = 0;
                tracker._haveCli = true;
                tracker._pendingClients = tracker._parseArray(ok, reply);
                if (tracker._haveMon) tracker.computeBusy(tracker._pendingClients);
            }
        }
    }

    Component.onDestruction: {
        if (_monReqId > 0) HyprlandRequest.cancel(_monReqId);
        if (_cliReqId > 0) HyprlandRequest.cancel(_cliReqId);
    }

    function computeBusy(clients) {
        if (!Array.isArray(clients)) clients = [];
        lastClients = clients;
        var busy = ({});
        for (var mi = 0; mi < monData.length; mi++) {
            var mon = monData[mi];
            if (!mon || mon.id === undefined || !mon.name) continue;
            var scUi = (host && host.uiScaleFor) ? host.uiScaleFor(screenForName(mon.name)) : (host ? host.uiS : 1);
            var fallbackH = host ? Math.round((host.bgHeight + host.margin) * scUi) : 72;
            var ids = [mon.activeWorkspace && mon.activeWorkspace.id !== undefined ? mon.activeWorkspace.id : -999];
            if (mon.specialWorkspace && mon.specialWorkspace.id !== undefined && mon.specialWorkspace.id !== 0)
                ids.push(mon.specialWorkspace.id);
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
        busyMonitors = busy;
    }

    function monitorSnapshot(name) {
        var list = Array.isArray(monData) ? monData : [];
        for (var i = 0; i < list.length; i++) if (list[i] && list[i].name === name) return list[i];
        return null;
    }

    function screenForName(name) {
        var list = Quickshell.screens || [];
        for (var i = 0; i < list.length; i++) if (list[i] && list[i].name === name) return list[i];
        return null;
    }

    function previewWorkspaceId(name) {
        var scr = screenForName(name);
        if (scr && Hyprland.monitorFor) {
            var hm = Hyprland.monitorFor(scr);
            if (hm && hm.activeWorkspace && hm.activeWorkspace.id !== undefined) return hm.activeWorkspace.id;
        }
        var snap = monitorSnapshot(name);
        return (snap && snap.activeWorkspace && snap.activeWorkspace.id !== undefined) ? snap.activeWorkspace.id : -1;
    }

    function activeWorkspaceIds(name) {
        var ids = [], scr = screenForName(name);
        if (scr && Hyprland.monitorFor) {
            var hm = Hyprland.monitorFor(scr);
            if (hm) {
                if (hm.activeWorkspace && hm.activeWorkspace.id > 0) ids.push(hm.activeWorkspace.id);
                if (hm.specialWorkspace && hm.specialWorkspace.id > 0 && ids.indexOf(hm.specialWorkspace.id) < 0)
                    ids.push(hm.specialWorkspace.id);
            }
        }
        var snap = monitorSnapshot(name);
        if (snap) {
            if (snap.activeWorkspace && snap.activeWorkspace.id > 0 && ids.indexOf(snap.activeWorkspace.id) < 0)
                ids.push(snap.activeWorkspace.id);
            if (snap.specialWorkspace && snap.specialWorkspace.id > 0 && ids.indexOf(snap.specialWorkspace.id) < 0)
                ids.push(snap.specialWorkspace.id);
        }
        return ids;
    }

    function workspaceIdOf(tl) {
        var h = host.hyprFor(tl), ws = h && h.lastIpcObject ? h.lastIpcObject.workspace : null;
        return (ws && ws.id !== undefined) ? ws.id : -1;
    }

    function monitorNameOf(tl) {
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

    function orderWindows(wins, screenName) {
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

    function preferredWindow(key, screenName) {
        var wins = orderWindows(host.windowsFor(key), screenName);
        return wins.length > 0 ? wins[0] : null;
    }

    readonly property var _layoutEvents: ({
        openwindow: true, closewindow: true, movewindow: true, movewindowv2: true,
        workspace: true, workspacev2: true, focusedmon: true, focusedmonv2: true,
        activespecial: true, activespecialv2: true, moveworkspace: true, moveworkspacev2: true,
        fullscreen: true, changefloatingmode: true, minimize: true, minimized: true,
        showdesktop: true, pin: true, windowgeom: true,
        monitoradded: true, monitoraddedv2: true, monitorremoved: true, monitorremovedv2: true,
        configreloaded: true
    })

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || tracker._layoutEvents[event.name] !== true) return;
            busyDebounce.restart();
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
