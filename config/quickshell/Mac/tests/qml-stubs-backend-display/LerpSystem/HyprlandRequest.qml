pragma Singleton
// Recording Hyprland request client. `calls` keeps the exact socket path and
// command string, so tests assert the generated hl.monitor expression and the
// refresh burst rather than any production helper shape.
import QtQml

QtObject {
    id: root
    property var monitors: []
    property var calls: []
    property string monitorsReply: ""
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
        if (command === "j/monitors")
            return monitorsReply !== "" ? monitorsReply : JSON.stringify(monitors);
        return "ok";
    }

    function requestAsync(socketPath, command) {
        var id = ++_nextId;
        var next = calls.slice();
        next.push({ socket: socketPath, command: command });
        calls = next;

        var ok = true;
        var out = command === "j/monitors"
            ? (monitorsReply !== "" ? monitorsReply : JSON.stringify(monitors))
            : "ok";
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
