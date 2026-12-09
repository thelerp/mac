pragma Singleton
import QtQml

QtObject {
    property var recentCalls: []
    property var recentResult: []
    property bool throwNext: false

    function reset() {
        recentCalls = [];
        recentResult = [];
        throwNext = false;
    }

    function recentFiles(limit, xbelPath) {
        var next = recentCalls.slice();
        next.push({ limit: Number(limit), xbelPath: xbelPath === undefined ? "" : String(xbelPath) });
        recentCalls = next;
        if (throwNext) {
            throwNext = false;
            throw new Error("fake recentFiles error");
        }
        return recentResult;
    }
}
