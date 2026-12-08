// Encrypted volume unlock (LUKS) and safe-eject busy dialog.
import QtQuick
import Quickshell
import UI
import LerpCore
import LerpCore.I18n

Scope {
    id: root

    property bool rememberPassphrase: true
    property bool mountReadOnly: false

    readonly property bool isBusyMode: StorageService.mode === "busy"

    function submit() {
        if (isBusyMode || StorageService.busy) return;
        var pw = passField.text;
        passField.text = "";
        StorageService.submitPassphrase(pw, rememberPassphrase, mountReadOnly);
    }

    function syncOpenFocus() {
        passField.text = "";
        if (StorageService.open && !root.isBusyMode) {
            Qt.callLater(function () {
                if (StorageService.open && !root.isBusyMode && passField) passField.focusInput();
            });
        }
    }

    Component.onCompleted: if (StorageService.open) syncOpenFocus()

    Connections {
        target: StorageService
        function onOpenChanged() { root.syncOpenFocus(); }
        function onUnlockFailed() {
            passField.text = "";
            modal.shake();
            passField.focusInput();
        }
    }

    SystemModal {
        id: modal
        open: StorageService.open
        modalWidth: 320
        modalMaxHeight: 420
        contentHeight: root.isBusyMode ? busyCol.implicitHeight : unlockCol.implicitHeight
        accessibleName: root.isBusyMode ? I18n.tr("Volume Is In Use") : I18n.tr("Unlock Volume")
        acceptOnEnter: !root.isBusyMode
        onDismissed: StorageService.close()
        onAccepted: root.submit()

        // Mode A: LUKS Passphrase Prompt
        Column {
            id: unlockCol
            visible: !root.isBusyMode
            width: parent.width
            padding: 22
            spacing: 12

            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48
                height: 48
                kind: "lockscreen"
            }

            Column {
                width: parent.width - 44
                spacing: 3
                Label {
                    title: true
                    leftPadding: 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: I18n.tr("Unlock") + " “" + StorageService.label + "”"
                }
                Label {
                    leftPadding: 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: (StorageService.sizeText !== "" ? StorageService.sizeText + " · " : "")
                        + StorageService.fsType
                        + (StorageService.device !== "" ? " · " + StorageService.device : "")
                }
            }

            TextField {
                id: passField
                width: parent.width - 44
                height: 36
                placeholder: I18n.tr("Enter passphrase")
                echoMode: TextInput.Password
                enabled: !StorageService.busy
                onAccepted: root.submit()
                onEscapePressed: StorageService.close()
            }

            Label {
                visible: StorageService.errorText !== ""
                leftPadding: 0
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                color: Theme.colors.danger
                text: StorageService.errorText
            }

            Column {
                width: parent.width - 44
                spacing: 6
                Checkbox {
                    text: I18n.tr("Remember passphrase in keyring")
                    checked: root.rememberPassphrase
                    enabled: !StorageService.busy
                    onToggled: v => root.rememberPassphrase = v
                }
                Checkbox {
                    text: I18n.tr("Mount read-only")
                    checked: root.mountReadOnly
                    enabled: !StorageService.busy
                    onToggled: v => root.mountReadOnly = v
                }
            }

            Row {
                width: parent.width - 44
                spacing: 10
                topPadding: 4

                DialogButton {
                    width: (parent.width - 10) / 2
                    text: I18n.tr("Cancel")
                    enabled: !StorageService.busy
                    onClicked: StorageService.close()
                }
                DialogButton {
                    width: (parent.width - 10) / 2
                    variant: "primary"
                    text: StorageService.busy ? I18n.tr("Unlocking…") : I18n.tr("Unlock")
                    enabled: !StorageService.busy
                    onClicked: root.submit()
                }
            }
        }

        // Mode B: Safe Eject Busy Alert
        Column {
            id: busyCol
            visible: root.isBusyMode
            width: parent.width
            padding: 22
            spacing: 12

            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48
                height: 48
                kind: "storage"
            }

            Label {
                title: true
                leftPadding: 0
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                text: "“" + StorageService.label + "” " + I18n.tr("is currently in use")
            }

            Label {
                leftPadding: 0
                width: parent.width - 44
                horizontalAlignment: Text.AlignHCenter
                text: StorageService.blockingApps.length > 0
                    ? I18n.tr("Close these apps before ejecting:") + " " + StorageService.blockingApps.join(", ")
                    : (StorageService.errorText || I18n.tr("Close open files on this volume and try again."))
            }

            Row {
                width: parent.width - 44
                spacing: 10
                topPadding: 6

                DialogButton {
                    width: (parent.width - 10) / 2
                    text: I18n.tr("Try Again")
                    enabled: !StorageService.busy
                    onClicked: StorageService.ejectDevice(StorageService.device, false)
                }
                DialogButton {
                    width: (parent.width - 10) / 2
                    variant: "destructive"
                    text: I18n.tr("Force Eject")
                    enabled: !StorageService.busy
                    onClicked: StorageService.ejectDevice(StorageService.device, true)
                }
            }
        }
    }
}
