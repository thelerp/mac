import QtQuick
import UI
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Sharing")
    description: I18n.tr("Computer name, local hostname and network sharing services.")
    helpUrl: "https://wiki.archlinux.org/title/OpenSSH"

    readonly property string sharingScript: Paths.asset("sharing-info.sh")

    property bool systemdOk: false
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

    function refresh() { sharingQuery.running = true; }

    function toggleService(which, on) {
        var unit = which === "ssh" ? page.sshUnit : page.smbUnit;
        if (!page.systemdOk || unit === "") return;
        page.shareError = "";
        svcProc.command = ["pkexec", "systemctl", on ? "enable" : "disable", "--now", unit];
        svcProc.running = true;
    }

    function applyHostname() {
        if (!page.systemdOk) return;
        var st = page.draftStatic.trim().replace(/[^A-Za-z0-9-]/g, "-").replace(/^-+|-+$/g, "");
        var pr = page.draftPretty.trim();
        if (st === "" && pr === "") return;
        page.shareError = "";
        hostProc.command = ["pkexec", "sh", "-c",
            "if [ -n \"$1\" ]; then hostnamectl set-hostname --static -- \"$1\" || exit 1; fi; "
            + "if [ -n \"$2\" ]; then hostnamectl set-hostname --pretty -- \"$2\" || exit 1; fi",
            "_", st, pr];
        hostProc.running = true;
    }

    function parseSharing(text) {
        var kv = Helpers.parseKeyValues(text);
        if ("systemd_ok" in kv) page.systemdOk = kv.systemd_ok === "1";
        if ("pretty" in kv) page.prettyHost = kv.pretty;
        if ("hostname" in kv) page.staticHost = kv.hostname;
        if ("user" in kv) page.userName = kv.user;
        if ("ip" in kv) page.localIp = kv.ip;
        if ("ssh_installed" in kv) page.sshInstalled = kv.ssh_installed === "1";
        if ("ssh_active" in kv) page.sshActive = kv.ssh_active === "1";
        if ("ssh_unit" in kv) page.sshUnit = kv.ssh_unit;
        if ("smb_installed" in kv) page.smbInstalled = kv.smb_installed === "1";
        if ("smb_active" in kv) page.smbActive = kv.smb_active === "1";
        if ("smb_unit" in kv) page.smbUnit = kv.smb_unit;
        if ("mdns_active" in kv) page.mdnsActive = kv.mdns_active === "1";
    }

    Component.onCompleted: page.refresh()

    Process {
        id: sharingQuery
        command: ["sh", page.sharingScript]
        stdout: StdioCollector { onStreamFinished: page.parseSharing(text) }
    }

    Process {
        id: svcProc
        command: []
        stderr: StdioCollector { onStreamFinished: if (String(text || "").trim() !== "") page.shareError = String(text || "").trim() }
        onExited: (code, status) => {
            if (code !== 0 && page.shareError === "")
                page.shareError = I18n.tr("Could not change the service state.");
            page.refresh();
        }
    }

    Process {
        id: hostProc
        command: []
        stderr: StdioCollector { onStreamFinished: if (String(text || "").trim() !== "") page.shareError = String(text || "").trim() }
        onExited: (code, status) => {
            if (code !== 0 && page.shareError === "")
                page.shareError = I18n.tr("Could not update the hostname.");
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
            enabled: page.sshInstalled && page.systemdOk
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
            enabled: page.smbInstalled && page.systemdOk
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
                    enabled: page.systemdOk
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
