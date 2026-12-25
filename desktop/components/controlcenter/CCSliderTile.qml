import QtQuick
import ".."
import "../../ui/CanvasDraw.js" as CD

CCTile {
    id: root

    required property string title
    required property string demiFont
    required property real value
    required property string leftKind
    required property string rightKind
    property int leftLevel: 1
    property int rightLevel: 3
    property bool editing: false
    property bool openable: true
    property string accessoryKind: ""

    signal opened
    signal moved(real value)

    readonly property bool tall: height > width && height > 96
    readonly property bool fullW: width > 180 && !tall
    readonly property bool hasAccessory: accessoryKind !== ""
    readonly property real clampedVal: Math.max(0, Math.min(1, value))

    anchors.fill: parent
    clickable: false
    radius: fullW ? 26 : 32

    HoverHandler {
        id: tileHoverHandler
        enabled: !root.editing
    }

    MouseArea {
        visible: root.openable && !root.tall && !root.editing
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.opened()
    }

    // Horizontal layouts (4x1 and 2x1).
    Text {
        visible: !root.tall
        x: 15
        y: 11
        text: root.title
        color: root.fg
        font.family: root.demiFont
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    CCTileChevron {
        visible: !root.tall && root.openable && (!root.hasAccessory || root.fullW)
        y: 12
        anchors.right: parent.right
        anchors.rightMargin: 14
        active: tileHoverHandler.hovered && !root.editing
        color: root.fg2
    }

    CCBtn {
        visible: !root.tall && root.hasAccessory && !root.fullW
        t: root.t
        gx: root.gx
        d: 18
        bare: true
        glass: false
        x: parent.width - 14 - 18
        y: 10
        kind: root.accessoryKind
        on: false
        onClicked: root.opened()
    }

    CCSlider {
        visible: !root.tall
        enabled: !root.editing
        x: 12
        y: 29
        width: (root.hasAccessory && root.fullW) ? (parent.width - 24 - 32) : (parent.width - 24)
        showRightIcon: root.fullW
        tileHover: tileHoverHandler.hovered
        t: root.t
        gx: root.gx
        value: root.value
        leftKind: root.leftKind
        leftLevel: root.leftLevel
        rightKind: root.rightKind
        rightLevel: root.rightLevel
        onMoved: function (v) { root.moved(v); }
    }

    CCBtn {
        visible: !root.tall && root.hasAccessory && root.fullW
        t: root.t
        gx: root.gx
        d: 26
        glass: false
        x: parent.width - 13 - 26
        y: 28
        kind: root.accessoryKind
        on: false
        onClicked: root.opened()
    }

    // Tall vertical capsule layout (1x2).
    Item {
        visible: root.tall
        anchors.fill: parent

        Canvas {
            id: vertFill
            visible: root.tall
            anchors.fill: parent
            antialiasing: true
            property real val: root.clampedVal
            property bool darkMode: root.t.dark
            onValChanged: if (root.tall && visible) requestPaint()
            onDarkModeChanged: if (root.tall && visible) requestPaint()
            onWidthChanged: if (root.tall && visible) requestPaint()
            onHeightChanged: if (root.tall && visible) requestPaint()
            onVisibleChanged: if (root.tall && visible) requestPaint()
            onPaint: {
                if (!root.tall || !visible) return;
                var ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0 || val <= 0.001) return;
                var r = Math.min(root.radius, width / 2, height / 2);
                ctx.save();
                CD.roundRect(ctx, 0, 0, width, height, r);
                ctx.clip();
                var fh = Math.round(height * val);
                ctx.fillStyle = darkMode ? "rgba(242,242,247,0.92)" : "rgba(255,255,255,0.95)";
                ctx.fillRect(0, height - fh, width, fh);
                ctx.restore();
            }
        }

        BarGlyph {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            width: 20
            height: 20
            kind: root.leftKind
            level: root.clampedVal > 0.66 ? 3 : (root.clampedVal > 0.33 ? 2 : 1)
            color: root.clampedVal > 0.24 ? "#1C1C1E" : root.fg
        }

        MouseArea {
            id: vertMa
            anchors.fill: parent
            enabled: root.tall && !root.editing
            preventStealing: true
            cursorShape: Qt.SizeVerCursor
            function emitAt(my) {
                var v = Math.max(0, Math.min(1, 1 - my / Math.max(1, height)));
                root.moved(v);
            }
            onPressed: function (mouse) { emitAt(mouse.y); }
            onPositionChanged: function (mouse) { if (pressed) emitAt(mouse.y); }
        }

        CCBtn {
            visible: root.tall && root.openable && !root.editing && (root.hasAccessory || tileHoverHandler.hovered)
            z: 2
            t: root.t
            gx: root.gx
            d: 20
            bare: true
            glass: false
            anchors.horizontalCenter: parent.horizontalCenter
            y: 10
            kind: root.hasAccessory ? root.accessoryKind : "chevR"
            on: false
            onClicked: root.opened()
        }
    }
}
