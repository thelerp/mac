pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Effects

Item {
    id: lgp
    property url source: ""
    property real tintValue: 0.42
    property real blurValue: 7
    property real liquidValue: 1.05
    property real rimValue: 0.48
    property real grainValue: 0.015
    property bool blurOn: true
    property bool flatMode: false
    property color tintColor: Theme.dark ? Theme.colors.card : Theme.colors.knob
    property string searchLabel: "Search"
    implicitWidth: 256
    implicitHeight: 150
    width: implicitWidth
    height: implicitHeight
    Accessible.role: Accessible.Graphic
    Accessible.name: "Liquid Glass preview"

    readonly property real radius: 16
    readonly property real dpr: lgp.Window.window ? lgp.Window.window.devicePixelRatio : 1
    readonly property real pxScale: Math.max(3, Math.ceil(lgp.dpr * 2))
    readonly property size texSize: Qt.size(Math.ceil(lgp.width * lgp.pxScale), Math.ceil(lgp.height * lgp.pxScale))
    readonly property bool useShader: lgp.blurOn && Theme.glassShaderUrl.toString() !== ""
    readonly property real previewBlurPx: lgp.blurOn ? Math.min(100, Math.max(0, 1.4 * lgp.blurValue)) : 0
    readonly property real previewBlurAmt: lgp.blurOn ? Math.min(1, lgp.previewBlurPx / 64) : 0
    readonly property color fallbackFill: {
        var base = lgp.tintColor;
        var a = lgp.blurOn ? (0.16 + lgp.tintValue * 0.64) : 0.80;
        return Qt.rgba(base.r, base.g, base.b, a);
    }
    readonly property color pillInk: Theme.dark ? Theme.glassPreview.inkDark : Theme.glassPreview.inkLight
    readonly property color pillInkMuted: Theme.dark ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)

    component GlassPill: Item {
        id: pill
        default property alias content: body.data
        height: 36
        GlassSlab {
            anchors.fill: parent
            src: glassBackdrop
            srcSize: Qt.size(lgp.width, lgp.height)
            origin: Qt.point(pillRow.x + pill.x, pillRow.y + pill.y)
            glass: lgp.useShader
            flat: lgp.flatMode
            blurOn: lgp.blurOn
            flatBlurPx: 0
            blurPx: 0
            shaderUrl: Theme.glassShaderUrl
            dark: Theme.dark
            baseColor: lgp.fallbackFill
            cornerR: height / 2
            strengthMul: 1.0
            liquid: lgp.liquidValue
            rim: lgp.rimValue
            grain: lgp.grainValue
            tint: lgp.tintValue
            tintMul: 1.55
            shadowAmt: 0.42
        }
        CornerBorder {
            anchors.fill: parent
            cornerR: height / 2
            dark: Theme.dark
            tint: Theme.glassBorder
            amount: Math.max(0.25, lgp.rimValue)
            lineW: 1.0
        }
        Item { id: body; anchors.fill: parent }
    }

    Item {
        id: photoHost
        anchors.fill: parent
        visible: false
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.glassPreview.skyTop }
                GradientStop { position: 1.0; color: Theme.glassPreview.skyBot }
            }
        }
        Image {
            anchors.fill: parent
            source: lgp.source
            sourceSize: lgp.texSize
            fillMode: Image.PreserveAspectCrop
            mipmap: true
            smooth: true
        }
    }
    Rectangle {
        id: cardMaskShape
        anchors.fill: parent
        radius: lgp.radius
        color: Theme.colors.knob
        visible: false
    }
    ShaderEffectSource {
        id: rawPhotoTex
        sourceItem: photoHost
        width: lgp.width; height: lgp.height
        textureSize: lgp.texSize
        hideSource: true
        live: true
        mipmap: true
        smooth: true
        visible: false
    }
    ShaderEffectSource {
        id: cardMaskTex
        sourceItem: cardMaskShape
        width: lgp.width; height: lgp.height
        textureSize: lgp.texSize
        hideSource: true
        live: true
        smooth: true
        visible: false
    }

    MultiEffect {
        id: visiblePhoto
        anchors.fill: parent
        source: rawPhotoTex
        maskEnabled: true
        maskSource: cardMaskTex
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    MultiEffect {
        id: blurredScene
        width: lgp.width
        height: lgp.height
        source: rawPhotoTex
        blurEnabled: lgp.previewBlurAmt > 0.001
        blur: lgp.previewBlurAmt
        blurMax: 64
        autoPaddingEnabled: false
        visible: false
    }
    ShaderEffectSource {
        id: glassBackdrop
        sourceItem: blurredScene
        width: lgp.width
        height: lgp.height
        textureSize: lgp.texSize
        hideSource: false
        live: true
        mipmap: true
        smooth: true
        visible: false
    }

    Row {
        id: pillRow
        x: 8; y: 8
        spacing: 7

        GlassPill {
            width: 72
            Row {
                anchors.centerIn: parent
                spacing: 14
                WGlyph { width: 16; height: 16; kind: "sharebox"; color: lgp.pillInk }
                WGlyph { width: 15; height: 15; kind: "dots"; color: lgp.pillInk }
            }
        }

        GlassPill {
            width: 36
            WGlyph { anchors.centerIn: parent; width: 16; height: 16; kind: "overlap"; color: lgp.pillInk }
        }

        GlassPill {
            width: 118
            Row {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                WGlyph { width: 14; height: 14; kind: "search"; color: lgp.pillInkMuted }
                Text {
                    text: lgp.searchLabel
                    color: lgp.pillInkMuted
                    font.family: Theme.fontForWeight(Font.Normal)
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: lgp.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)
    }
}
