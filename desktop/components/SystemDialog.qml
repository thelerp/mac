pragma ComponentBehavior: Bound
// Native Lerp compositor system dialog (permissions, plugin confirmation, ANR,
// Safe Mode) bridged from bin/lerp-dialog via PortalBridge.
import QtQuick
import Quickshell
import Quickshell.Io
import UI
import Lerp.Core
import Lerp.Core.I18n

Scope {
    id: root

    property bool open: false
    property var current: null
    property var queue: []

    readonly property string kind: current ? String(current.kind || "") : ""
    readonly property string appName: current ? String(current.app || "") : ""
    readonly property string titleText: current ? String(current.title || "") : ""
    readonly property string bodyText: current ? String(current.text || "") : ""
    readonly property string hintText: current ? String(current.hint || "") : ""
    readonly property var buttons: current && Array.isArray(current.buttons) ? current.buttons : []
    readonly property int primaryIndex: computePrimaryIndex(buttons)

    readonly property string glyphKind: {
        if (kind === "anr") return "power";
        if (kind === "safemode" || kind === "permission") return "shield";
        return "about";
    }

    readonly property color glyphTop: {
        if (kind === "anr") return Theme.colors.danger;
        if (kind === "safemode") return Theme.colors.warn;
        return Theme.glyph.c1;
    }

    readonly property color glyphBottom: {
        if (kind === "anr") return Qt.darker(Theme.colors.danger, 1.25);
        if (kind === "safemode") return Qt.darker(Theme.colors.warn, 1.25);
        return Theme.glyph.c2;
    }

    function normalizePrompt(msg) {
        var rawButtons = (msg && Array.isArray(msg.buttons)) ? msg.buttons : [];
        var cleanButtons = [];
        for (var i = 0; i < rawButtons.length; i++) {
            var lbl = String(rawButtons[i] || "").trim();
            if (lbl !== "") cleanButtons.push(lbl);
        }
        if (cleanButtons.length === 0)
            cleanButtons = [I18n.tr("Cancel"), I18n.tr("OK")];

        var title = String(msg && msg.title ? msg.title : "").trim();
        if (title === "") title = I18n.tr("System Prompt");

        return {
            requestId: String(msg && msg.requestId ? msg.requestId : ""),
            kind: String(msg && msg.kind ? msg.kind : "").trim().toLowerCase(),
            app: String(msg && msg.app ? msg.app : "").trim(),
            title: title,
            text: String(msg && msg.text ? msg.text : ""),
            hint: String(msg && msg.hint ? msg.hint : "").trim(),
            buttons: cleanButtons
        };
    }

    function isDestructiveLabel(label) {
        var s = String(label || "").trim().toLowerCase();
        return s === "terminate" || s === "kill" || s === "force quit"
            || s === "delete" || s === "destroy" || s === "remove";
    }

    function isSecondaryLabel(label) {
        var s = String(label || "").trim().toLowerCase();
        return s === "deny" || s === "cancel" || s === "no" || s === "wait"
            || s === "close" || s === "dismiss" || s === "reject" || s === "block";
    }

    function isPrimaryLabel(label) {
        var s = String(label || "").trim().toLowerCase();
        return s === "allow" || s === "allow once" || s === "allow always"
            || s === "ok" || s === "accept" || s === "confirm" || s === "yes"
            || s === "continue" || s === "grant" || s === "enable"
            || s === "open" || s === "save";
    }

    function computePrimaryIndex(list) {
        if (!Array.isArray(list) || list.length === 0) return -1;
        for (var i = 0; i < list.length; i++) {
            if (isPrimaryLabel(list[i])) return i;
        }
        if (list.length === 1 && !isDestructiveLabel(list[0]))
            return 0;
        for (var j = list.length - 1; j >= 0; j--) {
            if (!isSecondaryLabel(list[j]) && !isDestructiveLabel(list[j]))
                return j;
        }
        return -1;
    }

    function buttonVariant(label, idx) {
        if (isDestructiveLabel(label)) return "destructive";
        if (idx === primaryIndex) return "primary";
        return "secondary";
    }

    function enqueuePrompt(msg) {
        var item = normalizePrompt(msg);
        if (!open && !current) {
            current = item;
            open = true;
            return;
        }
        if (item.requestId !== "" && current && current.requestId === item.requestId) {
            current = item;
            open = true;
            return;
        }
        var nextQueue = queue.slice();
        if (item.requestId !== "") {
            for (var i = 0; i < nextQueue.length; i++) {
                if (nextQueue[i].requestId === item.requestId) {
                    nextQueue[i] = item;
                    queue = nextQueue;
                    return;
                }
            }
        }
        if (nextQueue.length >= 32) {
            var dropped = nextQueue.shift();
            if (dropped && dropped.requestId !== "")
                PortalBridge.sendDialogResult(dropped.requestId, "");
        }
        nextQueue.push(item);
        queue = nextQueue;
    }

    function advanceQueue() {
        if (queue.length > 0) {
            var nextQueue = queue.slice();
            var nextItem = nextQueue.shift();
            queue = nextQueue;
            current = nextItem;
            open = true;
        } else {
            open = false;
            current = null;
        }
    }

    function finish(chosenButton) {
        if (!open && !current) return;
        var req = current ? String(current.requestId || "") : "";
        var choice = String(chosenButton || "");
        if (req !== "")
            PortalBridge.sendDialogResult(req, choice);
        advanceQueue();
    }

    function triggerPrimary() {
        if (primaryIndex >= 0 && primaryIndex < buttons.length)
            finish(buttons[primaryIndex]);
    }

    function closeByRequestId(reqId) {
        if (reqId === "") return;
        if (current && current.requestId === reqId) {
            advanceQueue();
            return;
        }
        var nextQueue = [];
        var changed = false;
        for (var i = 0; i < queue.length; i++) {
            if (queue[i].requestId === reqId) {
                changed = true;
            } else {
                nextQueue.push(queue[i]);
            }
        }
        if (changed) queue = nextQueue;
    }

    Connections {
        target: PortalBridge
        function onDialogPromptRequested(msg) { root.enqueuePrompt(msg); }
        function onPromptClosed(reqId) { root.closeByRequestId(reqId); }
    }

    IpcHandler {
        target: "systemdialog"
        function open(): void {
            root.enqueuePrompt({
                requestId: "",
                kind: "permission",
                app: "obs-studio",
                title: "Screen Capture Permission",
                text: "obs-studio is requesting permission to capture your screen.",
                hint: "You can change this later in System Settings.",
                buttons: ["Deny", "Allow once", "Allow"]
            });
        }
        function close(): void { root.finish(""); }
    }

    DeferredLoader {
        wantOpen: root.open

        SystemModal {
            open: root.open
            modalWidth: 460
            modalMaxHeight: 480
            contentHeight: mainCol.implicitHeight
            accessibleName: root.titleText !== "" ? root.titleText : I18n.tr("System Prompt")
            acceptOnEnter: root.primaryIndex >= 0 && root.kind !== "permission"
            onDismissed: root.finish("")
            onAccepted: root.triggerPrimary()

            Column {
                id: mainCol
                width: parent.width
                spacing: 0

                Column {
                    width: parent.width
                    padding: 20
                    spacing: 14

                    Row {
                        width: parent.width - 40
                        spacing: 12

                        Glyph {
                            width: 40
                            height: 40
                            kind: root.glyphKind
                            c1: root.glyphTop
                            c2: root.glyphBottom
                        }

                        Column {
                            width: parent.width - 52
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Label {
                                title: true
                                leftPadding: 0
                                width: parent.width
                                text: root.titleText
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                            }

                            Label {
                                visible: root.appName !== ""
                                leftPadding: 0
                                width: parent.width
                                text: root.appName
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Flickable {
                        id: bodyScroll
                        visible: root.bodyText !== ""
                        width: parent.width - 40
                        height: Math.min(220, bodyLbl.implicitHeight)
                        clip: true
                        contentHeight: bodyLbl.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Connections {
                            target: root
                            function onCurrentChanged() { bodyScroll.contentY = 0; }
                        }

                        Label {
                            id: bodyLbl
                            secondary: false
                            leftPadding: 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            font.pixelSize: Theme.type.body
                            text: root.bodyText
                            textFormat: Text.PlainText
                        }
                    }

                    Label {
                        visible: root.hintText !== ""
                        leftPadding: 0
                        width: parent.width - 40
                        wrapMode: Text.WordWrap
                        font.pixelSize: Theme.type.small
                        color: Theme.colors.text2
                        text: root.hintText
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.08)
                }

                Item {
                    width: parent.width
                    height: Math.max(58, btnFlow.implicitHeight + 24)

                    Flow {
                        id: btnFlow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        anchors.verticalCenter: parent.verticalCenter
                        layoutDirection: Qt.RightToLeft
                        spacing: 8

                        Repeater {
                            model: root.buttons.slice().reverse()
                            delegate: DialogButton {
                                required property string modelData
                                required property int index
                                readonly property int origIndex: root.buttons.length - 1 - index
                                text: modelData
                                variant: root.buttonVariant(modelData, origIndex)
                                onClicked: root.finish(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
