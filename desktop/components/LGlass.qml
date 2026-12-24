import QtQuick
import Lerp.Core
import Lerp.System

Item {
    id: g

    readonly property bool nativePane: GlassPolicy.nativeLiquid
    readonly property bool solid: GlassPolicy.panelSolid
    property bool dark: true
    property real cornerR: 20
    property real tint: 0.4
    property bool analytical: true
    property string variant: "default"
    readonly property bool useAnalytical: g.analytical && bd.available && !g.solid && GlassPolicy.nativeMaterial
    readonly property bool isCompactPill: g.height <= 76

    GlassDropShadow {
        visible: g.useAnalytical && g.width > 1 && g.height > 1
        targetWidth: g.width
        targetHeight: g.height
        radius: g.cornerR
        spread: g.isCompactPill ? 13 : 20
        offsetY: g.isCompactPill ? 3.5 : 5.5
        shadowAlpha: g.isCompactPill ? (g.dark ? 0.12 : 0.07) : (g.dark ? 0.16 : 0.09)
    }

    BackdropShape {
        id: bd
        anchors.fill: parent
        radius: g.cornerR
        variant: g.variant
        active: g.analytical && !g.solid && GlassPolicy.nativeMaterial
    }

    Rectangle {
        anchors.fill: parent
        radius: g.cornerR
        color: g.solid
            ? (g.dark ? "#1b1b1d" : "#f3f3f5")
            : (g.useAnalytical
                ? "transparent"
                : ((g.nativePane || GlassPolicy.mode === "frost")
                    ? GlassPolicy.paneColor(g.dark, g.tint)
                    : (g.dark
                        ? Qt.rgba(0.12, 0.12, 0.13, 0.30 + g.tint * 0.9)
                        : Qt.rgba(1, 1, 1, 0.30 + g.tint * 0.7))))
        border.width: g.nativePane ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, g.dark ? 0.14 : 0.35)
    }
}
