pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Effects

Item {
    id: fb
    readonly property bool active: target !== null && topAmount > 0.01
    readonly property real dpr: fb.Window.window ? fb.Window.window.devicePixelRatio : 1
    // Downsample the blurred strip to half resolution; blurMax=48 erases fine detail anyway.
    readonly property real pxScale: 0.5
    visible: active
    property Item target: null
    property real topHold: 51
    property real topDepth: 16
    property real topAmount: 1
    property real blurMax: 48
    property real radiusScale: 1.4
    property color backdropColor: Theme.colors.bg
    readonly property real radius: 22
    readonly property real pad: 24
    readonly property real stripH: topHold + topDepth + pad
    readonly property real sp0: topHold / Math.max(1, stripH)
    readonly property real sp1: (topHold + topDepth) / Math.max(1, stripH)

    function tint(a) {
        return Qt.rgba(fb.backdropColor.r, fb.backdropColor.g, fb.backdropColor.b, a);
    }

    component SmoothBand: Rectangle {
        id: band
        required property color baseColor
        function stopColor(k) {
            return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, fb.topAmount * k);
        }
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: band.stopColor(1.0) }
            GradientStop { position: fb.sp0; color: band.stopColor(1.0) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.125; color: band.stopColor(0.95703) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.25;  color: band.stopColor(0.84375) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.375; color: band.stopColor(0.68359) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.5;   color: band.stopColor(0.50000) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.625; color: band.stopColor(0.31641) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.75;  color: band.stopColor(0.15625) }
            GradientStop { position: fb.sp0 + (fb.sp1 - fb.sp0) * 0.875; color: band.stopColor(0.04297) }
            GradientStop { position: fb.sp1; color: band.stopColor(0.0) }
            GradientStop { position: 1.0; color: band.stopColor(0.0) }
        }
    }

    property bool _mounted: false
    onActiveChanged: if (active) _mounted = true

    // Mount once on first scroll; keep mounted and pause live capture at y=0 to avoid shader churn.
    Loader {
        width: fb.width
        height: Math.min(fb.height, fb.stripH)
        active: fb._mounted
        visible: fb.active
        sourceComponent: Component {
            Item {
                id: part

                SmoothBand { baseColor: fb.backdropColor }

                ShaderEffectSource {
                    id: src
                    sourceItem: fb.active ? fb.target : null
                    sourceRect: Qt.rect(0, 0, part.width, part.height)
                    width: part.width; height: part.height
                    hideSource: false
                    live: fb.active
                    visible: false
                    textureSize: Qt.size(Math.max(1, Math.ceil(part.width * fb.pxScale)),
                                         Math.max(1, Math.ceil(part.height * fb.pxScale)))
                }
                Item {
                    id: blurMask
                    visible: false
                    layer.enabled: true
                    width: part.width; height: part.height
                    SmoothBand { baseColor: "black" }
                }
                MultiEffect {
                    anchors.fill: parent
                    source: src
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: fb.blurMax
                    blur: Math.min(1, fb.radius * fb.radiusScale / fb.blurMax)
                    maskEnabled: true
                    maskSource: blurMask
                }

                Rectangle {
                    id: scrimRect
                    anchors.fill: parent
                    readonly property real scrim: (Theme.dark ? 0.34 : 0.46) * fb.topAmount
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: fb.tint(scrimRect.scrim) }
                        GradientStop { position: fb.sp0; color: fb.tint(scrimRect.scrim) }
                        GradientStop { position: fb.sp1; color: fb.tint(0) }
                        GradientStop { position: 1.0; color: fb.tint(0) }
                    }
                }

                // Block clicks on scrolled-under controls while allowing wheel scrolling through.
                MouseArea {
                    width: parent.width
                    height: fb.topHold
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onWheel: wheel => { wheel.accepted = false; }
                }
            }
        }
    }
}
