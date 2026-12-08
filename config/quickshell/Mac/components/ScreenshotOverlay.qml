import QtQuick
import UI
import Quickshell
import Quickshell.Wayland
import LerpCore

PanelWindow {
    id: shotWin

    required property var host
    required property var screenInfo

    readonly property string snapUrl: "file://" + host.shotTmp + "/lerp-screenshot-" + host.shotId + "-" + screenInfo.name + ".ppm"
    readonly property real k: frozenImg.implicitWidth > 0 ? frozenImg.implicitWidth / width : 1

    property real ax: 0
    property real ay: 0
    property real px: 0
    property real py: 0
    readonly property real selX: Math.min(ax, px)
    readonly property real selY: Math.min(ay, py)
    readonly property real selW: Math.abs(px - ax)
    readonly property real selH: Math.abs(py - ay)
    property bool dragging: false
    property bool grabbing: false
    readonly property bool hasSel: selW > 0 && selH > 0

    function capture(x, y, w, h) {
        if (grabbing || !(w > 0 && h > 0))
            return;
        grabbing = true;
        ax = x;
        ay = y;
        px = x + w;
        py = y + h;
        grabFallbackTimer.restart();
        grabTimer.start();
    }

    screen: screenInfo
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "lerp-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Timer {
        id: grabTimer
        // Wait one frame so selection bounds settle and overlays hide before grabbing.
        interval: 40
        repeat: false
        onTriggered: {
            if (!shotWin.grabbing || !shotWin.hasSel) {
                grabFallbackTimer.stop();
                shotWin.grabbing = false;
                shotWin.host.shotClose();
                return;
            }
            const out = shotWin.host.shotTmp + "/lerp-screenshot-out-" + Date.now() + ".png";
            const tw = Math.max(1, Math.round(shotWin.selW * shotWin.k));
            const th = Math.max(1, Math.round(shotWin.selH * shotWin.k));
            const ok = cut.grabToImage(function(res) {
                grabFallbackTimer.stop();
                if (!shotWin.grabbing)
                    return;
                shotWin.grabbing = false;
                const saved = res && res.saveToFile(out);
                shotWin.host.shotClose();
                if (saved)
                    shotWin.host.shotFinish("@", out);
            }, Qt.size(tw, th));
            if (!ok) {
                grabFallbackTimer.stop();
                shotWin.grabbing = false;
                shotWin.host.shotClose();
            }
        }
    }

    Timer {
        id: grabFallbackTimer
        // Safety fallback so a stalled grab cannot deadlock exclusive input.
        interval: Math.max(1500, Theme.slow * 6)
        repeat: false
        onTriggered: {
            if (!shotWin.grabbing)
                return;
            grabTimer.stop();
            shotWin.grabbing = false;
            shotWin.host.shotClose();
        }
    }

    Item {
        id: overlayRoot
        anchors.fill: parent
        focus: true
        opacity: 0

        Component.onCompleted: {
            forceActiveFocus();
            opacity = 1;
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
                easing.type: Easing.OutCubic
            }
        }

        Keys.onPressed: function(event) {
            if (shotWin.grabbing) {
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Escape) {
                shotWin.host.shotClose();
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                shotWin.capture(0, 0, overlayRoot.width, overlayRoot.height);
                event.accepted = true;
            }
        }

        Image {
            id: frozenImg
            anchors.fill: parent
            source: shotWin.snapUrl
            fillMode: Image.Stretch
            cache: false
            smooth: true
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.42)
        }

        Item {
            id: cut
            x: shotWin.selX
            y: shotWin.selY
            width: shotWin.selW
            height: shotWin.selH
            clip: true
            visible: shotWin.hasSel

            Image {
                x: -cut.x
                y: -cut.y
                width: overlayRoot.width
                height: overlayRoot.height
                source: shotWin.snapUrl
                fillMode: Image.Stretch
                cache: false
                smooth: true
            }
        }

        Rectangle {
            x: cut.x
            y: cut.y
            width: cut.width
            height: cut.height
            visible: shotWin.hasSel && !shotWin.grabbing
            color: "transparent"
            border.width: 1.5
            border.color: "#ffffff"
        }

        Rectangle {
            visible: shotWin.hasSel && !shotWin.grabbing
            width: dimLabel.implicitWidth + 16
            height: dimLabel.implicitHeight + 8
            radius: 6
            color: Qt.rgba(0, 0, 0, 0.74)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.2)
            x: Math.min(Math.max(8, shotWin.px + 14), overlayRoot.width - width - 8)
            y: Math.min(Math.max(8, shotWin.py + 14), overlayRoot.height - height - 8)

            Text {
                id: dimLabel
                anchors.centerIn: parent
                text: Math.round(shotWin.selW * shotWin.k) + " \u00d7 " + Math.round(shotWin.selH * shotWin.k)
                color: "#ffffff"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }

        Rectangle {
            visible: !shotWin.hasSel && !shotWin.grabbing
            anchors.top: parent.top
            anchors.topMargin: 28
            anchors.horizontalCenter: parent.horizontalCenter
            width: hintLabel.implicitWidth + 28
            height: hintLabel.implicitHeight + 14
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.74)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.18)

            Text {
                id: hintLabel
                anchors.centerIn: parent
                text: I18n.tr("Drag to select an area   \u2022   Return: whole screen   \u2022   Esc: cancel")
                color: "#ffffff"
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor
            hoverEnabled: true

            onPressed: function(mouse) {
                if (shotWin.grabbing)
                    return;
                if (mouse.button === Qt.RightButton) {
                    shotWin.host.shotClose();
                    return;
                }
                if (mouse.button === Qt.LeftButton) {
                    shotWin.ax = mouse.x;
                    shotWin.ay = mouse.y;
                    shotWin.px = mouse.x;
                    shotWin.py = mouse.y;
                    shotWin.dragging = true;
                }
            }

            onPositionChanged: function(mouse) {
                if (!shotWin.dragging || shotWin.grabbing)
                    return;
                shotWin.px = Math.max(0, Math.min(overlayRoot.width, mouse.x));
                shotWin.py = Math.max(0, Math.min(overlayRoot.height, mouse.y));
            }

            onReleased: function(mouse) {
                if (mouse.button !== Qt.LeftButton || !shotWin.dragging || shotWin.grabbing)
                    return;
                shotWin.dragging = false;
                shotWin.px = Math.max(0, Math.min(overlayRoot.width, mouse.x));
                shotWin.py = Math.max(0, Math.min(overlayRoot.height, mouse.y));
                if (shotWin.selW >= 4 && shotWin.selH >= 4) {
                    shotWin.capture(shotWin.selX, shotWin.selY, shotWin.selW, shotWin.selH);
                } else {
                    shotWin.ax = 0;
                    shotWin.ay = 0;
                    shotWin.px = 0;
                    shotWin.py = 0;
                }
            }
        }
    }
}
