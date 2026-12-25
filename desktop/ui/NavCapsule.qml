pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
    id: cap
    property bool canBack: false
    property bool canForward: false
    signal back()
    signal forward()
    width: 72
    height: 36
    radius: height / 2
    color: Theme.colors.toolbarButton
    border.width: 1
    border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.07)
    Accessible.role: Accessible.Grouping
    Accessible.name: "Navigation"

    Rectangle {
        anchors.centerIn: parent
        width: 1; height: 18
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }
    Repeater {
        model: 2
        delegate: Item {
            id: btn
            required property int index
            readonly property bool isBack: index === 0
            readonly property bool can: isBack ? cap.canBack : cap.canForward
            x: isBack ? 0 : cap.width / 2
            width: cap.width / 2
            height: cap.height
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: isBack ? "Back" : "Forward"
            Accessible.onPressAction: btn.go()
            function go() {
                if (!btn.can) return;
                if (btn.isBack) cap.back(); else cap.forward();
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: height / 2
                color: Theme.colors.hover
                visible: ma.pressed && btn.can
            }
            Canvas {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: btn.isBack ? 1 : -1
                width: 10; height: 16
                property color ink: btn.can ? Theme.colors.text : Theme.colors.text3
                onInkChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d"); c.reset();
                    c.strokeStyle = ink; c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round";
                    c.beginPath();
                    if (btn.isBack) { c.moveTo(7.5, 1.5); c.lineTo(2, 8); c.lineTo(7.5, 14.5); }
                    else { c.moveTo(2.5, 1.5); c.lineTo(8, 8); c.lineTo(2.5, 14.5); }
                    c.stroke();
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                cursorShape: btn.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: btn.go()
            }
            FocusRing { target: btn; margin: 1; radius: height / 2; lineWidth: 2; ringOpacity: 0.8 }
            Keys.onReturnPressed: btn.go()
            Keys.onSpacePressed: btn.go()
        }
    }
}
