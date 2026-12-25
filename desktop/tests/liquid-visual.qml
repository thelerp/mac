// Offscreen render of the shell's Liquid Glass shader for parity with the fork's
// Liquid material. Driven by `lerp-dev ui-visual --qml
// tests/liquid-visual.qml --shader liquidglass.frag --backdrop ...`.
//
// The compositor-side Liquid Glass tests live in hyprlerp
// (tests/render/LiquidMaskSDF.cpp, BlurDamage.cpp, ShaderCompile.cpp and
// hyprtester's liquidLayerRuleAndMaskCache). The pane is the 384x384
// square inset by 64 px; the shader's padding is 64 px and the item is 512x512.
import QtQuick

Item {
    id: root
    width: 512
    height: 512

    readonly property var args: Qt.application.arguments

    function argValue(name) {
        for (var i = 0; i + 1 < args.length; ++i) {
            if (args[i] === name)
                return args[i + 1];
        }
        return "";
    }

    readonly property string shaderPath: argValue("--shader")
    readonly property string backdropPath: argValue("--backdrop")
    readonly property string outPath: argValue("--out") !== "" ? argValue("--out") : "/tmp/lerp-liquid-visual.png"

    Image {
        id: backdrop
        anchors.fill: parent
        source: root.backdropPath
        fillMode: Image.Stretch
        visible: false
    }

    ShaderEffectSource {
        id: source
        sourceItem: backdrop
        hideSource: true
        live: false
        mipmap: false
        recursive: false
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: root.shaderPath
        property variant src: source
        property vector2d itemSize: Qt.vector2d(512, 512)
        property vector2d glassSize: Qt.vector2d(384, 384)
        property vector2d srcSize: Qt.vector2d(512, 512)
        property vector2d srcOffset: Qt.vector2d(0, 0)
        property real pad: 64
        property real radius: 48
        property real dispersion: 0.06
        property real blurPx: 0
        property real tintMix: 0.35
        property real saturation: 1.25
        property real dark: 1
        property real debug: 0
        property real rim: 0.45
        property real grain: 0
        property real shadowAmt: 0
        property real flatMode: 0
    }

    Timer {
        interval: 600
        running: true
        repeat: false
        onTriggered: root.grabToImage(function(result) {
            if (!result.saveToFile(root.outPath)) {
                console.error("liquid-visual: could not save " + root.outPath);
                Qt.exit(1);
                return;
            }
            Qt.quit();
        }, Qt.size(root.width, root.height))
    }
}
