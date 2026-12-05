import QtQuick
import Quickshell

Scope {
    id: lm

    required property var dockWindow
    required property var host

    // ScriptModel preserves delegate identity by key across rebuilds while visible data reads localMap.
    property var dockValues: []
    readonly property alias model: dockModel
    ScriptModel { id: dockModel; values: lm.dockValues; objectProp: "key" }

    property var localItems: []
    property var localMap: ({})
    property var localKnown: ({})
    property var localLeaving: ({})
    property int localAppCount: 0
    property int localSepCount: 0
    property string localSig: ""

    function cloneCells(src) {
        var out = [];
        for (var i = 0; i < src.length; i++) {
            var cp = {};
            for (var f in src[i]) cp[f] = src[i][f];
            out.push(cp);
        }
        return out;
    }

    function syncList() {
        var now = Date.now();
        var scrName = dockWindow.mon && dockWindow.mon.name ? dockWindow.mon.name : "";
        var list = cloneCells(host.dockAppPrefix);
        list.push({ kind: "sep", key: "sep:win" });
        var wins = (dockWindow.visible && scrName !== "") ? (host.dockWins[scrName] || []) : [];
        for (var wj = 0; wj < wins.length; wj++) list.push(cloneCells([wins[wj]])[0]);
        if (wins.length > 0) list.push({ kind: "sep", key: "sep:trash" });
        var tail = cloneCells(host.dockAppTail);
        for (var tj = 0; tj < tail.length; tj++) list.push(tail[tj]);

        var firstBuild = (localSig === "");
        var liveKeys = {};
        for (var lq = 0; lq < list.length; lq++) if (list[lq].key) liveKeys[list[lq].key] = true;
        var LV = {};
        for (var lk2 in localLeaving) if (!liveKeys[lk2] && now - localLeaving[lk2] < host.leaveMs) LV[lk2] = localLeaving[lk2];
        if (!firstBuild) {
            var prev = localItems || [];
            for (var pv = 0; pv < prev.length; pv++) {
                var po = prev[pv];
                if (!po.key || liveKeys[po.key]) continue;
                if (LV[po.key] === undefined) { if (po.leaving) continue; LV[po.key] = now; }
                var at = 0;
                for (var pb = pv - 1; pb >= 0; pb--) {
                    var ix = -1;
                    for (var q = 0; q < list.length; q++) if (list[q].key === prev[pb].key) { ix = q; break; }
                    if (ix >= 0) { at = ix + 1; break; }
                }
                var cp = {};
                for (var f in po) cp[f] = po[f];
                cp.leaving = true; cp.leaveAt = LV[po.key]; cp.fresh = false;
                cp.tl = null; // Never capture a destroyed toplevel while its cell animates out.
                list.splice(at, 0, cp);
            }
        }
        localLeaving = LV;
        var anyLeaving = false;
        for (var lk3 in LV) { anyLeaving = true; break; }
        if (anyLeaving) leaveTimer.restart();

        var nowKeys = {}, nA = 0, nS = 0, sig = [];
        for (var n = 0; n < list.length; n++) {
            var it = list[n];
            it.nA = nA; it.nS = nS;
            if (it.kind === "sep") nS++; else nA++;
            if (it.key && !it.leaving) {
                it.fresh = !firstBuild && !localKnown[it.key];
                nowKeys[it.key] = true;
            }
            sig.push(it.kind + ":" + (it.key || "") + ":" + it.running + ":" + (it.pinned ? "P" : "") + ":" + (it.icon || "") + (it.leaving ? ":L" : ""));
        }
        localAppCount = nA;
        localSepCount = nS;
        localKnown = nowKeys;
        if (host.pinDropCommit || host.pinDropFull)
            for (var fq = 0; fq < list.length; fq++) list[fq].fresh = false;

        var s = sig.join("|");
        if (s !== localSig) {
            localSig = s;
            var map = {};
            for (var mi = 0; mi < list.length; mi++) map[list[mi].key] = list[mi];
            localMap = map;
            localItems = list;
            dockValues = list.map(function (it) { return { key: it.key }; });
        }
    }

    Timer { id: leaveTimer; interval: lm.host.leaveMs + 30; onTriggered: lm.syncList() }
}
