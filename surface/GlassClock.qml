pragma ComponentBehavior: Bound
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

    // Track geometry and ancestor/transform shifts up to `frame` since mapToItem() is not reactive.
    property int _geoRev: 0
    property var _watched: []
    property bool _destroyed: false

    function _bumpGeo() {
        if (!_destroyed) _geoRev++;
    }

    function _clearWatches() {
        for (var i = 0; i < _watched.length; i++) {
            try { _watched[i].sig.disconnect(_watched[i].fn); } catch (e) {}
        }
        _watched = [];
    }

    function _watchSignal(obj, name, fn) {
        if (!obj || !obj[name] || typeof obj[name].connect !== "function")
            return;
        obj[name].connect(fn);
        _watched.push({ sig: obj[name], fn: fn });
    }

    function _watchProps(obj, names, fn) {
        for (var i = 0; i < names.length; i++)
            _watchSignal(obj, names[i], fn);
    }

    function _rebuildWatches() {
        _clearWatches();
        if (_destroyed) return;
        if (!frame) { _bumpGeo(); return; }
        var cur = root;
        for (var depth = 0; cur && cur !== frame && depth < 16; depth++, cur = cur.parent) {
            if (cur !== root) {
                _watchProps(cur, ["xChanged", "yChanged", "widthChanged", "heightChanged", "scaleChanged"], _bumpGeo);
                _watchSignal(cur, "parentChanged", _rebuildWatches);
            }
            _watchSignal(cur, "rotationChanged", _bumpGeo);
            var ts = cur.transform;
            if (ts && ts.length !== undefined) {
                for (var t = 0; t < ts.length; t++)
                    _watchProps(ts[t], ["xChanged", "yChanged", "xScaleChanged", "yScaleChanged", "originChanged"], _bumpGeo);
            }
        }
        _bumpGeo();
    }

    onFrameChanged: _rebuildWatches()
    onParentChanged: _rebuildWatches()
    Component.onCompleted: _rebuildWatches()
    Component.onDestruction: {
        _destroyed = true;
        _clearWatches();
    }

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
        }

        ShaderEffectSource {
            id: timeMask
            sourceItem: timeMaskFx
            hideSource: true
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
        }

        ShaderEffectSource {
            id: timeHeight
            sourceItem: timeHeightFx
            hideSource: true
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
                void root._geoRev;
                void root.clockPx;
                void root.x;
                void root.y;
                void root.width;
                void root.height;
                void root.scale;
                void timeItem.x;
                void timeItem.y;
                void timeTxt.x;
                void timeTxt.y;
                void timeTxt.width;
                void timeTxt.height;
                void timeGlass.x;
                void timeGlass.y;
                if (root.frame) {
                    void root.frame.width;
                    void root.frame.height;
                }
                return root.frame ? timeGlass.mapToItem(root.frame, 0, 0) : Qt.point(0, 0);
            }
            readonly property point fs: {
                void root._geoRev;
                void root.clockPx;
                void root.x;
                void root.y;
                void root.width;
                void root.height;
                void root.scale;
                void timeItem.x;
                void timeItem.y;
                void timeGlass.x;
                void timeGlass.y;
                if (!root.frame) return Qt.point(1, 1);
                void root.frame.width;
                void root.frame.height;
                var o = timeGlass.mapToItem(root.frame, 0, 0);
                var ex = timeGlass.mapToItem(root.frame, 1, 0);
                var ey = timeGlass.mapToItem(root.frame, 0, 1);
                return Qt.point(Math.abs(ex.x - o.x) > 0.0001 ? ex.x - o.x : 1,
                                Math.abs(ey.y - o.y) > 0.0001 ? ey.y - o.y : 1);
            }
            property variant src: root.glassSrc
            property variant mask: timeMask
            property variant hmap: timeHeight
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d srcSize: Qt.vector2d(
                Math.max(1, root.frame ? root.frame.width / fs.x : 1),
                Math.max(1, root.frame ? root.frame.height / fs.y : 1))
            property vector2d srcOffset: Qt.vector2d(fp.x / fs.x, fp.y / fs.y)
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
