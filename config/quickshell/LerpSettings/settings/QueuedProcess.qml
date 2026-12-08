import QtQuick
import Quickshell.Io

// Runs commands serially, coalescing queued entries that share a non-empty key
// so slider drags and rapid toggles always apply the latest state without drops.
QtObject {
    id: runner

    property var _queue: []
    property bool _destroyed: false
    property bool _active: false
    property int _runId: 0
    property bool _exitSeen: false
    property int _exitCode: -1
    property bool _outSeen: false
    property bool _errSeen: false
    property string _lastOut: ""
    property string _lastErr: ""

    readonly property bool running: proc.running || _active
    readonly property bool pending: _queue.length > 0

    signal finished(int code, string stdoutText, string stderrText)
    signal drained()

    function enqueue(cmd, key) {
        if (_destroyed || !Array.isArray(cmd) || cmd.length === 0)
            return;
        var k = key !== undefined && key !== null ? String(key) : "";
        if (k !== "") {
            var next = [];
            for (var i = 0; i < _queue.length; i++) {
                if (_queue[i].key !== k)
                    next.push(_queue[i]);
            }
            next.push({ cmd: cmd, key: k });
            _queue = next;
        } else {
            _queue = _queue.concat([{ cmd: cmd, key: "" }]);
        }
        _pump();
    }

    function _pump() {
        if (_destroyed || _active || proc.running || _queue.length === 0)
            return;
        var item = _queue[0];
        _queue = _queue.slice(1);
        _active = true;
        _runId += 1;
        _exitSeen = false;
        _exitCode = -1;
        _outSeen = false;
        _errSeen = false;
        _lastOut = "";
        _lastErr = "";
        proc.command = item.cmd;
        proc.running = true;
    }

    function _settle(runId, force) {
        if (_destroyed || !_active || runId !== _runId)
            return;
        if (!force && (!_exitSeen || !_outSeen || !_errSeen))
            return;
        _active = false;
        var code = _exitSeen ? _exitCode : -1;
        var out = _lastOut;
        var err = _lastErr;
        finished(code, out, err);
        if (_destroyed)
            return;
        if (_queue.length > 0)
            Qt.callLater(_pump);
        else if (!_active && !proc.running)
            drained();
    }

    property Process proc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                runner._lastOut = String(text || "");
                runner._outSeen = true;
                runner._settle(runner._runId, false);
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                runner._lastErr = String(text || "");
                runner._errSeen = true;
                runner._settle(runner._runId, false);
            }
        }
        onExited: (code, status) => {
            if (runner._destroyed)
                return;
            runner._exitSeen = true;
            runner._exitCode = code;
            var id = runner._runId;
            runner._settle(id, false);
            if (runner._active && runner._runId === id)
                Qt.callLater(function () { runner._settle(id, true); });
        }
        onRunningChanged: {
            if (!proc.running && runner._active && !runner._destroyed) {
                var id = runner._runId;
                Qt.callLater(function () { runner._settle(id, true); });
            }
        }
    }

    Component.onDestruction: {
        _destroyed = true;
        _active = false;
        _queue = [];
    }
}
