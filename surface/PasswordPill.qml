pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: pill

    property string text: ""
    property string placeholder: ""
    property bool busy: false
    property bool capsLock: false
    property bool enterHeld: false
    property bool revealText: false
    property bool allowRevealToggle: false
    property bool showPassword: false
    property bool showCaret: false
    property bool dark: true
    property bool highContrast: false
    property bool reduceMotion: false
    property real u: 1.0
    property real textScale: 1.0
    property string fontFamily: "Open Runde"
    property var glassSrc: null
    property Item glassFrame: null
    property real squishX: 1.045
    property real squishY: 0.86
    property real glowBoost: 1.6
    property bool capsBadge: false
    property real placeholderPixelSize: 13.5 * u * textScale
    property color inkColor: highContrast ? (dark ? "#ffffff" : "#000000") : (dark ? "#ffffff" : "#14161c")
    property color mutedColor: highContrast
        ? (dark ? Qt.rgba(1, 1, 1, 0.80) : Qt.rgba(0, 0, 0, 0.76))
        : (dark ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0.08, 0.09, 0.12, 0.56))
    property color capsColor: capsBadge ? (dark ? "#ffd60a" : "#b25000") : inkColor

    signal submitted()
    signal fieldPressed()
    signal revealToggled()

    readonly property bool pressed: pwMa.pressed || enterHeld
    readonly property bool animOn: !reduceMotion
    readonly property bool showEye: allowRevealToggle
        && (text.length > 0 || showPassword || pwMa.containsMouse || eyeMa.containsMouse)

    function shake() {
        if (animOn) shakeAnim.restart();
    }

    function pulse() {
        if (animOn) pulseAnim.restart();
    }

    transform: [
        Translate { id: shakeT; x: 0 },
        Scale {
            origin.x: pill.width / 2
            origin.y: pill.height / 2
            xScale: pill.pressed ? pill.squishX : 1.0
            yScale: pill.pressed ? pill.squishY : 1.0
            Behavior on xScale { NumberAnimation { duration: pill.animOn ? (pill.pressed ? 140 : 400) : 1; easing.type: Easing.OutQuint } }
            Behavior on yScale { NumberAnimation { duration: pill.animOn ? (pill.pressed ? 140 : 400) : 1; easing.type: Easing.OutQuint } }
        }
    ]

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shakeT; property: "x"; to: -16 * pill.u; duration: 55; easing.type: Easing.OutQuint }
        NumberAnimation { target: shakeT; property: "x"; to: 14 * pill.u; duration: 80; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeT; property: "x"; to: -10 * pill.u; duration: 75; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeT; property: "x"; to: 7 * pill.u; duration: 70; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeT; property: "x"; to: -3 * pill.u; duration: 65; easing.type: Easing.InOutQuad }
        NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 90; easing.type: Easing.OutQuint }
    }

    Item {
        id: pwGlow
        anchors.fill: parent
        opacity: 0
        visible: opacity > 0.005

        RectangularShadow {
            anchors.fill: parent
            radius: height / 2
            blur: 26 * pill.u
            spread: 2 * pill.u
            color: Qt.rgba(1, 1, 1, 0.55)
        }
    }

    SequentialAnimation {
        id: pulseAnim
        NumberAnimation { target: pwGlow; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutCubic }
        PauseAnimation { duration: 220 }
        NumberAnimation { target: pwGlow; property: "opacity"; to: 0; duration: 500; easing.type: Easing.InOutCubic }
    }

    Glass {
        visible: !pill.highContrast
        anchors.fill: parent
        src: pill.glassSrc
        frame: pill.glassFrame
        cornerR: height / 2
        uiScale: pill.u
        tint: pill.dark ? 0.50 : 0.72
        rim: 0.45
        shadowAmt: 0.38
        dark: pill.dark
    }

    Rectangle {
        visible: pill.highContrast
        anchors.fill: parent
        radius: height / 2
        color: pill.dark ? "#0d0f14" : "#ffffff"
        border.width: 2
        border.color: pill.dark ? "#ffffff" : "#111318"
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: "transparent"
        border.width: 1.5
        border.color: "white"
        opacity: pwGlow.opacity * 0.9
    }

    MouseArea {
        id: pwMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
        onPressed: pill.fieldPressed()
    }

    ContourGlow {
        visible: !pill.highContrast
        cornerR: pill.height / 2
        pad: 14 * pill.u
        hovered: pwMa.containsMouse || pill.pressed
        boost: pill.pressed ? pill.glowBoost : 1.0
        at: pwMa.containsMouse ? Qt.point(pwMa.mouseX, pwMa.mouseY) : Qt.point(pill.width / 2, 0)
        glowColor: "white"
    }

    Rectangle {
        id: caret
        visible: pill.showCaret && pill.text.length === 0 && !pill.busy
        x: 14 * pill.u
        anchors.verticalCenter: parent.verticalCenter
        width: 1.5 * pill.u
        height: 15 * pill.u * pill.textScale
        radius: 1
        color: pill.inkColor

        SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: caret.visible && pill.animOn
            NumberAnimation { to: 0.88; duration: 500 }
            NumberAnimation { to: 0.18; duration: 500 }
        }
    }

    Row {
        id: pwControls
        anchors.right: parent.right
        anchors.rightMargin: 6 * pill.u
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4 * pill.u
        z: 4

        Item {
            id: capsIcon
            visible: pill.capsBadge ? pill.capsLock : (opacity > 0.01)
            width: (pill.capsBadge ? 22 : 18) * pill.u * pill.textScale
            height: width
            anchors.verticalCenter: parent.verticalCenter
            opacity: pill.capsLock ? (pill.capsBadge ? 1.0 : 0.9) : 0
            scale: pill.capsLock ? 1.0 : 0.5
            Behavior on opacity { NumberAnimation { duration: pill.animOn ? 180 : 1 } }
            Behavior on scale { NumberAnimation { duration: pill.animOn ? 300 : 1; easing.type: Easing.OutQuint } }

            Rectangle {
                visible: pill.capsBadge
                anchors.fill: parent
                radius: width / 2
                color: pill.dark ? Qt.rgba(1.0, 0.84, 0.04, 0.22) : Qt.rgba(0.70, 0.31, 0.0, 0.15)
            }

            Glyph {
                anchors.centerIn: parent
                kind: "capslock"
                color: pill.capsColor
                width: (pill.capsBadge ? 13.5 : 18) * pill.u * pill.textScale
                height: width
            }
        }

        Item {
            id: eyeBtn
            visible: pill.showEye
            width: 24 * pill.u * pill.textScale
            height: width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: eyeMa.containsMouse
                    ? (pill.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10))
                    : "transparent"
            }

            Glyph {
                anchors.centerIn: parent
                kind: pill.showPassword ? "eye-off" : "eye"
                color: pill.inkColor
                opacity: eyeMa.containsMouse || pill.showPassword ? 0.96 : 0.72
                width: 15 * pill.u * pill.textScale
                height: width
            }

            MouseArea {
                id: eyeMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.revealToggled()
            }
        }

        Item {
            id: goBtn
            readonly property bool on: pill.text.length > 0 || pill.busy
            visible: on || opacity > 0.01
            width: 24 * pill.u * pill.textScale
            height: width
            anchors.verticalCenter: parent.verticalCenter
            opacity: on ? 1 : 0
            scale: on ? 1 : 0.4
            Behavior on opacity { NumberAnimation { duration: pill.animOn ? 200 : 1 } }
            Behavior on scale { NumberAnimation { duration: pill.animOn ? 340 : 1; easing.type: Easing.OutQuint } }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: pill.dark
                    ? Qt.rgba(1, 1, 1, goMa.pressed ? 0.42 : 0.26)
                    : Qt.rgba(0, 0, 0, goMa.pressed ? 0.24 : 0.14)
                visible: !pill.busy
            }

            Glyph {
                anchors.centerIn: parent
                visible: !pill.busy
                kind: "arrow"
                color: pill.inkColor
                width: 16 * pill.u * pill.textScale
                height: width
            }

            Canvas {
                id: spinner
                anchors.fill: parent
                visible: pill.busy
                onWidthChanged: requestPaint()
                onPaint: {
                    var c = getContext("2d");
                    c.reset();
                    var w = width;
                    c.strokeStyle = pill.inkColor;
                    c.lineWidth = Math.max(1.6, w * 0.09);
                    c.lineCap = "round";
                    c.beginPath();
                    c.arc(w / 2, w / 2, w * 0.36, 0, Math.PI * 1.4);
                    c.stroke();
                }

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: 800
                    loops: Animation.Infinite
                    running: spinner.visible && pill.busy && pill.animOn
                }
            }

            MouseArea {
                id: goMa
                anchors.fill: parent
                enabled: goBtn.on
                cursorShape: Qt.PointingHandCursor
                onClicked: pill.submitted()
            }
        }
    }

    Text {
        anchors.left: parent.left
        anchors.leftMargin: 16 * pill.u
        anchors.right: pwControls.left
        anchors.rightMargin: 6 * pill.u
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: pill.placeholder
        color: pill.mutedColor
        font.family: pill.fontFamily
        font.pixelSize: pill.placeholderPixelSize
        opacity: pill.text.length === 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }

    Text {
        visible: pill.revealText && pill.text.length > 0
        anchors.left: parent.left
        anchors.leftMargin: 15 * pill.u
        anchors.right: pwControls.left
        anchors.rightMargin: 6 * pill.u
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideLeft
        text: pill.text
        color: pill.inkColor
        font.family: pill.fontFamily
        font.pixelSize: pill.placeholderPixelSize
    }

    property int _nextDotUid: 0

    ListModel {
        id: dotModel
    }

    function syncDots() {
        var want = pill.revealText ? 0 : pill.text.length;
        var alive = 0;
        for (var i = 0; i < dotModel.count; i++) {
            if (!dotModel.get(i).dying) alive++;
        }
        while (alive < want) {
            dotModel.append({ uid: ++pill._nextDotUid, dying: false });
            alive++;
        }
        for (var k = dotModel.count - 1; k >= 0 && alive > want; k--) {
            if (!dotModel.get(k).dying) {
                dotModel.setProperty(k, "dying", true);
                alive--;
            }
        }
    }

    onTextChanged: syncDots()
    onRevealTextChanged: syncDots()
    Component.onCompleted: syncDots()

    Item {
        visible: !pill.revealText
        anchors.left: parent.left
        anchors.leftMargin: 15 * pill.u
        anchors.right: pwControls.left
        anchors.rightMargin: 6 * pill.u
        anchors.verticalCenter: parent.verticalCenter
        height: 14 * pill.u * pill.textScale
        clip: true

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.min(0, parent.width - width)
            Behavior on x { NumberAnimation { duration: pill.animOn ? 220 : 1; easing.type: Easing.OutCubic } }

            Repeater {
                model: dotModel
                delegate: Item {
                    id: dotCell
                    required property int uid
                    required property bool dying
                    property real grow: 0
                    width: 11.5 * pill.u * pill.textScale * grow
                    height: 14 * pill.u * pill.textScale
                    Component.onCompleted: grow = 1
                    onDyingChanged: if (dying) { grow = 0; dotGone.start(); }
                    Behavior on grow { NumberAnimation { duration: pill.animOn ? (dotCell.dying ? 190 : 230) : 1; easing.type: Easing.OutCubic } }

                    Rectangle {
                        x: 2 * pill.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6.8 * pill.u * pill.textScale
                        height: width
                        radius: width / 2
                        color: pill.inkColor
                        opacity: dotCell.grow
                        scale: 0.35 + 0.65 * dotCell.grow
                    }

                    Timer {
                        id: dotGone
                        interval: pill.animOn ? 230 : 10
                        running: false
                        onTriggered: {
                            for (var j = dotModel.count - 1; j >= 0; j--) {
                                if (dotModel.get(j).uid === dotCell.uid) {
                                    dotModel.remove(j);
                                    break;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
