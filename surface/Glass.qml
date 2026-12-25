// Lock/Greeter Liquid Glass wrapper over LiquidGlass.
import QtQuick

LiquidGlass {
    id: gg

    property var src: null
    property real cornerR: 22
    property real tint: 0.32
    property real shadowAmt: 0.5
    property real uiScale: 1.0

    style: "regular"
    backdrop: src
    cornerRadius: cornerR
    tintMix: tint
    shadowAlpha: shadowAmt
    // SceneBackdrop.glassTexture is pre-blurred slightly; scale interior blur proportionally.
    blurRadius: Math.max(4, 14 * uiScale)
    strength: 1.0
    rim: 0.5
    dark: true
}
