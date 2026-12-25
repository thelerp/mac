pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: root

    property string avatarPath: ""
    property string initials: "?"
    property string fontFamily: "Open Runde"
    property real initialsPixelSize: Math.max(12, width * 0.42)
    property color fillColor: Qt.rgba(1, 1, 1, 0.16)
    property color borderColor: Qt.rgba(1, 1, 1, 0.22)
    property real borderWidth: 1

    readonly property int imageStatus: avatarImg.status
    readonly property string resolvedSource: avatarPath !== ""
        ? (avatarPath.indexOf("://") >= 0 ? avatarPath : "file://" + avatarPath)
        : ""

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.fillColor

        Text {
            anchors.centerIn: parent
            visible: avatarImg.status !== Image.Ready
            text: root.initials
            color: "white"
            font.family: root.fontFamily
            font.pixelSize: root.initialsPixelSize
            font.weight: Font.DemiBold
        }
    }

    Item {
        id: avMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "black"
        }
    }

    Image {
        id: avatarImg
        anchors.fill: parent
        source: root.resolvedSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        mipmap: true
        sourceSize: Qt.size(256, 256)
        visible: status === Image.Ready
        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: avMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: root.borderWidth
        border.color: root.borderColor
    }
}
