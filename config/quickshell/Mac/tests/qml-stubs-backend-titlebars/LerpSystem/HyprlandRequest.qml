pragma Singleton
// Recording Hyprland socket client. `replies` is a queue of reply strings; an
// empty queue means "ok". A failed reply makes the service retry the whole
// three-request sequence on its next 5 s tick.
import QtQml

QtObject {
    id: root
    property var calls: []
    property var replies: []
    property bool throwNext: false
    property int _nextId: 0
    property var _pending: []

    signal finished(int requestId, string reply, bool ok)

    function request(socketPath, command) {
        var next = calls.slice();
        next.push({ socket: socketPath, command: command });
        calls = next;

        if (throwNext) {
            throwNext = false;
            throw new Error("fake Hyprland request failure");
        }
        if (replies.length > 0) return replies.shift();
        return "ok";
    }

    function requestAsync(socketPath, command) {
        var id = ++_nextId;
        var next = calls.slice();
        next.push({ socket: socketPath, command: command });
        calls = next;

        var ok = true;
        var out = "ok";
        if (throwNext) {
            throwNext = false;
            ok = false;
            out = "";
        } else if (replies.length > 0) {
            out = replies.shift();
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
        replies = [];
        throwNext = false;
        _pending = [];
    }
}
