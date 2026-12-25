pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Holds a one-frame still of each screen while lerp-reload swaps the shell
// underneath, then fades out once the new shell answers IPC. Empty mask keeps
// all mouse and keyboard input flowing straight through to windows below.
ShellRoot {
    id: root

    readonly property string readyPath: Quickshell.env("LERP_COVER_READY") || ""
    readonly property string triggerPath: Quickshell.env("LERP_COVER_TRIGGER") || ""
    readonly property bool reduceMotion: Quickshell.env("LERP_REDUCE_MOTION") === "1"

    property real coverOpacity: 1.0
    property bool readySignaled: false
    property bool revealing: false

    function signalReady() {
        if (readySignaled)
            return;
        readySignaled = true;
        if (readyPath !== "")
            Quickshell.execDetached(["sh", "-c", "printf ok > \"$1\"", "_", readyPath]);
    }

    function startReveal() {
        if (revealing)
            return;
        revealing = true;
        if (reduceMotion) {
            Qt.quit();
            return;
        }
        fadeAnim.start();
    }

    function checkAllCaptured() {
        if (readySignaled || covers.instances.length === 0)
            return;
        for (var i = 0; i < covers.instances.length; i++) {
            if (!covers.instances[i].captured)
                return;
        }
        signalReady();
    }

    NumberAnimation {
        id: fadeAnim
        target: root
        property: "coverOpacity"
        to: 0.0
        duration: 340
        easing.type: Easing.OutCubic
        onFinished: Qt.quit()
    }

    // Fallback ready signal so an unmapped output never stalls lerp-reload.
    Timer {
        interval: 650
        running: !root.readySignaled
        onTriggered: root.signalReady()
    }

    // Hard safety cap so a cancelled reload can never strand the cover.
    Timer {
        interval: 6500
        running: true
        onTriggered: root.startReveal()
    }

    FileView {
        id: triggerFile
        path: root.triggerPath
        printErrors: false
        onLoaded: {
            if (text().length > 0)
                root.startReveal();
        }
    }

    Timer {
        interval: 90
        repeat: true
        running: root.readySignaled && !root.revealing && root.triggerPath !== ""
        onTriggered: triggerFile.reload()
    }

    Variants {
        id: covers
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool captured: still.hasContent

            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: "lerp-restart-cover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            onCapturedChanged: root.checkAllCaptured()

            ScreencopyView {
                id: still
                anchors.fill: parent
                captureSource: win.modelData
                live: false
                opacity: root.coverOpacity
            }
        }
    }
}
