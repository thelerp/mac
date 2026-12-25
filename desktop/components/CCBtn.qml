pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import UI
import Lerp.Core

Item {
    id: b
    required property var t
    required property var gx
    property string kind: ""
    property bool on: false
    property real level: 3
    property bool flag: false
    property string onTint: ""
    property real d: 36
    signal clicked()
    property bool bounce: false
    property bool glass: true
    property bool hideGlass: false  // External shader draws the disc (Spotlight split).
    property real iconOpacity: 1
    property real iconBlur: 0
    property real iconScale: 1
    property bool matchMenuBorder: false
    property bool plain: false      // Icon only; parent tile owns clicks.
    property bool bare: false       // Clickable icon with no disc or fill.
    readonly property bool inWide: plain && parent && parent.width > 110
    // One-cell tiles draw a smaller disc with a larger glyph.
    readonly property bool circleBtn: plain && parent && parent.width <= 110
    readonly property bool showGlass: !b.plain && !b.bare && b.glass && !b.hideGlass
    width: circleBtn ? 24 : d; height: width
    scale: (bounce && bma.pressed) ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: Theme.reduceMotion ? 0 : 230; easing.type: Easing.OutBack; easing.overshoot: 3.2 } }
    GGlass { visible: b.showGlass; anchors.fill: parent; gx: b.gx; cornerR: b.d / 2 }
    CornerBorder { visible: b.showGlass && !b.matchMenuBorder; z: 2; anchors.fill: parent; cornerR: b.d / 2; dark: b.gx.dark; tint: b.gx.borderTint; amount: b.gx.borderAmount; lineW: 0.8 }
    MenuBorder { visible: b.showGlass && b.matchMenuBorder && !GlassPolicy.nativeLiquid; z: 2; anchors.fill: parent; cornerR: b.d / 2; dark: b.gx.dark; tint: b.gx.borderTint; amount: 1 }
    Rectangle {
        visible: !b.bare && !b.hideGlass
        anchors.fill: parent
        radius: b.width / 2
        color: b.on ? "#F2F2F7"
                    : (b.plain ? (b.inWide ? (b.t.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12))
                                           : Qt.rgba(1, 1, 1, 0))
                               : (!b.glass ? (b.t.dark ? Qt.rgba(1, 1, 1, bma.containsMouse ? 0.24 : 0.16) : Qt.rgba(0, 0, 0, bma.containsMouse ? 0.18 : 0.12))
                                           : (bma.containsMouse ? (b.t.dark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(1, 1, 1, 0.09)) : Qt.rgba(1, 1, 1, 0))))
        Behavior on color { ColorAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    }
    property real pop: 0
    onOnChanged: popAnim.restart()
    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: b; property: "pop"; to: 1; duration: Theme.fast; easing.type: Easing.OutCubic }
        NumberAnimation { target: b; property: "pop"; to: 0; duration: Theme.reduceMotion ? 0 : 420; easing.type: Easing.OutQuint }
    }
    readonly property real glyphSz: b.circleBtn ? 24 : (b.inWide ? Math.round(b.width * 0.60) : (!b.plain && !b.glass ? Math.round(b.width * 0.54) : Math.round(b.width * 0.48)))
    readonly property color glyphCol: b.on ? (b.onTint !== "" ? Qt.color(b.onTint) : b.t.accent) : (b.t.dark ? Qt.rgba(1, 1, 1, 0.88) : b.t.fg)
    // Cross-fade the tail of iconBlur so the glyph does not snap sharp.
    readonly property real blurFx: b.iconBlur > 0.005 ? Math.min(1, b.iconBlur / 0.35) : 0
    BarGlyph {
        scale: (1 - 0.22 * b.pop) * b.iconScale
        rotation: (b.on ? -14 : 14) * b.pop
        anchors.centerIn: parent
        width: b.glyphSz; height: b.glyphSz
        kind: b.kind; level: b.level; flag: b.flag
        color: b.glyphCol
        opacity: b.iconOpacity * (1 - b.blurFx)
        visible: opacity > 0.001
    }
    Loader {
        active: b.blurFx > 0.001 && b.iconOpacity > 0.001
        anchors.centerIn: parent
        width: b.glyphSz + 32; height: b.glyphSz + 32
        sourceComponent: Item {
            anchors.fill: parent
            Item {
                id: blurSrc
                anchors.fill: parent
                visible: false
                BarGlyph {
                    anchors.centerIn: parent
                    width: b.glyphSz; height: b.glyphSz
                    scale: (1 - 0.22 * b.pop) * b.iconScale
                    rotation: (b.on ? -14 : 14) * b.pop
                    kind: b.kind; level: b.level; flag: b.flag
                    color: b.glyphCol
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: blurSrc
                opacity: b.iconOpacity * b.blurFx
                blurEnabled: true
                blurMax: 24
                blur: b.iconBlur
                autoPaddingEnabled: false
            }
        }
    }
    MouseArea { id: bma; anchors.fill: parent; enabled: !b.plain; hoverEnabled: true; onClicked: b.clicked() }
}
