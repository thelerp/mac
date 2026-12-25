pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window

Item {
    id: root

    property var src: null
    property size srcSize: Qt.size(1, 1)
    property point origin: Qt.point(0, 0)
    property color baseColor: "#2B2B2D"
    property bool glass: true
    readonly property bool solid: !Theme.glassEnabled
    property bool flat: Theme.glassStyle === "frost"
    property bool blurOn: Theme.glassBlur !== false
    property real flatBlurPx: Theme.glassBlurPx
    property url shaderUrl: ""
    property bool dark: true
    property string glassStyle: ""
    property real cornerR: height / 2
    property real dispersion: Theme.glassDispersion
    property real strengthMul: 1.0
    property real liquid: 1.0
    property real rim: 0.1125
    property real grain: 0.03
    property real tint: 0.42
    property real tintMul: 1.0
    property real shadowAmt: 0
    property real blurPx: Theme.glassBlurPx

    readonly property bool own: src === null || src === undefined
    readonly property color frosted: Qt.rgba(baseColor.r, baseColor.g, baseColor.b, Math.min(1, Math.max(0, 0.4 + tint * 0.6)))
    readonly property string resolvedStyle: {
        if (root.glassStyle !== "")
            return root.glassStyle;
        if (root.own)
            return "tinted";
        return (root.tint * root.tintMul) < 0.15 ? "clear" : "regular";
    }
    readonly property real resolvedStyleMode: {
        var st = String(resolvedStyle || "regular").toLowerCase();
        if (st === "clear") return 1.0;
        if (st === "control") return 2.0;
        if (st === "tinted" || st === "subtle") return 3.0;
        return 0.0;
    }
    readonly property real resolvedBodyOpacity: {
        var st = String(resolvedStyle || "regular").toLowerCase();
        if (st === "clear") return 0.24;
        if (st === "control") return 0.36;
        if (st === "tinted") return 1.0;
        if (st === "subtle") return root.dark ? 0.54 : 0.68;
        return root.dark ? 0.82 : 0.86;
    }
    readonly property real resolvedSaturation: {
        var st = String(resolvedStyle || "regular").toLowerCase();
        if (st === "control") return 1.28;
        if (st === "tinted") return 1.24;
        if (st === "subtle") return 1.18;
        if (st === "clear") return 1.22;
        return root.dark ? 1.18 : 1.24;
    }
    readonly property real effectiveDpr: (root.Window.window && root.Window.window.devicePixelRatio > 0)
        ? root.Window.window.devicePixelRatio
        : 1.0
    readonly property real pad: root.shadowAmt > 0.001 && !root.flat ? 20 : 2

    signal failed()

    Item {
        id: dummyItem
        width: 1; height: 1
        visible: false
    }
    ShaderEffectSource {
        id: dummySrc
        sourceItem: (root.own && root.glass && root.shaderUrl.toString() !== "") ? dummyItem : null
        textureSize: Qt.size(1, 1)
        live: false
        visible: false
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.glass || !shaderLoader.active
        radius: root.cornerR
        color: root.solid ? root.baseColor : root.frosted
    }

    Loader {
        id: shaderLoader
        anchors.fill: parent
        active: root.glass && root.shaderUrl.toString() !== ""
        visible: active

        sourceComponent: ShaderEffect {
            x: -root.pad
            y: -root.pad
            width: Math.max(1, root.width) + 2 * root.pad
            height: Math.max(1, root.height) + 2 * root.pad
            fragmentShader: root.shaderUrl
            onStatusChanged: if (status === ShaderEffect.Error) root.failed()

            property variant src: root.own ? dummySrc : root.src
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d glassSize: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
            property vector2d srcSize: Qt.vector2d(1, 1)
            property vector2d srcOffset: Qt.vector2d(0, 0)
            property vector4d backdropRect: {
                if (root.own || root.srcSize.width <= 1 || root.srcSize.height <= 1)
                    return Qt.vector4d(0, 0, 1, 1);
                return Qt.vector4d(
                    root.origin.x / root.srcSize.width,
                    root.origin.y / root.srcSize.height,
                    root.width / root.srcSize.width,
                    root.height / root.srcSize.height
                );
            }
            property vector4d radii: Qt.vector4d(0, 0, 0, 0)
            property real pad: root.pad
            property real radius: Math.min(root.cornerR, Math.min(root.width, root.height) * 0.5)
            property real dpr: root.effectiveDpr
            property real noBackdrop: root.own ? 1.0 : 0.0

            property real dark: root.dark ? 1.0 : 0.0
            property real styleMode: root.resolvedStyleMode
            property real circularCorners: 0.0
            property real flatMode: root.flat ? 1.0 : 0.0
            property real strength: root.flat ? 0.0 : Math.max(0.0, Math.min(1.0, root.liquid * root.strengthMul))
            property real hasStrength: 1.0
            property real dispersion: root.flat ? 0.0 : Math.max(0.0, Math.min(0.5, root.dispersion)) * root.strengthMul
            property real blurPx: !root.blurOn ? 0.0 : (root.flat ? root.flatBlurPx : root.blurPx)
            property real tintMix: Math.max(0.0, Math.min(1.0, root.tint * root.tintMul))
            property real saturation: root.resolvedSaturation
            property real rim: Math.max(0.0, Math.min(2.0, root.rim))
            property real grain: Math.max(0.0, Math.min(0.1, root.grain * 0.2))
            property real shadowAmt: root.shadowAmt
            property real shadowSpread: 0.0
            property real shadowOffsetY: 0.0
            property real bodyOpacity: root.resolvedBodyOpacity
            property real debug: 0.0
            property real backdropFlipY: 0.0

            property color tintColor: root.own ? root.baseColor : Qt.rgba(0, 0, 0, 0)
            property vector2d lightDir: root.own ? Qt.vector2d(-0.70710678, -0.70710678) : Qt.vector2d(0.0, -1.0)
            property vector2d pointerPos: Qt.vector2d(0, 0)
            property real pointerActive: 0.0
            property real hoverFactor: 0.0
            property real pressFactor: 0.0

            property real neighborCount: 0.0
            property real bleedStrength: 0.0
            property vector4d neighborGeom0: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborGeom1: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborGeom2: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborGeom3: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborGeom4: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborGeom5: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor0: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor1: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor2: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor3: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor4: Qt.vector4d(0, 0, 0, 0)
            property vector4d neighborColor5: Qt.vector4d(0, 0, 0, 0)
        }
    }
}
