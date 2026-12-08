pragma Singleton
// Recording `j/activewindow` client: `reply` is returned verbatim,
// `throwNext` fails once, and `calls` keeps socket path plus command.
import QtQml

QtObject {
    id: root
    property string reply: "{}"
    property bool throwNext: false
    property var calls: []
    property int _nextId: 0
    property var _pending: []

    signal finished(int requestId, string reply, bool ok)

    function request(socketPath, command) {
        var next = calls.slice();
        next.push({ socket: String(socketPath), command: String(command) });
        calls = next;
        if (throwNext) {
            throwNext = false;
            throw new Error("fake Hyprland request failure");
        }
        return reply;
    }

    function requestAsync(socketPath, command) {
        var id = ++_nextId;
        var next = calls.slice();
        next.push({ socket: String(socketPath), command: String(command) });
        calls = next;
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
}
