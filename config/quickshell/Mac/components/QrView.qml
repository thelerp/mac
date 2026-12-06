import QtQuick
import QtQuick.Shapes
import "QrCode.js" as QrCode

// Pure vector QR code renderer (single ShapePath, zero Canvas).
Rectangle {
    id: root

    property string text: ""
    property int quietZone: 2
    property color foreground: "#111111"
    property color background: "#ffffff"

    readonly property var encoded: QrCode.encode(root.text)
    readonly property int gridSize: encoded.size > 0 ? (encoded.size + quietZone * 2) : 1
    readonly property string svgPath: QrCode.toSvgPath(encoded, quietZone)

    implicitWidth: 148
    implicitHeight: 148
    radius: 10
    color: root.background
    clip: true

    Item {
        anchors.centerIn: parent
        width: root.gridSize
        height: root.gridSize
        scale: Math.min(root.width - 12, root.height - 12) / root.gridSize

        Shape {
            anchors.fill: parent
            antialiasing: false

            ShapePath {
                fillColor: root.foreground
                strokeWidth: 0
                strokeColor: "transparent"

                PathSvg {
                    path: root.svgPath
                }
            }
        }
    }
}
