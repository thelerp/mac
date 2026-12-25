import QtQuick
import Quickshell
import Quickshell.Wayland
import UI

// Visible screenshot failure status. The shell-owned banner is independent of
// notify-send and the notification daemon, so a missing grim/slurp still
// produces an explanation on screen.
PanelWindow {
    id: win
    required property var host
    required property var screenInfo
    screen: screenInfo
    visible: host.shotErrorVisible && host.shotError !== ""
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { }                                       // never takes input
    WlrLayershell.namespace: "lerp-screenshot-status"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        y: 72
        width: Math.min(parent.width - 48, Math.max(300, text.implicitWidth + 36))
        height: text.implicitHeight + 32
        radius: Theme.radius.md
        color: Qt.rgba(0.12, 0.12, 0.14, 0.95)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        opacity: win.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }

        Text {
            id: text
            anchors.fill: parent
            anchors.margins: 16
            text: win.host.shotError
            color: "white"
            wrapMode: Text.WordWrap
            verticalAlignment: Text.AlignVCenter
            font.family: win.host.fontForWeight(Font.Medium, win.host.fontFamily)
            font.pixelSize: 13
            font.weight: Font.Medium
        }
    }
}
