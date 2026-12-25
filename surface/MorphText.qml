pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: root

    property string text: ""
    property font font
    property color color: "white"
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

    property bool _ready: false
    property int _activeIndex: 0
    property real _alignFactor: horizontalAlignment === Text.AlignHCenter
        ? 0.5
        : (horizontalAlignment === Text.AlignRight ? 1.0 : 0.0)

    readonly property Slot _activeSlot: _activeIndex === 0 ? slotA : slotB
    readonly property Slot _inactiveSlot: _activeIndex === 0 ? slotB : slotA

    implicitWidth: _activeSlot.naturalWidth
    implicitHeight: _activeSlot.naturalHeight

    Behavior on implicitWidth {
        enabled: root._ready && root.animateWidth
        NumberAnimation {
            duration: root.duration
            easing.type: Easing.InOutCubic
        }
    }

    Behavior on _alignFactor {
        enabled: root._ready
        NumberAnimation {
            duration: root.alignDuration
            easing.type: Easing.InOutCubic
        }
    }

    function _clampStretch(ratio) {
        return Math.max(0.35, Math.min(2.5, ratio));
    }

    function _startMorph(nextText) {
        const outgoing = _activeSlot;
        const incoming = _inactiveSlot;

        morphAnim.stop();

        incoming.value = nextText;
        _activeIndex = _activeIndex === 0 ? 1 : 0;

        const oldW = outgoing.naturalWidth;
        const newW = incoming.naturalWidth;
        const canStretch = root.stretch && oldW > 1 && newW > 1;
        const outStretchTo = canStretch ? _clampStretch(newW / oldW) : 1.0;
        const inStretchFrom = canStretch ? _clampStretch(oldW / newW) : 1.0;

        incoming.opacity = 0;
        incoming.blurLevel = 1;
        incoming.morphScale = root.scaleIn;
        incoming.stretchX = inStretchFrom;
        root.morphBlur = 1;

        outOpacityAnim.target = outgoing;
        outOpacityAnim.from = outgoing.opacity;
        outOpacityAnim.to = 0;

        outBlurAnim.target = outgoing;
        outBlurAnim.from = outgoing.blurLevel;
        outBlurAnim.to = 1;

        outScaleAnim.target = outgoing;
        outScaleAnim.from = outgoing.morphScale;
        outScaleAnim.to = root.scaleOut;

        outStretchAnim.target = outgoing;
        outStretchAnim.from = outgoing.stretchX;
        outStretchAnim.to = outStretchTo;

        inOpacityAnim.target = incoming;
        inOpacityAnim.from = 0;
        inOpacityAnim.to = 1;

        inBlurAnim.target = incoming;
        inBlurAnim.from = 1;
        inBlurAnim.to = 0;

        inScaleAnim.target = incoming;
        inScaleAnim.from = root.scaleIn;
        inScaleAnim.to = 1;

        inStretchAnim.target = incoming;
        inStretchAnim.from = inStretchFrom;
        inStretchAnim.to = 1;

        morphAnim.restart();
    }

    Component.onCompleted: {
        slotA.value = root.text;
        slotA.opacity = 1;
        slotA.blurLevel = 0;
        slotA.morphScale = 1;
        slotA.stretchX = 1;

        slotB.value = "";
        slotB.opacity = 0;
        slotB.blurLevel = 0;
        slotB.morphScale = 1;
        slotB.stretchX = 1;

        _ready = true;
    }

    onTextChanged: {
        if (!_ready) {
            slotA.value = text;
            return;
        }
        if (text === _activeSlot.value)
            return;
        _startMorph(text);
    }

    component StyledText: Text {
        font: root.font
        color: root.color
        horizontalAlignment: root.horizontalAlignment
        elide: root.elide
        renderType: root.renderType
    }

    component Slot: Item {
        id: slot

        property string value: ""
        property real blurLevel: 0
        property real morphScale: 1
        property real stretchX: 1

        readonly property real naturalWidth: crispText.implicitWidth
        readonly property real naturalHeight: crispText.implicitHeight
        readonly property int blurPad: Math.ceil(root.blurMax)
        readonly property bool blurActive: root.useBlur && visible && blurLevel > 0.001 && root.blurMax > 0
        readonly property real blurBlend: blurActive ? Math.min(1, blurLevel * 6) : 0

        width: root.elide === Text.ElideNone ? crispText.implicitWidth : Math.min(crispText.implicitWidth, root.width)
        height: crispText.implicitHeight
        x: (root.width - width) * root._alignFactor
        y: (root.height - height) * 0.5
        visible: opacity > 0.001

        transform: Scale {
            origin.x: slot.width * root._alignFactor
            origin.y: slot.height * 0.5
            xScale: slot.morphScale * slot.stretchX
            yScale: slot.morphScale
        }

        StyledText {
            id: crispText
            anchors.fill: parent
            text: slot.value
            opacity: 1 - slot.blurBlend
        }

        Item {
            id: blurSource
            x: -slot.blurPad
            y: -slot.blurPad
            width: slot.width + slot.blurPad * 2
            height: slot.height + slot.blurPad * 2
            visible: false

            StyledText {
                x: slot.blurPad
                y: slot.blurPad
                width: slot.width
                height: slot.height
                text: slot.value
            }
        }

        MultiEffect {
            x: -slot.blurPad
            y: -slot.blurPad
            width: blurSource.width
            height: blurSource.height
            visible: slot.blurActive
            source: slot.blurActive ? blurSource : null
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: slot.blurPad
            blur: slot.blurLevel
            opacity: slot.blurBlend
        }
    }

    Slot {
        id: slotA
        opacity: 1
    }

    Slot {
        id: slotB
        opacity: 0
    }

    ParallelAnimation {
        id: morphAnim

        NumberAnimation {
            id: outOpacityAnim
            property: "opacity"
            duration: Math.round(root.duration * 0.72)
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: outBlurAnim
            property: "blurLevel"
            duration: root.duration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: outScaleAnim
            property: "morphScale"
            duration: root.duration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: outStretchAnim
            property: "stretchX"
            duration: root.duration
            easing.type: Easing.InOutCubic
        }

        NumberAnimation {
            id: inOpacityAnim
            property: "opacity"
            duration: root.duration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: inBlurAnim
            property: "blurLevel"
            duration: root.duration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: inScaleAnim
            property: "morphScale"
            duration: root.duration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: inStretchAnim
            property: "stretchX"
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

        onFinished: {
            root._inactiveSlot.opacity = 0;
            root._inactiveSlot.blurLevel = 0;
            root._inactiveSlot.morphScale = 1;
            root._inactiveSlot.stretchX = 1;
        }
    }
}
