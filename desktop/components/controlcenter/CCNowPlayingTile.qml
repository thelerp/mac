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

    readonly property bool isStrip: width > 180 && height <= 100
    readonly property bool isLarge: width > 180 && height > 100

    anchors.fill: parent
    clickable: false
    radius: isStrip ? 26 : 28

    Rectangle {
        id: artBox
        x: np.isStrip ? 12 : (np.isLarge ? 16 : 14)
        y: np.isStrip ? Math.round((parent.height - height) / 2) : (np.isLarge ? 16 : 14)
        width: np.isStrip ? 40 : (np.isLarge ? 62 : 44)
        height: width
        radius: np.isLarge ? 12 : 10
        color: np.t.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)

        Item {
            id: artMask
            anchors.fill: parent
            visible: false
            layer.enabled: npArt.status === Image.Ready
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
            layer.effect: npArt.status === Image.Ready ? artMaskFx : null
        }

        Component {
            id: artMaskFx
            MultiEffect {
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
        x: np.isStrip ? 62 : (np.isLarge ? 90 : 14)
        y: np.isStrip ? Math.round((parent.height - height) / 2) : (np.isLarge ? 26 : 70)
        width: np.isStrip
            ? Math.max(0, parent.width - 62 - transportRow.width - 14)
            : (np.isLarge ? Math.max(0, parent.width - 106) : Math.max(0, parent.width - 28))
        spacing: 2

        Text {
            width: parent.width
            text: np.title
            color: np.fg
            font.family: np.demiFont
            font.pixelSize: np.isLarge ? 14 : 12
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
            font.pixelSize: np.isLarge ? 12 : 11
            elide: Text.ElideRight
        }
    }

    Row {
        id: transportRow
        x: np.isStrip ? Math.max(0, parent.width - width - 10) : Math.round((parent.width - width) / 2)
        y: np.isStrip ? Math.round((parent.height - height) / 2) : (np.isLarge ? parent.height - 44 : parent.height - 41)
        spacing: np.isStrip ? 2 : (np.isLarge ? 24 : 8)
        opacity: np.hasPlayer ? 1 : 0.36
    }
}
