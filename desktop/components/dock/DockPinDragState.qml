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

    function beginPinDrag(screenName: string, globalX: real, entry: var): void {
        pinDragActive = true;
        pinDragScreen = screenName || "";
        pinDragX = globalX;
        pinDragEntry = entry;
    }

    function updatePinDrag(screenName: string, globalX: real): void {
        if (pinDragActive && pinDragScreen === screenName) pinDragX = globalX;
    }

    function setPinDropIndex(screenName: string, idx: int): void {
        var next = pinDropIndexes;
        next[screenName] = idx;
        pinDropIndexes = next;
    }

    function dropPin(screenName: string): bool {
        if (!pinDragActive || pinDragScreen !== screenName) return false;
        var at = pinDropIndexes[screenName], entry = pinDragEntry;
        pinDropCommit = true; pinDropFull = true; pinDropFullTimer.restart();
        pinDragActive = false; pinDragScreen = ""; pinDragX = 0; pinDragEntry = null;
        var ok = entry ? host.pinApp(entry, at) : false;
        host.rebuild();
        pinDropCommit = false;
        return ok;
    }

    function clearPinDrag(defer: bool): void {
        pinDropCommit = defer === true;
        pinDragActive = false;
        pinDragScreen = "";
        pinDragX = 0;
        pinDragEntry = null;
    }

    function beginDropCommit(): void {
        pinDropCommit = true;
        pinDropFull = true;
        pinDropFullTimer.restart();
    }

    function endDropCommit(): void {
        host.rebuild();
        pinDropCommit = false;
    }
}
