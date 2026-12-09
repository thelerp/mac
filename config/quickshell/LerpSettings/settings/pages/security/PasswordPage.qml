import QtQuick
import UI
import Quickshell
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Fingerprint & Password")
    description: I18n.tr("Login password and fingerprint authentication.")
    helpLabel: I18n.tr("Fingerprint & Password Help")

    property bool loaded: false
    property string passwdStatus: "set"
    property bool pamEnabled: false
    property bool fprintdInstalled: false
    property bool hasReader: false
    property string readerName: ""
    property var fingers: []
    property string actionError: ""

    readonly property string passwordMessage: page.passwdStatus === "none"
        ? I18n.tr("No login password is set for this user.")
        : (page.passwdStatus === "locked"
           ? I18n.tr("Password login is locked for this user.")
           : I18n.tr("A login password has been set for this user."))

    function formatFinger(raw) {
        return String(raw || "").replace(/-/g, " ").replace(/\b\w/g, c => c.toUpperCase());
    }

    function removeAllFingerprints() {
        page.actionError = "";
        SecurityBridge.deleteFingerprints(Quickshell.env("USER") || "");
    }

    function applyFingerprint(info) {
        var d = info || ({});
        page.passwdStatus = String(d.passwdStatus || "set");
        page.pamEnabled = d.pamEnabled === true;
        page.fprintdInstalled = d.installed === true;
        page.hasReader = d.hasReader === true;
        page.readerName = String(d.reader || "");
        var list = d.fingers || [];
        var cleaned = [];
        for (var i = 0; i < list.length; i++) {
            var f = String(list[i] || "").trim();
            if (f !== "") cleaned.push(f);
        }
        page.fingers = cleaned;
        page.loaded = true;
    }

    function refreshInfo() {
        SecurityBridge.refreshFingerprint();
    }

    Component.onCompleted: page.refreshInfo()
    Component.onDestruction: SecurityBridge.cancelPending()

    Connections {
        target: SecurityBridge
        function onFingerprintReady(info) { page.applyFingerprint(info); }
        function onFingerprintChanged() { page.refreshInfo(); }
        function onOperationFinished(op, ok, error) {
            if (op !== "deleteFingerprints") return;
            if (!ok) {
                var detail = String(error || "").trim();
                page.actionError = detail !== "" ? detail : I18n.tr("Could not remove enrolled fingerprints.");
                page.refreshInfo();
            }
        }
    }

    Section {
        title: I18n.tr("Password")

        Field {
            title: page.passwordMessage
            Button {
                text: I18n.tr("Change\u2026")
                onClicked: if (page.ctx) page.ctx.openTerminal("passwd")
            }
        }
    }

    Label {
        header: true
        topPadding: 20
        text: I18n.tr("Fingerprints")
    }
    Label {
        width: parent.width
        text: I18n.tr("Fingerprints let you unlock your computer and authenticate system prompts using fprintd.")
    }

    Item {
        visible: page.fprintdInstalled && page.hasReader
        width: parent.width
        height: 86
        Row {
            anchors.centerIn: parent
            spacing: 28
            Repeater {
                model: page.fingers
                delegate: Column {
                    required property var modelData
                    spacing: 6
                    IconButton {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: "large"
                        tip: page.formatFinger(modelData)
                        onClicked: removeSheet.open()
                        WGlyph {
                            width: 24; height: 24
                            kind: "fingerprint"
                            color: Theme.colors.danger
                        }
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: implicitWidth
                        text: page.formatFinger(modelData)
                        font.pixelSize: Theme.type.footnote
                        color: Theme.colors.text
                    }
                }
            }
            Column {
                spacing: 6
                IconButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: "large"
                    tip: I18n.tr("Add Fingerprint")
                    onClicked: if (page.ctx) page.ctx.openTerminal("fprintd-enroll")
                    Label {
                        width: implicitWidth
                        text: "+"
                        font.pixelSize: 20
                        color: Theme.colors.text
                    }
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: implicitWidth
                    text: I18n.tr("Add Fingerprint")
                    font.pixelSize: Theme.type.footnote
                    color: Theme.colors.text
                }
            }
        }
    }

    Card {
        Field {
            visible: !page.loaded
            title: I18n.tr("Checking fingerprint hardware\u2026")
        }
        Field {
            visible: page.loaded && !page.fprintdInstalled
            title: I18n.tr("Fingerprint service not installed")
            subtitle: I18n.tr("Install fprintd to enrol and manage fingerprints for login and authentication.")
            leading: Glyph {
                width: 24; height: 24
                wg: "fingerprint"
                c1: page.route ? page.route.c1 : Theme.colors.danger
                c2: page.route ? page.route.c2 : Theme.colors.danger
            }
        }
        Field {
            visible: page.loaded && page.fprintdInstalled && !page.hasReader
            title: I18n.tr("No fingerprint reader detected")
            subtitle: I18n.tr("No supported fingerprint sensor was found by fprintd.")
            leading: Glyph {
                width: 24; height: 24
                wg: "fingerprint"
                c1: page.route ? page.route.c1 : Theme.colors.danger
                c2: page.route ? page.route.c2 : Theme.colors.danger
            }
            Button {
                text: I18n.tr("Refresh")
                onClicked: page.refreshInfo()
            }
        }
        Field {
            visible: page.loaded && page.fprintdInstalled && page.hasReader
            title: I18n.tr("Fingerprint reader")
            subtitle: page.readerName !== "" ? page.readerName : I18n.tr("Ready")
            leading: Glyph {
                width: 24; height: 24
                wg: "fingerprint"
                c1: page.route ? page.route.c1 : Theme.colors.danger
                c2: page.route ? page.route.c2 : Theme.colors.danger
            }
            Row {
                spacing: 8
                Button {
                    text: I18n.tr("Refresh")
                    onClicked: page.refreshInfo()
                }
                Button {
                    text: I18n.tr("Add Fingerprint\u2026")
                    onClicked: if (page.ctx) page.ctx.openTerminal("fprintd-enroll")
                }
            }
        }
        Field {
            visible: page.loaded && page.fprintdInstalled && page.hasReader && page.fingers.length > 0
            title: I18n.tr("Enrolled fingerprints")
            subtitle: page.fingers.length === 1
                      ? I18n.tr("1 fingerprint enrolled")
                      : page.fingers.length + I18n.tr(" fingerprints enrolled")
            Button {
                text: I18n.tr("Remove All\u2026")
                variant: "destructive"
                onClicked: removeSheet.open()
            }
        }
        Field {
            visible: page.loaded
            title: I18n.tr("PAM fingerprint authentication")
            subtitle: page.pamEnabled
                      ? I18n.tr("pam_fprintd is configured in /etc/pam.d for login and sudo")
                      : I18n.tr("pam_fprintd is not configured in /etc/pam.d")
            Label {
                width: implicitWidth
                text: page.pamEnabled ? I18n.tr("Enabled") : I18n.tr("Off")
                color: page.pamEnabled ? Theme.colors.ok : Theme.colors.text2
            }
        }
    }

    Label {
        visible: page.actionError !== ""
        width: parent.width
        text: page.actionError
        color: Theme.colors.danger
    }

    Sheet {
        id: removeSheet
        title: I18n.tr("Remove Enrolled Fingerprints")
        primaryText: I18n.tr("Remove All")
        primaryVariant: "destructive"
        secondaryText: I18n.tr("Cancel")
        onAccepted: page.removeAllFingerprints()

        Label {
            width: parent.width
            text: I18n.tr("fprintd-delete removes all enrolled fingerprints for this account. You will need your login password until you enrol a new fingerprint.")
        }
    }
}
