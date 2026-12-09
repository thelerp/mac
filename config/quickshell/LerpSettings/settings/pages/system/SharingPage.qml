import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Sharing")
    description: I18n.tr("Computer name, local hostname and network sharing services.")
    helpUrl: "https://wiki.archlinux.org/title/OpenSSH"

    property bool systemdOk: false
    property bool busy: false
    property string pendingOp: ""
    property string prettyHost: ""
    property string staticHost: ""
    property string userName: ""
    property string localIp: ""
    property bool sshInstalled: false
    property bool sshActive: false
    property string sshUnit: ""
    property bool smbInstalled: false
    property bool smbActive: false
    property string smbUnit: ""
    property bool mdnsActive: false
    property string shareError: ""

    property string draftPretty: ""
    property string draftStatic: ""

    function applySharing(data) {
        var info = data || ({});
        page.systemdOk = info.systemdOk === true;
        page.prettyHost = info.prettyHostname || info.pretty || "";
        page.staticHost = info.staticHostname || info.hostname || "";
        page.userName = info.user || "";
        page.localIp = info.ip || "";
        page.sshInstalled = info.sshInstalled === true;
        page.sshActive = info.sshActive === true;
        page.sshUnit = info.sshUnit || "";
        page.smbInstalled = info.smbInstalled === true;
        page.smbActive = info.smbActive === true;
        page.smbUnit = info.smbUnit || "";
        page.mdnsActive = info.mdnsActive === true;
    }

    function refresh() {
        SystemdBridge.refreshSharing();
    }

    function toggleService(which, on) {
        var unit = which === "ssh" ? page.sshUnit : page.smbUnit;
        if (!page.systemdOk || page.busy || unit === "") return;
        page.shareError = "";
        page.busy = true;
        page.pendingOp = "setUnitEnabled";
        SystemdBridge.setUnitEnabled(unit, on, true);
    }

    function applyHostname() {
        if (!page.systemdOk || page.busy) return;
        var st = page.draftStatic.trim().replace(/[^A-Za-z0-9-]/g, "-").replace(/^-+|-+$/g, "");
        var pr = page.draftPretty.trim();
        if (st === "" && pr === "") return;
        page.shareError = "";
        page.busy = true;
        page.pendingOp = "setHostname";
        SystemdBridge.setHostname(st, pr);
    }

    Component.onCompleted: page.refresh()
    Component.onDestruction: SystemdBridge.cancelPending()

    Connections {
        target: SystemdBridge
        function onSharingReady(info) {
            page.applySharing(info);
        }
        function onHostnameChanged() {
            page.refresh();
        }
        function onUnitChanged(unit) {
            if (!unit || unit === "" || unit === page.sshUnit || unit === page.smbUnit || unit === "avahi-daemon.service")
                page.refresh();
        }
        function onOperationFinished(op, ok, error) {
            if (op !== "setUnitEnabled" && op !== "setHostname") return;
            if (!page.busy || (page.pendingOp !== "" && page.pendingOp !== op)) return;
            page.busy = false;
            page.pendingOp = "";
            if (ok) {
                page.shareError = "";
            } else {
                page.shareError = (error && error !== "")
                    ? error
                    : (op === "setHostname"
                       ? I18n.tr("Could not update the hostname.")
                       : I18n.tr("Could not change the service state."));
            }
            page.refresh();
        }
    }

    Card {
        Field {
            title: I18n.tr("Remote Login")
            subtitle: !page.sshInstalled
                      ? I18n.tr("OpenSSH server (sshd.service) is not installed.")
                      : (!page.systemdOk
                         ? I18n.tr("systemd is unavailable in this session.")
                         : (page.sshActive
                            ? "ssh " + page.userName + "@" + (page.localIp !== "" ? page.localIp : (page.staticHost + ".local"))
                            : I18n.tr("Allow remote SSH connections to this computer.")))
            leading: Glyph {
                width: 24; height: 24; radius: 6
                wg: "share"
                c1: Theme.colors.ctrlSel; c2: Theme.colors.surfaceHigh
            }
            enabled: page.sshInstalled && page.systemdOk && !page.busy
            Row {
                spacing: 8
                Toggle {
                    checked: page.sshActive
                    anchors.verticalCenter: parent.verticalCenter
                    onToggled: v => page.toggleService("ssh", v)
                }
                InfoButton {
                    visible: page.sshInstalled
                    label: I18n.tr("Remote Login details")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: sshSheet.open()
                }
            }
        }

        Field {
            title: I18n.tr("File Sharing")
            subtitle: !page.smbInstalled
                      ? I18n.tr("Samba (smb.service) is not installed.")
                      : (!page.systemdOk
                         ? I18n.tr("systemd is unavailable in this session.")
                         : (page.smbActive
                            ? I18n.tr("SMB file sharing is active on the local network.")
                            : I18n.tr("Share folders with other computers using SMB.")))
            leading: Glyph {
                width: 24; height: 24; radius: 6
                wg: "storage"
                c1: Theme.colors.ctrlSel; c2: Theme.colors.surfaceHigh
            }
            enabled: page.smbInstalled && page.systemdOk && !page.busy
            Toggle {
                checked: page.smbActive
                onToggled: v => page.toggleService("smb", v)
            }
        }
    }

    Section {
        footer: page.shareError !== "" ? page.shareError
                : (page.mdnsActive
                   ? I18n.tr("Computers on your local network can access your computer at: ") + page.staticHost + ".local"
                   : (page.localIp !== ""
                      ? I18n.tr("Local network IP address: ") + page.localIp
                      : I18n.tr("Install and enable avahi-daemon for .local mDNS discovery.")))

        Field {
            title: I18n.tr("Computer Name")
            Row {
                spacing: 8
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.prettyHost !== "" ? page.prettyHost : "\u2014"
                    font.pixelSize: Theme.type.body
                    anchors.verticalCenter: parent.verticalCenter
                }
                Button {
                    enabled: page.systemdOk && !page.busy
                    text: I18n.tr("Edit\u2026")
                    onClicked: {
                        page.draftPretty = page.prettyHost;
                        page.draftStatic = page.staticHost;
                        hostSheet.open();
                    }
                }
            }
        }
        Field {
            title: I18n.tr("Local hostname")
            Label {
                width: implicitWidth
                secondary: true
                text: page.staticHost !== "" ? page.staticHost + ".local" : "\u2014"
                font.pixelSize: Theme.type.body
            }
        }
    }

    Sheet {
        id: hostSheet
        title: I18n.tr("Local Hostname")
        primaryText: I18n.tr("OK")
        secondaryText: I18n.tr("Cancel")
        onAccepted: page.applyHostname()

        Card {
            Field {
                title: I18n.tr("Computer Name")
                TextField {
                    width: 220
                    text: page.draftPretty
                    placeholder: I18n.tr("Friendly computer name")
                    onTextChanged: page.draftPretty = text
                }
            }
            Field {
                title: I18n.tr("Local hostname")
                subtitle: I18n.tr("Letters, digits and hyphens only")
                TextField {
                    width: 220
                    text: page.draftStatic
                    placeholder: "hostname"
                    onTextChanged: page.draftStatic = text
                }
            }
        }
    }

    Sheet {
        id: sshSheet
        title: I18n.tr("Remote Login")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Status")
                Tag {
                    text: page.sshActive ? I18n.tr("Active") : I18n.tr("Inactive")
                    variant: page.sshActive ? "success" : "neutral"
                }
            }
            Field {
                title: I18n.tr("Service Unit")
                Label {
                    width: implicitWidth
                    secondary: true
                    text: page.sshUnit !== "" ? page.sshUnit : "\u2014"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("SSH Command")
                Label {
                    width: implicitWidth
                    secondary: false
                    text: "ssh " + page.userName + "@" + (page.localIp !== "" ? page.localIp : page.staticHost)
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }
}
