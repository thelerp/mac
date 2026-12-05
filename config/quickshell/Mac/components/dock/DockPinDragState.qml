import QtQuick
import Quickshell

Scope {
    id: drag

    required property var host

    property bool pinDragActive: false
    property string pinDragScreen: ""
    property real pinDragX: 0
    property var pinDragEntry: null
    property var pinDropIndexes: ({})
    property bool pinDropCommit: false
    property bool pinDropFull: false

    Timer {
        id: pinDropFullTimer
        interval: 320
        repeat: false
        onTriggered: drag.pinDropFull = false
    }

    function beginPinDrag(screenName, globalX, entry) {
        pinDragActive = true;
        pinDragScreen = screenName || "";
        pinDragX = globalX;
        pinDragEntry = entry;
    }

    function updatePinDrag(screenName, globalX) {
        if (pinDragActive && pinDragScreen === screenName) pinDragX = globalX;
    }

    function setPinDropIndex(screenName, idx) {
        var next = pinDropIndexes;
        next[screenName] = idx;
        pinDropIndexes = next;
    }

    function dropPin(screenName) {
        if (!pinDragActive || pinDragScreen !== screenName) return false;
        var at = pinDropIndexes[screenName], entry = pinDragEntry;
        pinDropCommit = true; pinDropFull = true; pinDropFullTimer.restart();
        pinDragActive = false; pinDragScreen = ""; pinDragX = 0; pinDragEntry = null;
        var ok = entry ? host.pinApp(entry, at) : false;
        host.rebuild();
        pinDropCommit = false;
        return ok;
    }

    function clearPinDrag(defer) {
        pinDropCommit = defer === true;
        pinDragActive = false;
        pinDragScreen = "";
        pinDragX = 0;
        pinDragEntry = null;
    }

    function beginDropCommit() {
        pinDropCommit = true;
        pinDropFull = true;
        pinDropFullTimer.restart();
    }

    function endDropCommit() {
        host.rebuild();
        pinDropCommit = false;
    }
}
