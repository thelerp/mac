pragma Singleton
// Recording Hyprland request client. The service sends the live hyprsunset
// temperature command here; no socket is opened.
import QtQml

QtObject {
    id: root
    property var calls: []
    property int _nextId: 0

    signal finished(int requestId, string reply, bool ok)

    function request(socketPath, command) {
        var next = calls.slice();
        next.push({ socket: socketPath, command: command });
        calls = next;
        return "ok";
    }

    function requestAsync(socketPath, command) {
        var id = ++_nextId;
        root.request(socketPath, command);
        return id;
    }

    function cancel(requestId) {}

    function reset() {
        calls = [];
        _nextId = 0;
    }
}
