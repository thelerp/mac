import QtQuick
import UI

Item {
    id: tile

    required property var t
    required property var gx
    property real radius: Math.min((width > 110 && height > 100) ? 28 : 32, Math.max(0, Math.min(width, height) * 0.5))
    property bool on: false
    property bool fillWhole: false
    property string onTint: ""
    property bool clickable: false
    signal clicked

    readonly property bool whole: on && (width <= 110 || fillWhole)
    readonly property bool onLightSurface: whole || !t.dark
    readonly property color fg: whole ? Qt.rgba(0.07, 0.07, 0.09, 1) : (t.dark ? Qt.rgba(1, 1, 1, 0.84) : t.fg)
    readonly property color fg2: whole ? Qt.rgba(0.07, 0.07, 0.09, 0.55) : (t.dark ? Qt.rgba(1, 1, 1, 0.56) : t.fg2)

    scale: clickable && ma.pressed ? 0.97 : 1.0
    Behavior on scale {
        NumberAnimation {
            duration: Theme.base
            easing.type: Easing.OutBack
            easing.overshoot: 2.4
        }
    }

    GGlass {
        anchors.fill: parent
        gx: tile.gx
        cornerR: tile.radius
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.radius
        color: tile.onTint !== "" ? tile.onTint : "#F0F0F4"
        opacity: tile.whole ? 1 : 0
        visible: opacity > 0.001
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.slow
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.radius
        color: tile.whole ? "#000000" : (tile.gx.dark ? "#ffffff" : "#000000")
        opacity: tile.clickable && ma.containsMouse ? (tile.whole ? 0.05 : 0.07) : 0
        visible: opacity > 0.001
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
            }
        }
    }

    CornerBorder {
        z: 2
        anchors.fill: parent
        cornerR: tile.radius
        dark: tile.gx.dark
        tint: tile.gx.borderTint
        amount: tile.gx.borderAmount
        lineW: 1.0
        capsuleRim: true
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: tile.clickable
        hoverEnabled: true
        cursorShape: tile.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: tile.clicked()
    }
}
