import QtQuick
import Lerp.Core

QtObject {
    readonly property bool solid: GlassPolicy.panelSolid
    property bool dark: true
    property real tint: 0.4
    property real veil: 0
    property color borderTint: "#8A9AB5"
    property real borderAmount: (GlassPolicy.mode === "frost" || solid || GlassPolicy.nativeLiquid) ? 0 : 1
    property bool whiteEdge: true
    property bool analytical: true
    property string variant: "default"
}
