import QtQuick

Row {
    id: root
    property int percentage: 0
    property bool charging: false
    property bool showPercentage: false
    property real u: 1.0
    property string fontFamily: "Open Runde"
    property color textColor: "white"
    property real borderAlpha: 0.65
    property real iconWidth: 26 * u
    property real iconHeight: 12 * u

    readonly property int clampedPct: Math.max(0, Math.min(100, percentage))

    spacing: 6 * u

    Text {
        visible: root.showPercentage
        anchors.verticalCenter: parent.verticalCenter
        text: root.clampedPct + "%"
        color: root.textColor
        font.family: root.fontFamily
        font.pixelSize: 13 * root.u
        font.weight: Font.Medium
    }

    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: root.iconWidth
        height: root.iconHeight

        Rectangle {
            id: batBody
            width: parent.width - 3 * root.u
            height: parent.height
            radius: Math.max(2, root.iconHeight * 0.30)
            color: "transparent"
            border.width: Math.max(1, 1.2 * root.u)
            border.color: Qt.rgba(1, 1, 1, root.borderAlpha)

            Rectangle {
                x: 2 * root.u
                y: 2 * root.u
                height: parent.height - 4 * root.u
                width: Math.max(2 * root.u, (parent.width - 4 * root.u) * root.clampedPct / 100)
                radius: Math.max(1, (parent.height - 4 * root.u) * 0.22)
                color: root.charging ? "#34c759" : (root.clampedPct <= 20 ? "#ff453a" : "white")
            }
        }

        Rectangle {
            x: batBody.width + 1 * root.u
            anchors.verticalCenter: batBody.verticalCenter
            width: 1.5 * root.u
            height: Math.max(3, root.iconHeight * 0.34)
            radius: Math.max(1, root.u)
            color: Qt.rgba(1, 1, 1, root.borderAlpha)
        }
    }
}
