// QML Liquid Glass surface (Regular, Clear, Control, Tinted, Subtle, None).
// Pure QtQuick with no desktop/runtime imports so Lock, Greeter, Desktop, and
// Settings can share one implementation.
import QtQuick
import QtQuick.Window

Item {
    id: root

    // Style preset: "regular" | "clear" | "control" | "tinted" | "subtle" | "none"
    property string style: "regular"
    property bool dark: true
    property bool flat: false
    property bool continuousCorners: true

    // Geometry: uniform cornerRadius or explicit per-corner radii (TL, TR, BR, BL in dp).
    property real cornerRadius: 16
    property vector4d radii: Qt.vector4d(0, 0, 0, 0)

    // Live backdrop texture (ShaderEffectSource / layer-enabled Item) and its coordinate frame.
    // Leave backdrop null (or set hasBackdrop: false) for self-lit studio meniscus controls.
    property var backdrop: null
    property Item frame: null
    property bool hasBackdrop: backdrop !== null && backdrop !== undefined
    property vector4d customBackdropRect: Qt.vector4d(0, 0, 0, 0)
    property bool backdropFlipY: false
    property url shaderUrl: Qt.resolvedUrl("liquidglass.frag.qsb")

    // Optical overrides (-1 = use preset value for `style` + `dark`).
    property real strength: -1
    property real rim: -1
    property real dispersion: -1
    property real blurRadius: -1
    property real tintMix: -1
    property real saturation: -1
    property real grain: -1
    property real bodyOpacity: -1
    property color tintColor: Qt.rgba(0, 0, 0, 0)
    property bool hasTintColor: tintColor.a > 0.0001 || tintColor.r > 0.0001 || tintColor.g > 0.0001 || tintColor.b > 0.0001

    // Interactive lighting, state, and exterior supercircle drop shadow.
    property bool interactiveLight: false
    property bool pointerActive: false
    property point pointerPos: Qt.point(0, 0)
    property real hoverFactor: 0
    property real pressFactor: 0
    property real shadowAlpha: 0
    property real shadowSpread: 0
    property real shadowOffsetY: 0
    property real bleedStrength: 0

    // Optional explicit neighbor-coupling group (auto-discovered from ancestor chain if null).
    property var group: null

    readonly property bool glassEnabled: style !== "none"
    readonly property bool failed: fx.status === ShaderEffect.Error
    readonly property real effectiveDpr: (root.Window.window && root.Window.window.devicePixelRatio > 0)
        ? root.Window.window.devicePixelRatio
        : 1.0

    readonly property var _preset: {
        var st = String(root.style || "regular").toLowerCase();
        var d = root.dark;
        if (st === "none") {
            return { mode: 0, strength: 0.0, rim: 0.0, dispersion: 0.0, blurRadius: 0.0, tint: 0.0, saturation: 1.0, grain: 0.0, bodyOpacity: 0.0 };
        }
        if (st === "clear") {
            return { mode: 1, strength: 1.0, rim: 0.58, dispersion: 0.065, blurRadius: 8.0, tint: 0.07, saturation: 1.22, grain: 0.003, bodyOpacity: 0.24 };
        }
        if (st === "control") {
            return { mode: 2, strength: 1.0, rim: 0.68, dispersion: 0.0, blurRadius: 6.5, tint: 0.08, saturation: 1.28, grain: 0.002, bodyOpacity: 0.36 };
        }
        if (st === "tinted") {
            return { mode: 3, strength: 1.0, rim: d ? 0.38 : 0.44, dispersion: 0.04, blurRadius: 12.5, tint: d ? 0.68 : 0.62, saturation: 1.24, grain: 0.0, bodyOpacity: 1.0 };
        }
        if (st === "subtle") {
            return { mode: 3, strength: 0.90, rim: d ? 0.36 : 0.44, dispersion: 0.035, blurRadius: 14.0, tint: d ? 0.30 : 0.24, saturation: 1.18, grain: 0.0, bodyOpacity: d ? 0.54 : 0.68 };
        }
        return { mode: 0, strength: 1.0, rim: d ? 0.54 : 0.62, dispersion: 0.055, blurRadius: 24.0, tint: d ? 0.46 : 0.40, saturation: d ? 1.18 : 1.24, grain: 0.004, bodyOpacity: d ? 0.82 : 0.86 };
    }

    readonly property real resolvedStrength: root.flat ? 0.0 : (root.strength >= 0 ? root.strength : _preset.strength)
    readonly property real resolvedRim: root.rim >= 0 ? root.rim : _preset.rim
    readonly property real resolvedDispersion: root.dispersion >= 0 ? root.dispersion : _preset.dispersion
    readonly property real resolvedBlurRadius: root.blurRadius >= 0 ? root.blurRadius : _preset.blurRadius
    readonly property real resolvedTintMix: root.tintMix >= 0 ? root.tintMix : _preset.tint
    readonly property real resolvedSaturation: root.saturation >= 0 ? root.saturation : _preset.saturation
    readonly property real resolvedGrain: root.grain >= 0 ? root.grain : _preset.grain
    readonly property real resolvedBodyOpacity: root.bodyOpacity >= 0 ? root.bodyOpacity : _preset.bodyOpacity
    readonly property color resolvedTintColor: root.hasTintColor
        ? root.tintColor
        : (root.hasBackdrop
            ? (root.dark ? Qt.rgba(23 / 255, 23 / 255, 26 / 255, 1) : Qt.rgba(247 / 255, 247 / 255, 249 / 255, 1))
            : (root.dark ? Qt.rgba(0.18, 0.18, 0.20, 1) : Qt.rgba(0.95, 0.95, 0.97, 1)))

    // Padding reserves room for exterior shadow and 1 dp anti-aliased edge coverage.
    readonly property real pad: root.shadowAlpha > 0.001 && !root.flat
        ? Math.max(12, Math.ceil((root.shadowSpread > 0 ? root.shadowSpread * 2.4 : 20) + Math.abs(root.shadowOffsetY)))
        : 2

    // ── Geometry & Ancestor Transform Tracking ──
    property int _geoRev: 0
    property var _watched: []
    property bool _destroyed: false
    property var _resolvedGroup: null

    function _bumpGeo() {
        if (!_destroyed) {
            _geoRev++;
            if (_resolvedGroup) _resolvedGroup.notifyChanged();
        }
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

    function _refreshGroup() {
        var next = root.group;
        if (!next) {
            for (var anc = root.parent; anc; anc = anc.parent) {
                // qmllint disable missing-property
                if (anc.isLiquidGlassGroup === true) {
                // qmllint enable missing-property
                    next = anc;
                    break;
                }
            }
        }
        if (next === _resolvedGroup)
            return;
        if (_resolvedGroup) _resolvedGroup.unregisterMember(root);
        _resolvedGroup = next;
        if (_resolvedGroup) _resolvedGroup.registerMember(root);
    }

    function _rebuildWatches() {
        _clearWatches();
        if (_destroyed) return;
        _refreshGroup();
        var stopAt = root.frame;
        if (!stopAt) { _bumpGeo(); return; }
        var cur = root;
        for (var depth = 0; cur && cur !== stopAt && depth < 16; depth++, cur = cur.parent) {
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
    onGroupChanged: _refreshGroup()
    onXChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onYChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onWidthChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onHeightChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onVisibleChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onTintColorChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onHoverFactorChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    onPressFactorChanged: if (_resolvedGroup) _resolvedGroup.notifyChanged()
    Component.onCompleted: _rebuildWatches()
    Component.onDestruction: {
        _destroyed = true;
        if (_resolvedGroup) _resolvedGroup.unregisterMember(root);
        _resolvedGroup = null;
        _clearWatches();
    }

    // Normalized backdrop UV rect inside `frame`.
    readonly property vector4d resolvedBackdropRect: {
        if (root.customBackdropRect.z > 0.0001 && root.customBackdropRect.w > 0.0001)
            return root.customBackdropRect;
        void root._geoRev;
        void root.x; void root.y; void root.width; void root.height; void root.scale;
        if (!root.frame || root.frame.width <= 1 || root.frame.height <= 1)
            return Qt.vector4d(0, 0, 1, 1);
        var bw = root.frame.width;
        var bh = root.frame.height;
        var tl = root.mapToItem(root.frame, 0, 0);
        var br = root.mapToItem(root.frame, root.width, root.height);
        return Qt.vector4d(tl.x / bw, tl.y / bh, (br.x - tl.x) / bw, (br.y - tl.y) / bh);
    }

    // Key light direction (biased toward pointer when interactiveLight is enabled).
    readonly property vector2d resolvedLightDir: {
        var ambX = root.hasBackdrop ? 0.0 : -0.7071067811865476;
        var ambY = root.hasBackdrop ? -1.0 : -0.7071067811865476;
        var active = root.interactiveLight && root.pointerActive;
        if (!active || root.width <= 0 || root.height <= 0)
            return Qt.vector2d(ambX, ambY);
        var dx = root.pointerPos.x - root.width * 0.5;
        var dy = root.pointerPos.y - root.height * 0.5;
        var dist = Math.hypot(dx, dy);
        if (dist < 0.001)
            return Qt.vector2d(ambX, ambY);
        var reach = Math.max(Math.max(root.width, root.height) * 1.25, 260.0);
        var weight = 0.24 * Math.exp(-dist / reach);
        var bx = ambX + (dx / dist - ambX) * weight;
        var by = Math.min(-0.25, ambY + (dy / dist - ambY) * weight);
        var len = Math.hypot(bx, by);
        return len > 0.0001 ? Qt.vector2d(bx / len, by / len) : Qt.vector2d(ambX, ambY);
    }

    readonly property var _neighbors: {
        var g = root._resolvedGroup;
        if (!g) {
            var z = Qt.vector4d(0, 0, 0, 0);
            return { count: 0, geom: [z, z, z, z, z, z], color: [z, z, z, z, z, z] };
        }
        void g.revision;
        void root._geoRev;
        return g.collectNeighbors(root);
    }

    // Dummy 1x1 transparent texture for self-lit mode (hasBackdrop == false) so binding 1 is always valid.
    Item {
        id: dummyItem
        width: 1; height: 1
        visible: false
    }
    ShaderEffectSource {
        id: dummySrc
        sourceItem: !root.hasBackdrop ? dummyItem : null
        textureSize: Qt.size(1, 1)
        live: false
        visible: false
    }

    // Fallback when shader fails to compile.
    Rectangle {
        visible: root.glassEnabled && root.failed
        anchors.fill: parent
        radius: root.cornerRadius
        color: Qt.rgba(root.resolvedTintColor.r, root.resolvedTintColor.g, root.resolvedTintColor.b, Math.max(0.45, root.resolvedBodyOpacity * 0.65))
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, root.dark ? 0.18 : 0.36)
    }

    ShaderEffect {
        id: fx
        visible: root.glassEnabled && root.width > 0.5 && root.height > 0.5 && (!root.hasBackdrop || root.backdrop !== null)
        x: -root.pad
        y: -root.pad
        width: Math.max(1, root.width) + 2 * root.pad
        height: Math.max(1, root.height) + 2 * root.pad
        fragmentShader: root.shaderUrl
        onStatusChanged: if (status === ShaderEffect.Error) console.warn("[LiquidGlass] shader error:", log)

        property variant src: root.hasBackdrop ? root.backdrop : dummySrc
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d glassSize: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
        property vector2d srcSize: Qt.vector2d(root.frame ? root.frame.width : 1, root.frame ? root.frame.height : 1)
        property vector2d srcOffset: Qt.vector2d(0, 0)
        property vector4d backdropRect: root.resolvedBackdropRect
        property vector4d radii: root.radii
        property real pad: root.pad
        property real radius: Math.min(root.cornerRadius, Math.min(root.width, root.height) * 0.5)
        property real dpr: root.effectiveDpr
        property real noBackdrop: root.hasBackdrop ? 0.0 : 1.0

        property real dark: root.dark ? 1.0 : 0.0
        property real styleMode: root._preset.mode
        property real circularCorners: root.continuousCorners ? 0.0 : 1.0
        property real flatMode: root.flat ? 1.0 : 0.0
        property real strength: root.resolvedStrength
        property real hasStrength: 1.0
        property real dispersion: root.resolvedDispersion
        property real blurPx: root.resolvedBlurRadius
        property real tintMix: root.resolvedTintMix
        property real saturation: root.resolvedSaturation
        property real rim: root.resolvedRim
        property real grain: root.resolvedGrain
        property real shadowAmt: root.shadowAlpha
        property real shadowSpread: root.shadowSpread
        property real shadowOffsetY: root.shadowOffsetY
        property real bodyOpacity: root.resolvedBodyOpacity
        property real debug: 0.0
        property real backdropFlipY: root.backdropFlipY ? 1.0 : 0.0

        property color tintColor: root.resolvedTintColor
        property vector2d lightDir: root.resolvedLightDir
        property vector2d pointerPos: Qt.vector2d(root.pointerPos.x, root.pointerPos.y)
        property real pointerActive: (root.interactiveLight && root.pointerActive) ? 1.0 : 0.0
        property real hoverFactor: root.hoverFactor
        property real pressFactor: root.pressFactor

        property real neighborCount: root._neighbors.count
        property real bleedStrength: root.bleedStrength
        property vector4d neighborGeom0: root._neighbors.geom[0]
        property vector4d neighborGeom1: root._neighbors.geom[1]
        property vector4d neighborGeom2: root._neighbors.geom[2]
        property vector4d neighborGeom3: root._neighbors.geom[3]
        property vector4d neighborGeom4: root._neighbors.geom[4]
        property vector4d neighborGeom5: root._neighbors.geom[5]
        property vector4d neighborColor0: root._neighbors.color[0]
        property vector4d neighborColor1: root._neighbors.color[1]
        property vector4d neighborColor2: root._neighbors.color[2]
        property vector4d neighborColor3: root._neighbors.color[3]
        property vector4d neighborColor4: root._neighbors.color[4]
        property vector4d neighborColor5: root._neighbors.color[5]
    }
}
