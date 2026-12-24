pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Window
import ".."

CCTile {
    id: np

    required property string demiFont
    required property string medFont
    required property string title
    property string artist: ""
    property url source: ""
    property bool retainWhileLoading: false
    property bool hasPlayer: false

    default property alias controls: transportRow.data

    anchors.fill: parent
    clickable: false
    radius: 32

    Rectangle {
        id: artBox
        x: 16
        y: 16
        width: 44
        height: 44
        radius: 12
        color: np.t.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)

        Item {
            id: artMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.smooth: true
            Rectangle {
                anchors.fill: parent
                radius: artBox.radius
                color: "black"
            }
        }

        Image {
            id: npArt
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            source: np.source
            sourceSize: Qt.size(Math.ceil(width * Math.max(1, Screen.devicePixelRatio)),
                                Math.ceil(height * Math.max(1, Screen.devicePixelRatio)))
            retainWhileLoading: np.retainWhileLoading
            asynchronous: true
            smooth: true
            layer.enabled: npArt.status === Image.Ready
            layer.smooth: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: artMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }

        Rectangle {
            visible: npArt.status === Image.Ready
            anchors.fill: parent
            radius: artBox.radius
            color: "transparent"
            border.width: 1
            border.color: np.t.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
        }
    }

    Column {
        x: 16
        y: 70
        width: parent.width - 32
        spacing: 2

        Text {
            width: parent.width
            text: np.title
            color: np.fg
            font.family: np.demiFont
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            visible: np.hasPlayer && np.artist !== ""
            width: parent.width
            text: np.artist
            color: np.fg2
            font.family: np.medFont
            font.weight: Font.Medium
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    Row {
        id: transportRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 41
        spacing: 8
        opacity: np.hasPlayer ? 1 : 0.36
    }
}
