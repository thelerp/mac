pragma ComponentBehavior: Bound
// Modal UI for XDG GlobalShortcuts & RemoteDesktop portal prompts.
// Socket and Hyprland GlobalShortcut ownership live in PortalBridge.

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import UI
import Lerp.Core

Scope {
    id: root

    readonly property bool dark: Theme.dark

    property bool asking: false
    property string promptMode: "shortcuts"
    property string promptRequestId: ""
    property string promptAppId: ""
    property string promptAppName: ""
    property string promptIcon: ""
    property var promptShortcuts: []
    property int recordingIndex: -1
    property bool remoteCanRemember: true
    property bool remoteRemember: true

    readonly property var displayLabels: ({
        ctrl: "Ctrl", control: "Ctrl", alt: "Alt", shift: "Shift",
        logo: "Super", super: "Super", meta: "Super",
        space: "Space", "return": "Return", backspace: "Backspace",
        page_up: "Page Up", prior: "Page Up", page_down: "Page Down", next: "Page Down",
        comma: ",", period: ".", slash: "/", backslash: "\\",
        minus: "-", equal: "=", grave: "`",
        bracketleft: "[", bracketright: "]", semicolon: ";", apostrophe: "'"
    })

    readonly property var qtSpecialKeys: {
        var m = {};
        m[Qt.Key_Space] = "space";
        m[Qt.Key_Return] = "Return";
        m[Qt.Key_Enter] = "Return";
        m[Qt.Key_Tab] = "Tab";
        m[Qt.Key_Backtab] = "Tab";
        m[Qt.Key_Backspace] = "BackSpace";
        m[Qt.Key_Delete] = "Delete";
        m[Qt.Key_Insert] = "Insert";
        m[Qt.Key_Home] = "Home";
        m[Qt.Key_End] = "End";
        m[Qt.Key_PageUp] = "Page_Up";
        m[Qt.Key_PageDown] = "Page_Down";
        m[Qt.Key_Up] = "Up";
        m[Qt.Key_Down] = "Down";
        m[Qt.Key_Left] = "Left";
        m[Qt.Key_Right] = "Right";
        m[Qt.Key_Comma] = "comma";
        m[Qt.Key_Period] = "period";
        m[Qt.Key_Slash] = "slash";
        m[Qt.Key_Backslash] = "backslash";
        m[Qt.Key_Minus] = "minus";
        m[Qt.Key_Equal] = "equal";
        m[Qt.Key_QuoteLeft] = "grave";
        m[Qt.Key_BracketLeft] = "bracketleft";
        m[Qt.Key_BracketRight] = "bracketright";
        m[Qt.Key_Semicolon] = "semicolon";
        m[Qt.Key_Apostrophe] = "apostrophe";
        m[Qt.Key_Print] = "Print";
        m[Qt.Key_Pause] = "Pause";
        m[Qt.Key_ScrollLock] = "Scroll_Lock";
        m[Qt.Key_VolumeMute] = "XF86AudioMute";
        m[Qt.Key_VolumeDown] = "XF86AudioLowerVolume";
        m[Qt.Key_VolumeUp] = "XF86AudioRaiseVolume";
        m[Qt.Key_MediaPlay] = "XF86AudioPlay";
        m[Qt.Key_MediaTogglePlayPause] = "XF86AudioPlay";
        m[Qt.Key_MediaNext] = "XF86AudioNext";
        m[Qt.Key_MediaPrevious] = "XF86AudioPrev";
        m[Qt.Key_MediaStop] = "XF86AudioStop";
        m[Qt.Key_MicMute] = "XF86AudioMicMute";
        return m;
    }

    readonly property var modifierKeys: [
        Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_AltGr,
        Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R,
        Qt.Key_Hyper_L, Qt.Key_Hyper_R, Qt.Key_CapsLock, Qt.Key_NumLock
    ]

    readonly property bool hasDuplicateTrigger: {
        var seen = {};
        for (var i = 0; i < promptShortcuts.length; i++) {
            var t = String(promptShortcuts[i].trigger || "");
            if (t !== "" && seen[t]) return true;
            if (t !== "") seen[t] = true;
        }
        return false;
    }

    function formatDisplay(trigger) {
        var raw = String(trigger || "").trim();
        if (raw === "") return "";
        var parts = raw.split("+"), out = [];
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i].trim();
            if (p === "") continue;
            var mapped = displayLabels[p.toLowerCase()];
            out.push(mapped !== undefined ? mapped : (p.length === 1 ? p.toUpperCase() : p));
        }
        return out.join(" + ");
    }

    function qtKeyToXkb(key) {
        if (key >= Qt.Key_A && key <= Qt.Key_Z)
            return String.fromCharCode(97 + (key - Qt.Key_A));
        if (key >= Qt.Key_0 && key <= Qt.Key_9)
            return String.fromCharCode(48 + (key - Qt.Key_0));
        if (key >= Qt.Key_F1 && key <= Qt.Key_F24)
            return "F" + String(1 + (key - Qt.Key_F1));
        return qtSpecialKeys[key] || "";
    }

    function updateShortcutTrigger(idx, trigger) {
        if (idx < 0 || idx >= promptShortcuts.length) return;
        var next = [];
        for (var i = 0; i < promptShortcuts.length; i++) {
            var item = promptShortcuts[i];
            next.push(i === idx
                ? { id: item.id, description: item.description, trigger: trigger, preferred: item.preferred }
                : item);
        }
        promptShortcuts = next;
    }

    function handleCapturedKey(event) {
        if (recordingIndex < 0) return false;
        if (event.key === Qt.Key_Escape) {
            recordingIndex = -1;
            return true;
        }
        if (modifierKeys.indexOf(event.key) >= 0) return true;

        var xkb = qtKeyToXkb(event.key);
        if (xkb === "") return true;

        var mods = [];
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL");
        if (event.modifiers & Qt.AltModifier) mods.push("ALT");
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
        if (event.modifiers & Qt.MetaModifier) mods.push("LOGO");

        updateShortcutTrigger(recordingIndex, mods.concat([xkb]).join("+"));
        recordingIndex = -1;
        return true;
    }

    function finishPrompt(accepted) {
        if (!asking) return;
        var reqId = promptRequestId;
        var mode = promptMode;
        var remember = accepted && remoteRemember && remoteCanRemember;
        var triggers = {};
        if (accepted && mode === "shortcuts") {
            for (var i = 0; i < promptShortcuts.length; i++)
                triggers[promptShortcuts[i].id] = String(promptShortcuts[i].trigger || "");
        }
        asking = false;
        recordingIndex = -1;
        promptRequestId = "";
        if (mode === "remote") PortalBridge.sendRemoteResult(reqId, accepted, remember);
        else PortalBridge.sendShortcutsResult(reqId, accepted, triggers);
    }

    function openPrompt(mode, msg) {
        promptMode = mode;
        promptRequestId = String(msg.requestId || "");
        promptAppId = String(msg.appId || "");
        promptAppName = String(msg.appName || I18n.tr("An application"));
        promptIcon = String(msg.icon || "");
        recordingIndex = -1;
        if (mode === "remote") {
            remoteCanRemember = msg.canRemember !== false;
            remoteRemember = true;
        } else {
            var list = Array.isArray(msg.shortcuts) ? msg.shortcuts : [];
            var items = [];
            for (var i = 0; i < list.length; i++) {
                items.push({
                    id: String(list[i].id || ""),
                    description: String(list[i].description || list[i].id || ""),
                    trigger: String(list[i].trigger || ""),
                    preferred: String(list[i].preferred || "")
                });
            }
            promptShortcuts = items;
        }
        asking = true;
        if (dialogLoader.dialogItem) dialogLoader.dialogItem.focusInput();
    }

    Connections {
        target: PortalBridge
        function onPromptRequested(msg) { root.openPrompt("shortcuts", msg); }
        function onRemotePromptRequested(msg) { root.openPrompt("remote", msg); }
        function onPromptClosed(reqId) {
            if (reqId === root.promptRequestId) {
                root.asking = false;
                root.recordingIndex = -1;
                root.promptRequestId = "";
            }
        }
    }

    DeferredLoader {
        id: dialogLoader
        readonly property var dialogItem: item
        wantOpen: root.asking

        PanelWindow {
            id: dialogWin
            function focusInput() { keyCatcher.forceActiveFocus(); }
            Component.onCompleted: if (root.asking) keyCatcher.forceActiveFocus()
            visible: root.asking || dimBackdrop.opacity > 0.01

            screen: {
                var focused = Hyprland.focusedMonitor;
                if (focused) {
                    var all = Quickshell.screens;
                    for (var i = 0; i < all.length; i++) {
                        if (all[i].name === focused.name) return all[i];
                    }
                }
                return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
            }

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "lerp-globalshortcuts"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            FocusScope {
                id: keyCatcher
                anchors.fill: parent
                focus: root.asking

                Keys.onPressed: event => {
                    if (root.recordingIndex >= 0) {
                        if (root.handleCapturedKey(event)) event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Escape) {
                        root.finishPrompt(false);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.finishPrompt(true);
                        event.accepted = true;
                    }
                }

                Rectangle {
                    id: dimBackdrop
                    anchors.fill: parent
                    color: "black"
                    opacity: root.asking ? 0.35 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.recordingIndex >= 0) root.recordingIndex = -1;
                            else root.finishPrompt(false);
                        }
                    }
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
                    anchors.centerIn: parent
                    width: 460
                    height: Math.min(parent.height - 96, cardColumn.implicitHeight + 44)
                    radius: 22
                    color: root.dark ? Qt.rgba(0.14, 0.14, 0.16, 0.96) : Qt.rgba(0.97, 0.97, 0.98, 0.96)
                    border.width: 1
                    border.color: root.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
                    opacity: root.asking ? 1 : 0
                    scale: root.asking ? 1.0 : (Theme.reduceMotion ? 1.0 : 0.94)

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.recordingIndex >= 0) root.recordingIndex = -1;
                        }
                    }

                    Column {
                        id: cardColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 24
                        anchors.rightMargin: 24
                        spacing: 14

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 56
                            height: 56
                            radius: 14
                            color: root.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
                            border.width: 1
                            border.color: root.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)

                            Image {
                                id: appIconImg
                                anchors.centerIn: parent
                                width: 36
                                height: 36
                                sourceSize: Qt.size(72, 72)
                                smooth: true
                                source: root.promptIcon !== "" ? Quickshell.iconPath(root.promptIcon, true) : ""
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !appIconImg.visible
                                text: "⌘"
                                font.family: Theme.fontFamily
                                font.pixelSize: 26
                                font.weight: Font.Medium
                                color: root.dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.78)
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 5

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: root.promptMode === "remote"
                                    ? root.promptAppName + " " + I18n.tr("wants to control your keyboard")
                                    : root.promptAppName + " " + I18n.tr("wants to configure global shortcuts")
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                color: root.dark ? Qt.rgba(1, 1, 1, 0.94) : Qt.rgba(0, 0, 0, 0.88)
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: root.promptMode === "remote"
                                    ? I18n.tr("Allow this application to type or send keyboard shortcuts on your behalf.")
                                    : I18n.tr("Click a shortcut and press a key combination to bind it, or leave blank to keep unbound.")
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: root.dark ? Qt.rgba(1, 1, 1, 0.56) : Qt.rgba(0, 0, 0, 0.54)
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 40
                            radius: 12
                            visible: root.promptMode === "remote" && root.remoteCanRemember
                            color: root.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.045)
                            border.width: 1
                            border.color: root.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("Remember this permission")
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: root.dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.84)
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                height: 22
                                radius: 11
                                color: root.remoteRemember
                                    ? Theme.accent
                                    : (root.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.18))

                                Behavior on color { ColorAnimation { duration: Theme.fast } }

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.remoteRemember ? parent.width - width - 2 : 2
                                    color: "white"

                                    Behavior on x { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.remoteRemember = !root.remoteRemember
                            }
                        }

                        Flickable {
                            id: listFlick
                            visible: root.promptMode === "shortcuts"
                            width: parent.width
                            height: visible ? Math.min(300, rowsCol.implicitHeight) : 0
                            contentHeight: rowsCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Column {
                                id: rowsCol
                                width: listFlick.width
                                spacing: 8

                                Repeater {
                                    model: root.promptShortcuts

                                    Rectangle {
                                        id: rowBox
                                        required property var modelData
                                        required property int index

                                        readonly property bool isRec: root.recordingIndex === index
                                        readonly property string disp: root.formatDisplay(modelData.trigger)

                                        width: rowsCol.width
                                        height: Math.max(48, labelCol.implicitHeight + 18)
                                        radius: 12
                                        color: root.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.045)
                                        border.width: 1
                                        border.color: isRec
                                            ? Theme.accent
                                            : (root.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07))

                                        Column {
                                            id: labelCol
                                            anchors.left: parent.left
                                            anchors.right: controlsRow.left
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2

                                            Text {
                                                width: parent.width
                                                text: rowBox.modelData.description
                                                elide: Text.ElideRight
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.Medium
                                                color: root.dark ? Qt.rgba(1, 1, 1, 0.90) : Qt.rgba(0, 0, 0, 0.85)
                                            }

                                            Text {
                                                width: parent.width
                                                visible: rowBox.modelData.id !== "" && rowBox.modelData.id !== rowBox.modelData.description
                                                text: rowBox.modelData.id
                                                elide: Text.ElideRight
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                color: root.dark ? Qt.rgba(1, 1, 1, 0.42) : Qt.rgba(0, 0, 0, 0.42)
                                            }
                                        }

                                        Row {
                                            id: controlsRow
                                            anchors.right: parent.right
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 6

                                            Rectangle {
                                                width: Math.max(92, keyText.implicitWidth + 22)
                                                height: 28
                                                radius: 8
                                                color: rowBox.isRec
                                                    ? Theme.accent
                                                    : (pillMouse.containsMouse
                                                        ? (root.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.11))
                                                        : (root.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)))
                                                border.width: 1
                                                border.color: rowBox.isRec
                                                    ? Qt.rgba(1, 1, 1, 0.30)
                                                    : (root.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09))

                                                Behavior on color { ColorAnimation { duration: Theme.fast } }

                                                Text {
                                                    id: keyText
                                                    anchors.centerIn: parent
                                                    text: rowBox.isRec
                                                        ? I18n.tr("Press keys…")
                                                        : (rowBox.disp !== "" ? rowBox.disp : I18n.tr("Not Set"))
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: rowBox.isRec || rowBox.disp !== "" ? Font.Medium : Font.Normal
                                                    color: rowBox.isRec
                                                        ? "white"
                                                        : (rowBox.disp !== ""
                                                            ? (root.dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.85))
                                                            : (root.dark ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.42)))
                                                }

                                                MouseArea {
                                                    id: pillMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.recordingIndex = rowBox.isRec ? -1 : rowBox.index;
                                                        keyCatcher.forceActiveFocus();
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                width: 24
                                                height: 24
                                                anchors.verticalCenter: parent.verticalCenter
                                                radius: 12
                                                visible: !rowBox.isRec && rowBox.disp !== ""
                                                color: clearMouse.containsMouse
                                                    ? (root.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12))
                                                    : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "×"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                    color: root.dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.55)
                                                }

                                                MouseArea {
                                                    id: clearMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.updateShortcutTrigger(rowBox.index, "");
                                                        keyCatcher.forceActiveFocus();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            visible: root.promptMode === "shortcuts" && root.hasDuplicateTrigger
                            horizontalAlignment: Text.AlignHCenter
                            text: I18n.tr("Two shortcuts use the same key combination.")
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: "#FF9F0A"
                        }

                        Row {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 36
                                radius: 10
                                color: cancelMouse.containsMouse
                                    ? (root.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10))
                                    : (root.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.06))
                                border.width: 1
                                border.color: root.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)

                                Behavior on color { ColorAnimation { duration: Theme.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.promptMode === "remote" ? I18n.tr("Deny") : I18n.tr("Cancel")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: root.dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.82)
                                }

                                MouseArea {
                                    id: cancelMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.finishPrompt(false)
                                }
                            }

                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 36
                                radius: 10
                                color: saveMouse.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent

                                Behavior on color { ColorAnimation { duration: Theme.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.promptMode === "remote" ? I18n.tr("Allow") : I18n.tr("Save")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: "white"
                                }

                                MouseArea {
                                    id: saveMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.finishPrompt(true)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
