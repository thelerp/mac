import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    required property var host

    readonly property var defaultPinned: [
        "org.gnome.Nautilus", "org.kde.dolphin", "thunar", "firefox", "zen", "chromium", "google-chrome",
        "kitty", "com.mitchellh.ghostty", "org.gnome.Console", "Alacritty", "foot", "code", "discord", "spotify", "steam", "obsidian"
    ]
    property var pinned: defaultPinned
    property bool writingPins: false
    property bool pinReloadPending: false
    property var dockDropRects: ({})

    readonly property var items: host ? host.items : []
    readonly property string configDir: host ? host.configDir : ""

    function rebuild(): void { if (host) host.rebuild(); }

    function pinKey(v) { return String(v || "").replace(/\.desktop$/i, "").toLowerCase(); }

    function dedupePins(list) {
        var out = [], seen = ({}), arr = Array.isArray(list) ? list : [];
        for (var i = 0; i < arr.length; i++) {
            var raw = String(arr[i] || "");
            if (!raw) continue;
            var k = pinKey(raw);
            if (seen[k]) continue;
            seen[k] = true; out.push(raw);
        }
        return out;
    }

    function pinEntry(id) {
        if (!id) return null;
        var e = DesktopEntries.byId(String(id).replace(/\.desktop$/i, ""));
        if (e) return e;
        var key = pinKey(id), vals = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        for (var i = 0; i < vals.length; i++) if (vals[i] && pinKey(vals[i].id) === key) return vals[i];
        return null;
    }

    function canonicalPins(list) {
        var out = [], arr = Array.isArray(list) ? list : [];
        for (var i = 0; i < arr.length; i++) {
            var raw = String(arr[i] || "");
            if (raw === "") continue;
            if (pinKey(raw) === "__apps") { out.push("__apps"); continue; }
            var e = pinEntry(raw);
            out.push(e && e.id ? e.id : raw);
        }
        return dedupePins(out);
    }

    function persistPins(list) {
        var out = canonicalPins(list);
        var json = JSON.stringify(out, null, 2);
        pinned = out;
        writingPins = true;
        pinWriteTimer.restart();
        store.setText(json);
        rebuild();
    }

    function resetPins(): void { persistPins(defaultPinned); }

    function isPinned(id: string): bool {
        if (!id) return false;
        var target = pinKey(id), arr = Array.isArray(pinned) ? pinned : [];
        for (var i = 0; i < arr.length; i++) if (pinKey(arr[i]) === target) return true;
        return false;
    }

    function togglePin(item) {
        if (!item) return;
        var key = item.key !== undefined ? item.key : item.id;
        var id = (item.entry && item.entry.id) ? item.entry.id : item.id;
        var target = pinKey(key), arr = Array.isArray(pinned) ? pinned : [], out = [], found = false;
        for (var i = 0; i < arr.length; i++) {
            if (pinKey(arr[i]) === target) { found = true; continue; }
            out.push(arr[i]);
        }
        if (!found && id) out.push(id);
        persistPins(out);
    }

    function setDockDropRect(name, rect) {
        var next = ({});
        for (var k in dockDropRects) next[k] = dockDropRects[k];
        if (rect) next[name || ""] = rect; else delete next[name || ""];
        dockDropRects = next;
    }

    function canPinAt(name, x, y) {
        var r = dockDropRects ? dockDropRects[name || ""] : null;
        return r ? (x >= r.x && x <= r.x + r.width && y >= r.y && y <= r.y + r.height) : false;
    }

    function pinApp(entry, at) {
        if (!entry || !entry.id) return false;
        var target = pinKey(entry.id), out = Array.isArray(pinned) ? pinned.slice() : [], have = false;
        for (var i = 0; i < out.length; i++) if (pinKey(out[i]) === target) { have = true; break; }
        if (!have) {
            var pos = (at === undefined || at === null) ? out.length : Math.max(0, Math.min(out.length, at));
            out.splice(pos, 0, entry.id);
            persistPins(out);
        }
        return true;
    }

    function reorderPinned(source, from, to) {
        if (to === undefined) { to = from; from = source; source = items; }
        var vis = [];
        for (var i = 0; i < source.length; i++) {
            var it = source[i];
            if (it && it.kind === "app" && it.pinned && (!it.special || it.special === "apps")) vis.push(it);
            else break;
        }
        if (from < 0) return;
        if (from >= vis.length) {
            var ai = source[from];
            if (!ai || ai.special !== "apps") return;
            vis.splice(Math.max(0, Math.min(to, vis.length)), 0, ai);
        } else {
            vis.splice(Math.max(0, Math.min(to, vis.length)), 0, vis.splice(from, 1)[0]);
        }
        var out = [], have = ({});
        for (var v = 0; v < vis.length; v++) { out.push(vis[v].special === "apps" ? "__apps" : vis[v].entry.id); have[pinKey(vis[v].key)] = true; }
        for (var p = 0; p < pinned.length; p++) if (!have[pinKey(pinned[p])]) out.push(pinned[p]);
        persistPins(dedupePins(out));
    }

    function resetAppsSlot() {
        var out = [];
        for (var i = 0; i < pinned.length; i++) if (pinKey(pinned[i]) !== "__apps") out.push(pinned[i]);
        persistPins(out);
    }

    Timer {
        id: pinWriteTimer; interval: 1000; repeat: false
        onTriggered: { root.writingPins = false; if (root.pinReloadPending) { root.pinReloadPending = false; pinReloadSoon.restart(); } }
    }
    Timer { id: pinReloadSoon; interval: 60; repeat: false; onTriggered: store.reload() }

    FileView {
        id: store
        path: root.configDir + "/pinned.json"
        printErrors: false
        onSaveFailed: {
            root.writingPins = false; pinWriteTimer.stop();
            if (root.pinReloadPending) { root.pinReloadPending = false; pinReloadSoon.restart(); }
        }
        onLoaded: {
            var a;
            try { a = JSON.parse(text()); } catch (err) { return; }
            if (!Array.isArray(a)) return;
            var d = root.canonicalPins(a);
            if (root.writingPins) {
                if (JSON.stringify(d) !== JSON.stringify(root.pinned)) root.pinReloadPending = true;
                return;
            }
            var changed = JSON.stringify(d) !== JSON.stringify(root.pinned);
            var dirty = JSON.stringify(d) !== JSON.stringify(a);
            if (!changed && !dirty) return;
            root.pinned = d;
            if (dirty) root.persistPins(d); else root.rebuild();
        }
    }
}
