pragma Singleton
import QtQuick

QtObject {
    property var calls: []
    property bool defaultNodeResult: false

    function reset() {
        calls = [];
        defaultNodeResult = false;
    }

    function setDefaultAudioNode(nodeName, isSource) {
        var next = calls.slice();
        next.push({ nodeName: String(nodeName || ""), isSource: isSource === true });
        calls = next;
        return defaultNodeResult;
    }
}
