pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property var model: []
    property int current: 0
    property real segWidth: 0
    property real labelPad: 14
    property string fontFamily: Theme.fontFamily
    property real fontSize: 12
    signal picked(int index)
    signal glassFailed()

    property bool dark: true
    property color textColor: dark ? "#FFFFFF" : "#1B1B1F"
    property color trackColor: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
    property color trackBorder: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    property color dividerColor: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
    property color pillColor: dark ? "#636366" : "#FFFFFF"
    property color baseColor: dark ? "#2B2B2D" : "#F5F5F5"
    property bool glass: false
    property url shaderUrl: Theme.glassShaderUrl
    property real glassLiquid: Theme.glassLiquid
    property real glassRim: Theme.glassRim
    property real glassGrain: Theme.glassGrain
    property real glassTint: Theme.glassTint
    property color borderTint: Theme.glassBorder
    property real lensStrength: 0.2
    property bool ownFocusRing: true

    readonly property real inset: 3
    readonly property int _segCount: model && model.length !== undefined ? model.length : 0
    readonly property int _activeIndex: _pending
        ? _pendingIndex
        : (current >= 0 && current < _segCount ? current : -1)

    implicitHeight: 28
    implicitWidth: segRow.width + 2 * inset
    opacity: enabled ? 1 : 0.45

    activeFocusOnTab: true
    Accessible.role: Accessible.Grouping
    Accessible.name: "Options"
    Accessible.focusable: true
    Accessible.focused: activeFocus

    property bool _layoutReady: false
    property bool _suppressAnim: false
    property bool _pending: false
    property int _pendingIndex: 0
    property bool _pressed: false
    property bool _dragging: false
    property real _pillLeft: inset
    property real _pillRight: inset
    property real _targetLeft: inset
    property bool _movingRight: true
    readonly property bool _sliding: leftAnim.running || rightAnim.running
    readonly property real _refractMargin: 16

    Behavior on _pillLeft {
        enabled: root._layoutReady && !root._dragging && !root._suppressAnim
        NumberAnimation {
            id: leftAnim
            duration: Theme.reduceMotion ? 0 : (root._movingRight ? 440 : 300)
            easing.type: Easing.OutBack
        }
    }

    Behavior on _pillRight {
        enabled: root._layoutReady && !root._dragging && !root._suppressAnim
        NumberAnimation {
            id: rightAnim
            duration: Theme.reduceMotion ? 0 : (root._movingRight ? 300 : 440)
            easing.type: Easing.OutBack
        }
    }

    property real _lensT: (_dragging || _pressed || _sliding) ? 1 : 0
    Behavior on _lensT {
        NumberAnimation {
            duration: Theme.reduceMotion ? 0 : 140
            easing.type: Easing.OutCubic
        }
    }

    function _itemLabel(item) {
        if (item === null || item === undefined)
            return "";
        if (typeof item === "string" || typeof item === "number")
            return String(item);
        if (item.label !== undefined)
            return String(item.label);
        if (item.text !== undefined)
            return String(item.text);
        if (item.name !== undefined)
            return String(item.name);
        return String(item);
    }

    function _segmentBounds(idx) {
        if (idx < 0 || idx >= _segCount)
            return {
                x: inset,
                w: 0
            };
        var item = segRow.rep.itemAt(idx);
        if (!item)
            return {
                x: inset,
                w: 0
            };
        return {
            x: inset + item.x,
            w: item.width
        };
    }

    function _syncImmediate(idx) {
        segRow.forceLayout();
        var b = _segmentBounds(idx);
        if (b.w <= 0)
            return false;
        _suppressAnim = true;
        _targetLeft = b.x;
        _pillLeft = b.x;
        _pillRight = b.x + b.w;
        _suppressAnim = false;
        return true;
    }

    function _resyncGeometry() {
        if (_dragging)
            return;
        if (!_layoutReady) {
            if (_syncImmediate(_activeIndex))
                _layoutReady = true;
            return;
        }
        if (!_sliding)
            _syncImmediate(_activeIndex);
    }

    function _animateTo(idx) {
        segRow.forceLayout();
        if (!_layoutReady) {
            if (_syncImmediate(idx))
                _layoutReady = true;
            return;
        }
        var b = _segmentBounds(idx);
        if (b.w <= 0)
            return;
        _movingRight = b.x >= _targetLeft;
        _targetLeft = b.x;
        _pillLeft = b.x;
        _pillRight = b.x + b.w;
    }

    function commit(i) {
        if (_segCount <= 0)
            return;
        var next = Math.max(0, Math.min(_segCount - 1, i));
        if (next === current) {
            _pending = false;
            refuseTimer.stop();
            _animateTo(current);
            return;
        }
        _pending = true;
        _pendingIndex = next;
        refuseTimer.restart();
        _animateTo(next);
        picked(next);
    }

    function select(i) {
        commit(i);
    }

    function step(d) {
        if (_segCount <= 0)
            return;
        var next = Math.max(0, Math.min(_segCount - 1, current + d));
        if (next !== current)
            commit(next);
    }

    onCurrentChanged: {
        _pending = false;
        refuseTimer.stop();
        if (!_dragging)
            _animateTo(current);
    }

    onModelChanged: {
        _layoutReady = false;
        initTimer.restart();
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Left) {
            step(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            step(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            select(0);
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            if (_segCount > 0)
                select(_segCount - 1);
            event.accepted = true;
        }
    }

    Timer {
        id: initTimer
        interval: 0
        running: true
        onTriggered: root._resyncGeometry()
    }

    Timer {
        id: refuseTimer
        interval: 1200
        onTriggered: {
            root._pending = false;
            if (!root._dragging)
                root._animateTo(root.current);
        }
    }

    Rectangle {
        id: trackRect
        anchors.fill: parent
        radius: height / 2
        color: root.trackColor
        border.width: 1
        border.color: root.trackBorder
    }

    Item {
        id: pillWrap
        z: 1
        visible: root._segCount > 0 && root._activeIndex >= 0 && width > 0
        x: Math.min(root._pillLeft, root._pillRight)
        y: root.inset
        width: Math.max(height, Math.abs(root._pillRight - root._pillLeft))
        height: root.height - 2 * root.inset

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: root.pillColor
            opacity: 1 - root._lensT * 0.85
            antialiasing: true
        }
    }

    component SegmentRow: Row {
        id: sRow
        property bool interactive: true
        property alias rep: repObj
        spacing: 0

        Repeater {
            id: repObj
            model: root.model
            onItemAdded: if (sRow.interactive) root._resyncGeometry()
            onCountChanged: if (sRow.interactive) root._resyncGeometry()

            Item {
                id: segItem
                required property int index
                required property var modelData
                readonly property var peer: sRow.interactive ? null : segRow.rep.itemAt(index)

                height: sRow.height
                width: !sRow.interactive ? (peer ? peer.width : 0)
                     : (root.segWidth > 0 ? root.segWidth : Math.max(32, segLabel.implicitWidth + 2 * root.labelPad))
                onXChanged: if (sRow.interactive && index === root._activeIndex) root._resyncGeometry()
                onWidthChanged: if (sRow.interactive && index === root._activeIndex) root._resyncGeometry()

                Accessible.role: sRow.interactive ? Accessible.RadioButton : Accessible.NoRole
                Accessible.ignored: !sRow.interactive
                Accessible.name: sRow.interactive ? root._itemLabel(modelData) : ""
                Accessible.checkable: sRow.interactive
                Accessible.checked: sRow.interactive && index === root._activeIndex
                Accessible.selected: sRow.interactive && index === root._activeIndex
                Accessible.onPressAction: if (sRow.interactive) root.select(index)

                Rectangle {
                    visible: segItem.index > 0
                    x: -0.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: Math.max(8, parent.height - 10)
                    color: root.dividerColor
                    opacity: (segItem.index === root._activeIndex || segItem.index - 1 === root._activeIndex) ? 0 : 1
                    Behavior on opacity {
                        enabled: sRow.interactive
                        NumberAnimation {
                            duration: Theme.base
                        }
                    }
                }

                Text {
                    id: segLabel
                    anchors.centerIn: parent
                    text: root._itemLabel(segItem.modelData)
                    color: root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: root.fontSize
                    font.weight: segItem.index === root._activeIndex ? Font.DemiBold : Font.Normal
                    opacity: segItem.index === root._activeIndex ? 1.0 : 0.78
                }
            }
        }
    }

    SegmentRow {
        id: segRow
        z: 2
        x: root.inset
        y: root.inset
        height: root.height - 2 * root.inset
        onWidthChanged: root._resyncGeometry()
    }

    Item {
        id: trackRefractSource
        x: -root._refractMargin
        y: -root._refractMargin
        width: root.width + 2 * root._refractMargin
        height: root.height + 2 * root._refractMargin
        visible: root._lensT > 0.01

        Rectangle {
            anchors.fill: parent
            color: root.baseColor
        }
        Rectangle {
            x: root._refractMargin
            y: root._refractMargin
            width: root.width
            height: root.height
            radius: height / 2
            color: root.trackColor
            border.width: 1
            border.color: root.trackBorder
        }
        SegmentRow {
            interactive: false
            x: root._refractMargin + root.inset
            y: root._refractMargin + root.inset
            height: segRow.height
        }
    }

    ShaderEffectSource {
        id: trackSes
        sourceItem: root._lensT > 0.01 ? trackRefractSource : null
        hideSource: true
        live: true
        mipmap: true
        visible: false
    }

    GlassKnob {
        z: 3
        x: pillWrap.x
        y: pillWrap.y
        width: pillWrap.width
        height: pillWrap.height
        active: root._lensT > 0.01
        opacity: root._lensT
        src: trackSes
        srcSize: Qt.size(trackRefractSource.width, trackRefractSource.height)
        origin: Qt.point(pillWrap.x + root._refractMargin, pillWrap.y + root._refractMargin)
        baseColor: root.baseColor
        glass: root.glass
        shaderUrl: root.shaderUrl
        dark: root.dark
        cornerR: height / 2
        blurPx: 0
        strengthMul: root.lensStrength
        liquid: root.glassLiquid
        rim: root.glassRim * 0.70
        grain: root.glassGrain
        tint: root.glassTint
        borderTint: root.borderTint
        sheenInset: 6
        onFailed: root.glassFailed()
    }

    FocusRing {
        target: root
        visible: root.ownFocusRing && root.activeFocus
        margin: -3
        radius: root.height / 2 + 3
        lineWidth: 2
        ringOpacity: 0.8
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor

        property real pressX: 0
        property real dragStartLeft: 0
        property real lastX: 0
        property real lastT: 0
        property real vx: 0
        property bool moved: false

        function indexAtX(mx) {
            if (root._segCount <= 0)
                return -1;
            var localX = mx - root.inset;
            if (localX <= 0)
                return 0;
            for (var i = 0; i < root._segCount; i++) {
                var item = segRow.rep.itemAt(i);
                if (item && localX <= item.x + item.width)
                    return i;
            }
            return root._segCount - 1;
        }

        onPressed: function (mouse) {
            root._pressed = true;
            pressX = mouse.x;
            lastX = mouse.x;
            lastT = Date.now();
            vx = 0;
            moved = false;
            var b = root._segmentBounds(root._activeIndex);
            dragStartLeft = b.x;
        }

        onPositionChanged: function (mouse) {
            if (!pressed || root._segCount <= 0)
                return;
            var dx = mouse.x - pressX;
            if (!moved && Math.abs(dx) > 4) {
                moved = true;
                root._dragging = true;
            }
            if (root._dragging) {
                var now = Date.now();
                var dt = Math.max(1, now - lastT);
                vx = (mouse.x - lastX) / dt;
                lastX = mouse.x;
                lastT = now;

                var centerX = Math.max(root.inset, Math.min(root.width - root.inset, mouse.x));
                var hi = indexAtX(centerX);
                var hb = root._segmentBounds(hi);
                var minL = root.inset;
                var maxL = Math.max(minL, root.width - root.inset - hb.w);
                var nextL = Math.max(minL, Math.min(maxL, dragStartLeft + dx));
                root._pillLeft = nextL;
                root._pillRight = nextL + hb.w;
            }
        }

        onReleased: function (mouse) {
            root._pressed = false;
            if (root._dragging) {
                root._dragging = false;
                var target = indexAtX((root._pillLeft + root._pillRight) / 2);
                if (Math.abs(vx) > 0.3 && target === root.current)
                    target = Math.max(0, Math.min(root._segCount - 1, root.current + (vx > 0 ? 1 : -1)));
                if (target >= 0 && target !== root.current)
                    root.commit(target);
                else
                    root._animateTo(root.current);
            } else {
                var idx = indexAtX(mouse.x);
                if (idx >= 0 && idx !== root.current)
                    root.commit(idx);
            }
        }

        onCanceled: {
            root._pressed = false;
            root._dragging = false;
            root._animateTo(root.current);
        }
    }
}
