// Shared fullscreen modal overlay shell for Lerp system dialogs.
// Targets the focused Hyprland monitor with the same clean sheet chrome as PolkitApp.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import UI

Scope {
    id: root

    property bool open: false
    property real modalWidth: 440
    property real modalMaxHeight: 620
    property real contentHeight: 0
    property bool dismissible: true
    property bool acceptOnEnter: true
    property string layerNamespace: "lerp-dialog"
    property string accessibleName: "Dialog"
    default property alias content: body.data

    signal dismissed()
    signal accepted()

    function shake() {
        if (!Theme.reduceMotion) shakeAnim.restart();
    }

    function focusContent() {
        keyCatcher.forceActiveFocus();
    }

    function computeVisibleHeight() {
        if (root.contentHeight > 0) return root.contentHeight;
        var h = 0;
        for (var i = 0; i < body.children.length; i++) {
            var ch = body.children[i];
            if (ch && ch.visible) {
                var chH = ch.implicitHeight > 0 ? ch.implicitHeight : ch.height;
                if (chH > h) h = chH;
            }
        }
        return h;
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: card; property: "shakeOffset"; to: -10; duration: Theme.fast; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "shakeOffset"; to: 9; duration: Theme.fast; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "shakeOffset"; to: -6; duration: Theme.fast; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "shakeOffset"; to: 4; duration: Theme.fast; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "shakeOffset"; to: 0; duration: Theme.fast; easing.type: Easing.OutQuad }
    }

    property string latchedScreenName: ""
    function pickScreenName() {
        var focused = Hyprland.focusedMonitor;
        if (focused && focused.name) {
            var all = Quickshell.screens;
            for (var i = 0; i < all.length; i++) {
                if (all[i] && all[i].name === focused.name) return all[i].name;
            }
        }
        return (Quickshell.screens.length > 0 && Quickshell.screens[0]) ? Quickshell.screens[0].name : "";
    }
    Component.onCompleted: if (open) latchedScreenName = pickScreenName()
    onOpenChanged: {
        if (open) latchedScreenName = pickScreenName();
        else if (!overlay.visible) latchedScreenName = "";
    }

    PanelWindow {
        id: overlay

        visible: root.open || dimBackdrop.opacity > 0.01 || card.opacity > 0.01
        onVisibleChanged: if (!visible && !root.open) root.latchedScreenName = ""
        screen: {
            var all = Quickshell.screens;
            if (root.latchedScreenName !== "") {
                for (var i = 0; i < all.length; i++) {
                    if (all[i] && all[i].name === root.latchedScreenName) return all[i];
                }
            }
            return all.length > 0 ? all[0] : null;
        }

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: root.layerNamespace
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: keyCatcher
            anchors.fill: parent
            focus: root.open

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape && root.dismissible) {
                    root.dismissed();
                    event.accepted = true;
                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.acceptOnEnter) {
                    root.accepted();
                    event.accepted = true;
                }
            }

            Rectangle {
                id: dimBackdrop
                anchors.fill: parent
                color: "black"
                opacity: root.open ? (Theme.dark ? 0.35 : 0.20) : 0
                Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                MouseArea {
                    anchors.fill: parent
                    onClicked: if (root.dismissible) root.dismissed()
                }
            }

            RectangularShadow {
                anchors.fill: card
                radius: card.radius
                offset.y: 10
                blur: 32
                color: Qt.rgba(0, 0, 0, Theme.dark ? 0.50 : 0.22)
                opacity: card.opacity
                scale: card.scale
                cached: false
            }

            Rectangle {
                id: card
                property real shakeOffset: 0
                readonly property real targetHeight: root.contentHeight > 0
                    ? root.contentHeight
                    : root.computeVisibleHeight()

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: shakeOffset
                width: Math.min(root.modalWidth, Math.max(280, overlay.width - 48))
                height: Math.max(80, Math.min(root.modalMaxHeight, Math.min(overlay.height - 72, targetHeight)))
                radius: Theme.radius.xl
                color: Theme.colors.sheet
                border.width: 1
                border.color: Theme.colors.sep
                opacity: root.open ? 1 : 0
                scale: root.open ? 1.0 : (Theme.reduceMotion ? 1.0 : 0.94)
                clip: true

                Accessible.role: Accessible.Dialog
                Accessible.name: root.accessibleName

                Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

                MouseArea { anchors.fill: parent }

                Item {
                    id: body
                    anchors.fill: parent
                }
            }
        }
    }
}
