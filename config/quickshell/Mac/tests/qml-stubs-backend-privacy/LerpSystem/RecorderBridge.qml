pragma Singleton
import QtQml

QtObject {
    id: bridge

    property bool running: false
    property bool nextStartResult: true
    property int cleanupCalls: 0
    property int stopCalls: 0
    property var startCalls: []

    signal recordingFinished(bool ok, string message)

    function reset() {
        running = false;
        nextStartResult = true;
        cleanupCalls = 0;
        stopCalls = 0;
        startCalls = [];
    }

    function cleanupOrphans() {
        cleanupCalls++;
        return 0;
    }

    function startRecording(targetPath, outputs, audio, allOutputs) {
        var next = startCalls.slice();
        next.push({
            targetPath: String(targetPath || ""),
            outputs: Array.isArray(outputs) ? outputs.slice() : [],
            audio: audio === true,
            allOutputs: allOutputs === true
        });
        startCalls = next;
        if (!nextStartResult)
            return false;
        running = true;
        return true;
    }

    function stopRecording() {
        stopCalls++;
        return running;
    }

    function finish(ok, message) {
        running = false;
        recordingFinished(ok !== false, message === undefined ? "" : String(message));
    }
}
