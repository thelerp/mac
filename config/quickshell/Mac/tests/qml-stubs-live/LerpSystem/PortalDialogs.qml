pragma Singleton
import QtQuick

QtObject {
    property int nextId: 1
    property int nextReturnId: -1
    property var calls: []
    signal folderPicked(int requestId, string path, bool ok)

    function pickFolder(title, startDir) {
        calls.push([String(title || ""), String(startDir || "")]);
        if (nextReturnId >= 0) {
            var id = nextReturnId;
            nextReturnId = -1;
            return id;
        }
        return nextId++;
    }

    function reset() {
        calls = [];
        nextId = 1;
        nextReturnId = -1;
    }
}
