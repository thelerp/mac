import QtQuick
import Quickshell.Io

// Per-plugin settings store for one plugin card. The shell owns the
// config.json; this object only reads it and asks the shell to write it.
QtObject {
    id: store

    property string pluginId: ""
    property var defaults: ({})
    property var data: ({})
    property var pending: ({})
    property var queue: []
    property bool active: false
    property var activeItem: null
    property bool activeRejected: false
    property string error: ""
    property string errorKind: ""
    property int generation: 0
    property string configHome: ""

    readonly property string path: configHome + "/lerp/plugins/" + pluginId + "/config.json"

    // Tracks stdout and exit order for the active writer run.
    property bool _exitSeen: false
    property int _exitCode: 0
    property bool _streamSeen: false
    property bool _finished: false

    function has(object, key) {
        return object !== null && object !== undefined
                && Object.prototype.hasOwnProperty.call(object, key);
    }

    function get(key) {
        if (has(pending, key)) return pending[key];
        if (has(data, key)) return data[key];
        if (has(defaults, key)) return defaults[key];
        return undefined;
    }

    function set(key, value) {
        if (pluginId === "" || !key || value === undefined || value === null) return false;

        error = "";
        errorKind = "";

        var nextPending = Object.assign({}, pending);
        nextPending[key] = value;
        pending = nextPending;
        generation += 1;

        queue = queue.filter(function(entry) { return entry.key !== key; }).concat([{ key: key, value: value }]);

        sendNext();
        return true;
    }

    function sendNext() {
        if (active || writer.running || queue.length === 0) return;

        var item = queue[0];
        queue = queue.slice(1);

        activeItem = item;
        active = true;
        activeRejected = false;
        _exitSeen = false;
        _exitCode = 0;
        _streamSeen = false;
        _finished = false;

        writer.command = ["qs", "-c", "Lerp", "ipc", "call", "plugins", "set", "--",
                          pluginId, item.key, String(item.value)];
        writer.running = true;
    }

    function finishItem() {
        if (_finished) return;
        _finished = true;

        var item = activeItem;
        var code = _exitCode;
        var refused = activeRejected;

        active = false;
        activeItem = null;

        if (refused) {
            errorKind = "rejected";
            error = "Could not save plugin setting";
            if (item !== null && has(pending, item.key) && pending[item.key] === item.value) {
                var nextPending = Object.assign({}, pending);
                delete nextPending[item.key];
                pending = nextPending;
                generation += 1;
            }
        } else if (code !== 0) {
            errorKind = "unavailable";
            error = "Could not save plugin setting";
            queue = [];
            pending = ({});
            generation += 1;
        }

        if (queue.length > 0) Qt.callLater(sendNext);
    }

    function loadText() {
        var parsed;
        try {
            parsed = JSON.parse(file.text());
        } catch (e) {
            console.warn("PluginSettings: could not parse " + path + ": " + e);
            generation += 1;
            return;
        }

        if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) return;

        data = parsed;

        var remaining = {};
        var removed = false;
        for (var key in pending) {
            if (!has(pending, key)) continue;
            if (has(parsed, key) && parsed[key] === pending[key]) removed = true;
            else remaining[key] = pending[key];
        }
        if (removed) pending = remaining;

        generation += 1;
    }

    property FileView file: FileView {
        path: store.pluginId !== "" && store.configHome !== "" ? store.path : ""
        watchChanges: true
        printErrors: false
        onLoaded: store.loadText()
        onFileChanged: file.reload()
        onLoadFailed: store.generation += 1
    }

    property Process writer: Process {
        onRunningChanged: {
            if (writer.running || !store.active) return;
            Qt.callLater(function() {
                if (store.active && !writer.running) store.finishItem();
            });
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!store.active) return;
                store._streamSeen = true;
                store.activeRejected = String(text).trim() === "false";
                if (store._exitSeen) store.finishItem();
            }
        }
        onExited: function(code) {
            if (!store.active) return;
            store._exitSeen = true;
            store._exitCode = code;
            if (store._streamSeen) store.finishItem();
            else Qt.callLater(store.finishItem);
        }
    }
}
