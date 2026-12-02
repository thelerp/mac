pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: root

    property string text: ""
    property font font
    property color color: "white"
    property int style: Text.Normal
    property color styleColor: "transparent"
    property int horizontalAlignment: Text.AlignLeft
    property int elide: Text.ElideNone
    property int renderType: Text.QtRendering
    property int duration: 420
    property int alignDuration: 650
    property real blurMax: 44
    property bool animateWidth: true
    property bool useBlur: true
    property real scaleIn: 1.06
    property real scaleOut: 0.94
    property real morphBlur: 0
    property bool stretch: true

    readonly property int _blurPad: Math.max(0, Math.ceil(blurMax))
    readonly property real _targetAlignFactor: horizontalAlignment === Text.AlignHCenter ? 0.5 : (horizontalAlignment === Text.AlignRight ? 1.0 : 0.0)
    property real _alignFactor: _targetAlignFactor
    property real _animatedWidth: probe.implicitWidth
    property int _activeSlot: 0
    property bool _ready: false

    implicitWidth: animateWidth ? Math.ceil(_animatedWidth) : Math.ceil(probe.implicitWidth)
    implicitHeight: Math.ceil(probe.implicitHeight)

    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Behavior on _animatedWidth {
        enabled: root.animateWidth && !Theme.reduceMotion && root._ready
        NumberAnimation {
            duration: root.alignDuration
            easing.type: Easing.InOutCubic
        }
    }

    Behavior on _alignFactor {
        enabled: !Theme.reduceMotion && root._ready
        NumberAnimation {
            duration: root.alignDuration
            easing.type: Easing.InOutCubic
        }
    }

    Text {
        id: probe
        visible: false
        text: root.text
        font: root.font
        elide: root.elide
        renderType: root.renderType
        Accessible.ignored: true
    }

    component MorphSlot: Item {
        id: slot

        property string slotText: ""
        property real slotOpacity: 0
        property real slotScale: 1

        readonly property real naturalWidth: textItem.implicitWidth
        readonly property real displayWidth: (root.elide !== Text.ElideNone && root.width > 0) ? Math.min(naturalWidth, root.width) : naturalWidth
        readonly property real xStretch: (root.stretch && root.animateWidth && naturalWidth > 0) ? Math.max(0.35, Math.min(2.5, root._animatedWidth / naturalWidth)) : 1.0
        readonly property bool blurred: root.useBlur && root.morphBlur > 0.001

        visible: slotOpacity > 0.001
        opacity: slotOpacity
        scale: slotScale
        x: (root.width - width) * root._alignFactor
        y: (root.height - height) / 2
        width: displayWidth
        height: textItem.implicitHeight
        transformOrigin: Item.Center

        transform: Scale {
            xScale: slot.xStretch
            origin.x: slot.width * root._alignFactor
            origin.y: slot.height / 2
        }

        // Render text directly when morphBlur is zero so resting text stays subpixel-crisp.
        Item {
            id: sourceBox
            x: -root._blurPad
            y: -root._blurPad
            width: slot.width + 2 * root._blurPad
            height: slot.height + 2 * root._blurPad
            visible: !slot.blurred

            Text {
                id: textItem
                x: root._blurPad
                y: root._blurPad
                width: slot.width
                text: slot.slotText
                font: root.font
                color: root.color
                style: root.style
                styleColor: root.styleColor
                horizontalAlignment: root.horizontalAlignment
                elide: root.elide
                renderType: root.renderType
                Accessible.ignored: true
            }
        }

        MultiEffect {
            anchors.fill: sourceBox
            visible: slot.blurred
            source: sourceBox
            autoPaddingEnabled: false
            blurEnabled: true
            blur: root.useBlur ? root.morphBlur : 0
            blurMax: root._blurPad
        }
    }

    MorphSlot {
        id: slot0
    }

    MorphSlot {
        id: slot1
    }

    ParallelAnimation {
        id: morphAnim

        property Item outSlot: slot0
        property Item inSlot: slot1

        NumberAnimation {
            target: morphAnim.outSlot
            property: "slotOpacity"
            to: 0
            duration: root.duration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphAnim.outSlot
            property: "slotScale"
            to: root.scaleOut
            duration: root.duration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphAnim.inSlot
            property: "slotOpacity"
            to: 1
            duration: root.duration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: morphAnim.inSlot
            property: "slotScale"
            to: 1
            duration: root.duration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "morphBlur"
            from: 1
            to: 0
            duration: root.duration
            easing.type: Easing.OutCubic
        }
    }

    onTextChanged: {
        if (!root._ready)
            return;
        root._animatedWidth = probe.implicitWidth;
        var current = root._activeSlot === 0 ? slot0 : slot1;
        var next = root._activeSlot === 0 ? slot1 : slot0;
        if (Theme.reduceMotion || root.duration <= 0) {
            morphAnim.stop();
            current.slotText = root.text;
            current.slotOpacity = 1;
            current.slotScale = 1;
            next.slotOpacity = 0;
            next.slotScale = 1;
            root.morphBlur = 0;
            return;
        }
        morphAnim.stop();
        next.slotText = root.text;
        next.slotOpacity = 0;
        next.slotScale = root.scaleIn;
        morphAnim.outSlot = current;
        morphAnim.inSlot = next;
        root._activeSlot = root._activeSlot === 0 ? 1 : 0;
        morphAnim.start();
    }

    Component.onCompleted: {
        slot0.slotText = root.text;
        slot0.slotOpacity = 1;
        slot0.slotScale = 1;
        slot1.slotOpacity = 0;
        slot1.slotScale = 1;
        root._animatedWidth = probe.implicitWidth;
        root._alignFactor = root._targetAlignFactor;
        root._ready = true;
    }
}
