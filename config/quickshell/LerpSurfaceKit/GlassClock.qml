import QtQuick
import QtQuick.Effects

Item {
    id: root

    property string dateText: ""
    property string timeText: ""
    property string bannerText: ""
    property string dateFontFamily: "Open Runde"
    property string timeFontFamily: "Open Runde"
    property string bannerFontFamily: "Open Runde"
    property real datePixelSize: 23
    property real clockPx: 138
    property real bannerPixelSize: 12.5
    property real timeWeight: 0
    property real timeLetterSpacing: -1.5 * u
    property real timeTopMargin: -14 * u
    property real u: 1.0
    property var glassSrc: null
    property Item frame: null
    property bool glassMode: true
    property real glassIntensity: 0.6
    property color tint: "#ffffff"
    property real lightX: -0.6
    property real lightY: -0.8
    property real heightBlurFactor: 0.04
    property int morphDuration: 560
    property real dateShadowOpacity: 0.25
    property real glassShadowOpacity: 0.22
    property real shadowOffsetY: 8 * u
    property bool animateMaterial: true
    property real maskPadFactor: 0.5

    readonly property real dateImplicitHeight: dateTxt.implicitHeight

    width: Math.max(dateTxt.implicitWidth, timeItem.width, bannerTxt.visible ? bannerTxt.implicitWidth : 0)
    height: dateTxt.implicitHeight + root.timeTopMargin + timeItem.height
        + (bannerTxt.visible ? bannerTxt.implicitHeight + 6 * root.u : 0)

    MorphText {
        id: dateTxt
        horizontalAlignment: Text.AlignHCenter
        renderType: Text.NativeRendering
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.dateText
        color: Qt.rgba(1, 1, 1, 0.92)
        font.family: root.dateFontFamily
        font.pixelSize: root.datePixelSize
        font.weight: Font.DemiBold
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowBlur: 0.6
            shadowOpacity: root.dateShadowOpacity
            shadowVerticalOffset: 1
        }
    }

    Item {
        id: timeItem
        anchors.top: dateTxt.bottom
        anchors.topMargin: root.timeTopMargin
        anchors.horizontalCenter: parent.horizontalCenter
        width: timeTxt.implicitWidth + 40 * root.u
        height: timeTxt.implicitHeight
        readonly property real mp: Math.max(48 * root.u, root.clockPx * root.maskPadFactor)

        MorphText {
            id: timeTxt
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            duration: root.morphDuration
            useBlur: false
            animateWidth: false
            stretch: false
            scaleIn: 1.03
            scaleOut: 0.97
            text: root.timeText
            color: "white"
            font.family: root.timeFontFamily
            font.pixelSize: root.clockPx
            font.weight: Font.Bold
            font.variableAxes: root.timeWeight > 0 ? ({ "wght": root.timeWeight }) : ({})
            font.letterSpacing: root.timeLetterSpacing
            renderType: Text.QtRendering
            visible: false
        }

        ShaderEffectSource {
            id: timeMaskRaw
            sourceItem: timeTxt
            hideSource: true
            visible: false
            smooth: true
            sourceRect: Qt.rect(-timeItem.mp, -timeItem.mp, timeTxt.width + 2 * timeItem.mp, timeTxt.height + 2 * timeItem.mp)
        }

        MultiEffect {
            id: timeMaskFx
            width: timeMaskRaw.sourceRect.width
            height: timeMaskRaw.sourceRect.height
            source: timeMaskRaw
            blurEnabled: true
            blurMax: 48
            blur: timeTxt.morphBlur
            autoPaddingEnabled: false
            visible: false
        }

        ShaderEffectSource {
            id: timeMask
            sourceItem: timeMaskFx
            visible: false
            smooth: true
        }

        MultiEffect {
            id: timeHeightFx
            width: timeMaskFx.width
            height: timeMaskFx.height
            source: timeMask
            blurEnabled: true
            blurMax: 16
            blur: Math.max(0.12, Math.min(0.6, root.clockPx * root.heightBlurFactor / 16))
            autoPaddingEnabled: false
            visible: false
        }

        ShaderEffectSource {
            id: timeHeight
            sourceItem: timeHeightFx
            visible: false
            smooth: true
        }

        MultiEffect {
            x: timeTxt.x - timeItem.mp
            y: timeTxt.y - timeItem.mp + root.shadowOffsetY
            width: timeMaskFx.width
            height: timeMaskFx.height
            source: timeMask
            blurEnabled: true
            blurMax: 64
            blur: 1.0
            colorization: 1.0
            colorizationColor: "black"
            brightness: -1.0
            opacity: root.glassMode ? root.glassShadowOpacity : 0.12
            Behavior on opacity { enabled: root.animateMaterial; NumberAnimation { duration: 500 } }
        }

        ShaderEffect {
            id: timeGlass
            x: timeTxt.x - timeItem.mp
            y: timeTxt.y - timeItem.mp
            width: timeMaskFx.width
            height: timeMaskFx.height
            fragmentShader: Qt.resolvedUrl("glasstext.frag.qsb")
            readonly property point fp: {
                root.clockPx;
                root.x;
                root.y;
                timeItem.x;
                timeTxt.x;
                timeTxt.width;
                return root.frame ? timeGlass.mapToItem(root.frame, 0, 0) : Qt.point(0, 0);
            }
            property variant src: root.glassSrc
            property variant mask: timeMask
            property variant hmap: timeHeight
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d srcSize: Qt.vector2d(root.frame ? root.frame.width : 1, root.frame ? root.frame.height : 1)
            property vector2d srcOffset: Qt.vector2d(fp.x, fp.y)
            property real mode: root.glassMode ? 1 : 0
            property real intensity: root.glassMode ? root.glassIntensity : 0.55 + 0.4 * root.glassIntensity
            property real refract: (6 + 4 * (1 - root.glassIntensity)) * root.u
            property real bevel: 4.5
            property color tint: root.tint
            property vector2d lightDir: Qt.vector2d(root.lightX, root.lightY)
            Behavior on mode { enabled: root.animateMaterial; NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            Behavior on intensity { enabled: root.animateMaterial; NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            Behavior on tint { enabled: root.animateMaterial; ColorAnimation { duration: 500 } }
            onStatusChanged: if (status === ShaderEffect.Error) console.log("[surface] clock shader:", log)
        }

        Text {
            visible: timeGlass.status === ShaderEffect.Error
            anchors.fill: timeTxt
            text: timeTxt.text
            font: timeTxt.font
            horizontalAlignment: Text.AlignHCenter
            color: Qt.rgba(1, 1, 1, 0.88)
        }
    }

    Text {
        id: bannerTxt
        visible: root.bannerText !== ""
        anchors.top: timeItem.bottom
        anchors.topMargin: 6 * root.u
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, 480 * root.u)
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        text: root.bannerText
        color: Qt.rgba(1, 1, 1, 0.86)
        font.family: root.bannerFontFamily
        font.pixelSize: root.bannerPixelSize
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowBlur: 0.45
            shadowOpacity: 0.35
            shadowVerticalOffset: 1
        }
    }
}
