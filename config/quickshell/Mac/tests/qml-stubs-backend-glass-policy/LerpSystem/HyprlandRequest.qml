pragma Singleton
// Recording Hyprland request client. reply is returned verbatim; throwNext
// makes the next request fail so the policy's error path can be tested.
import QtQuick

QtObject {
    id: root
    property var calls: []
    property string reply: ""
    property bool throwNext: false
    property int _nextId: 0
    property var _pending: []

    signal finished(int requestId, string reply, bool ok)

    function request(socketPath, command) {
        calls = calls.concat([[socketPath, command]]);
        if (throwNext) {
            throwNext = false;
            throw new Error("fake Hyprland request failure");
        }
        return reply;
    }

    function requestAsync(socketPath, command) {
        var id = ++_nextId;
        calls = calls.concat([[socketPath, command]]);
        var ok = true;
        var out = reply;
        if (throwNext) {
            throwNext = false;
            ok = false;
            out = "";
        }
        _pending.push({ id: id, reply: out, ok: ok });
        return id;
    }

    function cancel(requestId) {
        _pending = _pending.filter(function (entry) { return entry.id !== requestId; });
    }

    function flush() {
        while (_pending.length > 0) {
            var entry = _pending.shift();
            root.finished(entry.id, entry.reply, entry.ok);
        }
    }

    function reset() {
        calls = [];
        reply = "";
        throwNext = false;
        _pending = [];
    }
}
