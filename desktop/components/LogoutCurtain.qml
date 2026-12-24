// Fullscreen logout crossfade curtain: dissolves open windows, desktop chrome,
// and the desktop wallpaper into the greeter's wallpaper before triggering
// compositor exit so the 2-VT seamless logout handover has zero hard cut.
import QtQuick
import Quickshell
import Quickshell.Wayland
import UI
import Lerp.Core

Scope {
    id: root

    Component.onCompleted: {
        MenuService.logoutCurtainEnabled = true;
    }

    Variants {
        model: MenuService.loggingOut ? Quickshell.screens : []

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isPrimary: Quickshell.screens.length > 0 && Quickshell.screens[0] === modelData

            screen: modelData
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lerp-logout-curtain"
            WlrLayershell.keyboardFocus: isPrimary
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                id: curtain
                anchors.fill: parent
                opacity: 0.0
                property bool fadeStarted: false

                function startFade() {
                    if (fadeStarted) return;
                    fadeStarted = true;
                    decodeFallbackTimer.stop();
                    fadeAnim.restart();
                }

                Component.onCompleted: {
                    if (MenuService.logoutWallpaper === "" || wpImg.status === Image.Ready || wpImg.status === Image.Error)
                        startFade();
                    else
                        decodeFallbackTimer.restart();
                }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.dark ? "#0b0c12" : "#cfdbe8"
                }

                Image {
                    id: wpImg
                    anchors.fill: parent
                    source: MenuService.logoutWallpaper !== "" ? ("file://" + MenuService.logoutWallpaper) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    sourceSize.width: Math.max(1, Math.min(Math.round(parent.width * (Screen.devicePixelRatio || 1)), 3840))
                    onStatusChanged: {
                        if (status === Image.Ready || status === Image.Error)
                            curtain.startFade();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    cursorShape: Qt.BlankCursor
                }

                Timer {
                    id: decodeFallbackTimer
                    interval: 250
                    running: false
                    onTriggered: curtain.startFade()
                }

                NumberAnimation {
                    id: fadeAnim
                    target: curtain
                    property: "opacity"
                    to: 1.0
                    duration: Theme.reduceMotion ? 30 : 280
                    easing.type: Easing.OutCubic
                    onStopped: {
                        if (win.isPrimary && MenuService.loggingOut)
                            flushTimer.restart();
                    }
                }

                // Wait ~3-4 vblanks so QtQuick swaps and Hyprland scans out the
                // fully opaque greeter-wallpaper frame to the CRTC before exit.
                Timer {
                    id: flushTimer
                    interval: Theme.reduceMotion ? 20 : 65
                    running: false
                    onTriggered: MenuService.finishLogOut()
                }
            }
        }
    }
}
