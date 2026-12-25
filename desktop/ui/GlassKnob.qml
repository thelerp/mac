pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property var src: null
    property size srcSize: Qt.size(0, 0)
    property point origin: Qt.point(0, 0)
    property color baseColor: "#2B2B2D"
    property bool glass: false
    property url shaderUrl: Theme.glassShaderUrl
    property bool dark: true
    property real cornerR: height / 2
    property real blurPx: 0
    property real strengthMul: 0.20
    property real liquid: Theme.glassLiquid
    property real rim: Theme.glassRim * 0.70
    property real grain: Theme.glassGrain
    property real tint: Theme.glassTint
    property real tintMul: 0.20
    property real shadowAmt: 0.45
    property color borderTint: Theme.glassBorder
    property real sheenInset: 4
    property bool active: false

    signal failed()

    Loader {
        anchors.fill: parent
        active: root.active && width > 0
        sourceComponent: Item {
            GlassSlab {
                anchors.fill: parent
                src: root.src
                srcSize: root.srcSize
                origin: root.origin
                baseColor: root.baseColor
                glass: root.glass
                shaderUrl: root.shaderUrl
                dark: root.dark
                cornerR: root.cornerR
                blurPx: root.blurPx
                strengthMul: root.strengthMul
                liquid: root.liquid
                rim: root.rim
                grain: root.grain
                tint: root.tint
                tintMul: root.tintMul
                shadowAmt: root.shadowAmt
                onFailed: root.failed()
            }
            CornerBorder {
                anchors.fill: parent
                tint: root.borderTint
                dark: root.dark
                cornerR: root.cornerR
                lineW: 0.8
                amount: 1
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 1
                width: Math.max(4, parent.width - root.sheenInset)
                height: Math.max(2, parent.height * 0.22)
                radius: height / 2
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: Qt.rgba(1, 1, 1, root.dark ? 0.15 : 0.42)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.rgba(1, 1, 1, 0.0)
                    }
                }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - height - 1
                width: Math.max(4, parent.width - root.sheenInset - 2)
                height: Math.max(2, parent.height * 0.16)
                radius: height / 2
                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: Qt.rgba(1, 1, 1, 0.0)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.rgba(1, 1, 1, root.dark ? 0.08 : 0.20)
                    }
                }
            }
        }
    }
}
