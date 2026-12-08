// Liquid Glass slab refracting the shared pre-blurred backdrop.
import QtQuick

Item {
    id: gg
    property var src: null
    property Item frame: null
    property url shaderUrl: Qt.resolvedUrl("liquidglass.frag.qsb")
    property real cornerR: 22
    property real thickness: 24
    property real strength: 1.0
    property real tint: 0.32
    property real rim: 0.5
    property real splay: 0.55
    property real shadowAmt: 0.5
    property bool dark: true
    property real uiScale: 1.0
    readonly property real pad: Math.max(4, Math.round(10 * uiScale))
    readonly property bool failed: fx.status === ShaderEffect.Error

    // Track geometry/transforms up to `frame` since mapToItem() is not reactive.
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
        var cur = gg;
        for (var depth = 0; cur && cur !== frame && depth < 16; depth++, cur = cur.parent) {
            if (cur !== gg) {
                _watchProps(cur, ["xChanged", "yChanged", "widthChanged", "heightChanged", "scaleChanged"], _bumpGeo);
                _watchSignal(cur, "parentChanged", _rebuildWatches);
            }
            _watchSignal(cur, "rotationChanged", _bumpGeo);
            var ts = cur.transform;
            if (ts && ts.length !== undefined) {
                for (var t = 0; t < ts.length; t++)
                    _watchProps(ts[t], ["xChanged", "yChanged", "xScaleChanged", "yScaleChanged"], _bumpGeo);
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

    // Maps the slab into `frame`, including Translate/Scale transforms on animated ancestors.
    readonly property point fp: {
        gg._geoRev;
        gg.x;
        gg.y;
        gg.width;
        gg.height;
        gg.scale;
        if (frame) {
            frame.width;
            frame.height;
        }
        return frame ? gg.mapToItem(frame, 0, 0) : Qt.point(0, 0);
    }
    readonly property point fs: {
        gg._geoRev;
        gg.x;
        gg.y;
        gg.width;
        gg.height;
        gg.scale;
        if (!frame) return Qt.point(1, 1);
        frame.width;
        frame.height;
        var o = gg.mapToItem(frame, 0, 0);
        var ex = gg.mapToItem(frame, 1, 0);
        var ey = gg.mapToItem(frame, 0, 1);
        return Qt.point(Math.abs(ex.x - o.x) > 0.0001 ? ex.x - o.x : 1,
                        Math.abs(ey.y - o.y) > 0.0001 ? ey.y - o.y : 1);
    }

    Rectangle {
        visible: gg.failed || !gg.src
        anchors.fill: parent
        radius: gg.cornerR
        color: Qt.rgba(0.12, 0.12, 0.14, 0.45)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.18)
    }

    ShaderEffect {
        id: fx
        visible: gg.src !== null && gg.frame !== null
        x: -gg.pad
        y: -gg.pad
        width: gg.width + 2 * gg.pad
        height: gg.height + 2 * gg.pad
        fragmentShader: gg.shaderUrl
        onStatusChanged: if (status === ShaderEffect.Error) console.log("[surface] glass shader:", log)
        property variant src: gg.src
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d glassSize: Qt.vector2d(gg.width, gg.height)
        property vector2d srcSize: Qt.vector2d(gg.frame ? gg.frame.width / gg.fs.x : 1,
                                              gg.frame ? gg.frame.height / gg.fs.y : 1)
        property vector2d srcOffset: Qt.vector2d(gg.fp.x / gg.fs.x - gg.pad, gg.fp.y / gg.fs.y - gg.pad)
        property real pad: gg.pad
        property real radius: gg.cornerR
        property real bezel: Math.min(Math.min(gg.width, gg.height) * 0.42, 36 * gg.uiScale)
        property real thickness: gg.thickness * gg.uiScale * gg.strength * 1.6
        property real dispersion: 0.09 * gg.strength
        property real magnify: 0.05 * gg.strength * 1.6
        property real rim: gg.rim
        property real grain: 0.006
        property real blurPx: 1.5 * gg.uiScale
        property real tintMix: gg.tint * 0.55
        property real saturation: 1.25
        property real dark: gg.dark ? 1 : 0
        property real shadowAmt: gg.shadowAmt
        property real splay: gg.splay
    }
}
