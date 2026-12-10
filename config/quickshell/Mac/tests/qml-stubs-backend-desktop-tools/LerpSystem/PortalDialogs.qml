pragma Singleton
import QtQml

QtObject {
    property var openPathCalls: []
    property bool openPathReturn: true

    function openPath(path) {
        openPathCalls.push(String(path));
        return openPathReturn;
    }

    function openFolder(dir) {
        openPathCalls.push(String(dir));
        return openPathReturn;
    }

    function reset() {
        openPathCalls = [];
        openPathReturn = true;
    }
}
