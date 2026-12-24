import QtQuick

// Exterior continuous-supercircle drop shadow for analytical glass surfaces.
ShaderEffect {
    id: sh
    z: -1
    required property real targetWidth
    required property real targetHeight
    property real radius: 22
    property real spread: 16
    property real offsetY: 4
    property real shadowAlpha: 0.12

    visible: targetWidth > 1 && targetHeight > 1 && shadowAlpha > 0.001
    x: -spread
    y: -spread
    width: targetWidth + spread * 2
    height: targetHeight + spread * 2
    fragmentShader: Qt.resolvedUrl("../glassshadow.frag.qsb")

    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d boxSize: Qt.vector2d(targetWidth, targetHeight)
    property vector2d offset: Qt.vector2d(0, offsetY)
    property color shadowColor: Qt.rgba(0, 0, 0, shadowAlpha)
}
