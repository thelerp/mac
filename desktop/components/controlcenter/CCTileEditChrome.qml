import QtQuick
import UI

Item {
    id: chrome

    property bool lightSurface: false
    property bool resizable: false
    property real cornerRadius: 32
    property var gridItem: null

    signal removeClicked
    signal resizeClicked
    signal resizeStarted
    signal resizeMoved(real dx, real dy)
    signal resizeEnded(bool dragged)
    signal resizeCanceled

    anchors.fill: parent
    z: 22

    Rectangle {
        id: removeBtn
        x: -3
        y: -3
        width: 22
        height: 22
        radius: 11
        color: removeMa.pressed
            ? Qt.rgba(0.86, 0.24, 0.22, 0.96)
            : (removeMa.containsMouse
                ? Qt.rgba(0.26, 0.29, 0.33, 0.96)
                : Qt.rgba(0.18, 0.21, 0.24, 0.92))
        border.width: 0.9
        border.color: Qt.rgba(1, 1, 1, removeMa.containsMouse ? 0.34 : 0.20)
        scale: removeMa.pressed ? 0.90 : (removeMa.containsMouse ? 1.08 : 1.0)

        Behavior on scale {
            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            ColorAnimation { duration: Theme.fast }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 9
            height: 2
            radius: 1
            color: "#FFFFFF"
        }

        MouseArea {
            id: removeMa
            anchors.fill: parent
            anchors.margins: -3
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chrome.removeClicked()
        }
    }

    Item {
        visible: chrome.resizable
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 36
        height: 36

        Canvas {
            id: resizeArc
            anchors.fill: parent
            antialiasing: true
            property bool hov: resizeMa.containsMouse || resizeMa.pressed
            property bool onLight: chrome.lightSurface
            property real cr: chrome.cornerRadius
            onHovChanged: requestPaint()
            onOnLightChanged: requestPaint()
            onCrChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var r = Math.max(14, Math.min(cr, 32));
                var cx = width - r;
                var cy = height - r;
                var arcR = Math.max(10, r - 4.5);
                if (onLight)
                    ctx.strokeStyle = hov ? "rgba(28,28,30,0.92)" : "rgba(28,28,30,0.48)";
                else
                    ctx.strokeStyle = hov ? "rgba(255,255,255,0.96)" : "rgba(255,255,255,0.62)";
                ctx.lineWidth = hov ? 3.2 : 2.6;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(cx, cy, arcR, 0.13 * Math.PI, 0.37 * Math.PI);
                ctx.stroke();
            }
        }

        MouseArea {
            id: resizeMa
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 28
            height: 28
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.SizeFDiagCursor

            property real pressX: 0
            property real pressY: 0
            property bool dragging: false

            onPressed: function (mouse) {
                var ref = chrome.gridItem || chrome;
                var pt = mapToItem(ref, mouse.x, mouse.y);
                pressX = pt.x;
                pressY = pt.y;
                dragging = false;
                chrome.resizeStarted();
            }
            onPositionChanged: function (mouse) {
                if (!pressed) return;
                var ref = chrome.gridItem || chrome;
                var pt = mapToItem(ref, mouse.x, mouse.y);
                var dx = pt.x - pressX;
                var dy = pt.y - pressY;
                if (!dragging && (dx * dx + dy * dy) > 25) dragging = true;
                if (dragging) chrome.resizeMoved(dx, dy);
            }
            onReleased: {
                var wasDragging = dragging;
                dragging = false;
                chrome.resizeEnded(wasDragging);
                if (!wasDragging) chrome.resizeClicked();
            }
            onCanceled: {
                dragging = false;
                chrome.resizeCanceled();
            }
        }
    }
}
