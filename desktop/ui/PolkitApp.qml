pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Lerp.Core.I18n
import "CanvasDraw.js" as CD

Scope {
    id: root

    property var hub: null

    readonly property bool dark: Theme.dark
    readonly property string fontFamily: Theme.fontFamily
    readonly property string userName: Quickshell.env("USER") || ""
    readonly property var flow: agent.flow
    readonly property bool asking: agent.isActive && flow !== null
    readonly property string identityName: {
        const id = flow && flow.selectedIdentity ? flow.selectedIdentity : null;
        if (id) {
            const label = String(id.displayName || id.string || "").trim();
            if (label.length > 0) return label;
        }
        return userName;
    }

    readonly property string passwordPrompt: {
        const p = flow && flow.inputPrompt ? String(flow.inputPrompt).trim() : "";
        return p.length > 0 && p.indexOf("assword") === -1 ? p : I18n.tr("Password");
    }

    readonly property PolkitOverlay overlayItem: overlayLoader.item as PolkitOverlay

    function submit() {
        if (!flow || !flow.isResponseRequired || !overlayItem) return;
        overlayItem.submitPassword();
    }

    function cancel() {
        if (flow) flow.cancelAuthenticationRequest();
        if (overlayItem) overlayItem.clearPassword();
    }

    property bool keepOverlay: false
    Timer { id: overlayUnloadTimer; interval: 400; onTriggered: root.keepOverlay = false }
    onAskingChanged: {
        if (asking) { overlayUnloadTimer.stop(); keepOverlay = true; }
        else if (keepOverlay) overlayUnloadTimer.restart();
        if (overlayItem) overlayItem.resetInput(asking);
    }

    PolkitAgent { id: agent }

    Connections {
        target: root.flow
        function onAuthenticationFailed() {
            if (root.overlayItem) root.overlayItem.onAuthFailed();
        }
    }

    LazyLoader {
        id: overlayLoader
        active: root.asking || root.keepOverlay

        PolkitOverlay {}
    }

    component PolkitOverlay: PanelWindow {
            id: overlay

            function submitPassword() {
                root.flow.submit(passwordField.text);
                passwordField.text = "";
            }
            function clearPassword() {
                passwordField.text = "";
            }
            function resetInput(focusNow) {
                passwordField.text = "";
                if (focusNow) passwordField.focusInput();
            }
            function onAuthFailed() {
                passwordField.text = "";
                if (!Theme.reduceMotion) shakeAnim.restart();
            }
            Component.onCompleted: resetInput(root.asking)

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: card; property: "shakeOffset"; to: -10; duration: 50; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "shakeOffset"; to: 10; duration: 60; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "shakeOffset"; to: -7; duration: 60; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "shakeOffset"; to: 7; duration: 60; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "shakeOffset"; to: -3; duration: 50; easing.type: Easing.InOutQuad }
                NumberAnimation { target: card; property: "shakeOffset"; to: 0; duration: 50; easing.type: Easing.OutQuad }
            }

            visible: root.asking || dimBackdrop.opacity > 0.01 || card.opacity > 0.01
            screen: {
                const mon = Hyprland.focusedMonitor;
                if (mon) {
                    for (let i = 0; i < Quickshell.screens.length; i++) {
                        if (Quickshell.screens[i].name === mon.name)
                            return Quickshell.screens[i];
                    }
                }
                return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
            }

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "lerp-polkit"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Rectangle {
                id: dimBackdrop
                anchors.fill: parent
                color: "black"
                opacity: root.asking ? 0.35 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                MouseArea { anchors.fill: parent }
            }

            RectangularShadow {
                anchors.fill: card
                radius: card.radius
                offset.y: 10
                blur: 32
                color: Qt.rgba(0, 0, 0, root.dark ? 0.50 : 0.22)
                opacity: card.opacity
                scale: card.scale
                cached: false
            }

            Rectangle {
                id: card
                property real shakeOffset: 0

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: shakeOffset
                width: 300
                height: cardColumn.implicitHeight + 48
                radius: Theme.radius.xl
                color: Theme.colors.sheet
                border.width: 1
                border.color: Theme.colors.sep
                opacity: root.asking ? 1 : 0
                scale: root.asking ? 1.0 : (Theme.reduceMotion ? 1.0 : 0.92)

                Behavior on opacity { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }

                Column {
                    id: cardColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    spacing: 12

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 64
                        height: 64
                        radius: 16
                        color: Theme.colors.ctrl
                        border.width: 1
                        border.color: Theme.colors.sep

                        Canvas {
                            id: lockCanvas
                            anchors.fill: parent
                            property color ink: Theme.colors.text
                            property color hole: Theme.colors.sheet
                            onInkChanged: requestPaint()
                            onHoleChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = ink;
                                ctx.fillStyle = ink;
                                ctx.lineWidth = 3.5;
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(23, 30);
                                ctx.lineTo(23, 23);
                                ctx.arc(32, 23, 9, Math.PI, 0, false);
                                ctx.lineTo(41, 30);
                                ctx.stroke();

                                CD.roundRect(ctx, 18, 29, 28, 22, 5, true);

                                ctx.fillStyle = hole;
                                CD.circ(ctx, 32, 38, 2.8, true);
                                CD.poly(ctx, [30.7, 39.5, 33.3, 39.5, 34, 45, 30, 45], true);
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: I18n.tr("Authentication is required to make changes.")
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: Theme.colors.text
                        font.family: Theme.fontForWeight(Font.DemiBold)
                        font.pixelSize: Theme.type.title
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        text: root.flow && root.flow.message
                            ? root.flow.message + "\n\n" + I18n.tr("Enter your password to allow this.")
                            : I18n.tr("Enter your password to allow this.")
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: Theme.colors.text2
                        font.family: root.fontFamily
                        font.pixelSize: Theme.type.footnote
                    }

                    TextField {
                        width: parent.width
                        height: 34
                        text: root.identityName
                        readOnly: true
                        description: I18n.tr("User name")
                    }

                    TextField {
                        id: passwordField
                        width: parent.width
                        height: 36
                        placeholder: root.passwordPrompt
                        description: I18n.tr("Administrator password")
                        echoMode: root.flow && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
                        onAccepted: root.submit()
                        onEscapePressed: root.cancel()
                    }

                    Text {
                        readonly property string msg: root.flow && root.flow.supplementaryMessage
                            ? String(root.flow.supplementaryMessage)
                            : ""
                        width: parent.width
                        visible: msg.length > 0
                        text: msg
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        font.family: root.fontFamily
                        font.pixelSize: Theme.type.footnote
                        color: root.flow && root.flow.supplementaryIsError ? Theme.colors.danger : Theme.colors.text2
                    }

                    Row {
                        width: parent.width
                        spacing: 10

                        Button {
                            width: (parent.width - parent.spacing) / 2
                            size: "large"
                            variant: "secondary"
                            text: I18n.tr("Cancel")
                            description: I18n.tr("Cancel the authentication request")
                            onClicked: root.cancel()
                            Keys.onEscapePressed: root.cancel()
                        }

                        Button {
                            width: (parent.width - parent.spacing) / 2
                            size: "large"
                            variant: "primary"
                            text: I18n.tr("OK")
                            description: I18n.tr("Submit the password")
                            Accessible.defaultButton: true
                            onClicked: root.submit()
                            Keys.onEscapePressed: root.cancel()
                        }
                    }
                }
            }
    }
}
