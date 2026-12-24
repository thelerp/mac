import QtQuick
import ".."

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

    readonly property bool fullW: width > 180
    readonly property bool hasAccessory: accessoryKind !== ""

    anchors.fill: parent
    clickable: false
    radius: 32

    HoverHandler {
        id: tileHover
    }

    MouseArea {
        visible: root.openable
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.opened()
    }

    Text {
        x: 18
        y: 11
        text: root.title
        color: root.fg
        font.family: root.demiFont
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    CCTileChevron {
        visible: root.openable && (!root.hasAccessory || root.fullW)
        y: 12
        anchors.right: parent.right
        anchors.rightMargin: 16
        active: tileHover.hovered && !root.editing
        color: root.fg2
    }

    CCBtn {
        visible: root.hasAccessory && !root.fullW
        t: root.t
        gx: root.gx
        d: 18
        bare: true
        glass: false
        x: parent.width - 16 - 18
        y: 10
        kind: root.accessoryKind
        on: false
        onClicked: root.opened()
    }

    CCSlider {
        x: 16
        y: 29
        width: (root.hasAccessory && root.fullW) ? (parent.width - 32 - 32) : (parent.width - 32)
        showRightIcon: root.fullW
        tileHover: tileHover.hovered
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
        visible: root.hasAccessory && root.fullW
        t: root.t
        gx: root.gx
        d: 26
        glass: false
        x: parent.width - 15 - 26
        y: 28
        kind: root.accessoryKind
        on: false
        onClicked: root.opened()
    }
}
