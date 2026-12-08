import QtQuick
import UI
import Quickshell
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("VPN")
    description: I18n.tr("VPN configurations and their connection state.")
    helpUrl: "https://wiki.archlinux.org/title/NetworkManager#VPN_support"
    footerLeft: [
        Button {
            text: I18n.tr("About VPNs & Privacy…")
            onClicked: aboutSheet.open()
        }
    ]
    footerRight: [
        PullDownButton {
            glyph: "plus"
            variant: "pill"
            label: I18n.tr("Add VPN Configuration")
            enabled: !page.importing
            model: [
                I18n.tr("Import WireGuard Configuration (.conf)…"),
                I18n.tr("Import OpenVPN Configuration (.ovpn)…"),
                "-",
                I18n.tr("Open NetworkManager Editor…"),
                I18n.tr("Refresh")
            ]
            onActivated: idx => page.handleAddMenu(idx)
        }
    ]

    readonly property string ctlScript: Paths.asset("network-ctl.sh")

    property var vpns: []
    property string profileError: ""
    property string actionError: ""
    property string busyId: ""
    property bool importing: false

    property var selectedVpn: null
    property var vpnDetails: ({})
    property bool detailAutoconnect: false
    property bool confirmDeleteVpn: false

    function typeLabel(t) {
        if (t === "wireguard") return "WireGuard";
        if (t === "vpn") return I18n.tr("VPN");
        if (t === "tun") return I18n.tr("Tunnel");
        return String(t || I18n.tr("VPN"));
    }
    function errorWithDetail(message, stderrText) {
        var detail = String(stderrText || "").replace(/\s+/g, " ").trim();
        if (detail.length > 160) detail = detail.slice(0, 157) + "…";
        return detail === "" ? message : message + " " + detail;
    }
    function refresh() {
        if (!listProc.running) listProc.running = true;
    }
    function activate(profile, up) {
        if (!profile || page.busyId !== "" || actionProc.running) return;
        page.actionError = "";
        page.busyId = profile.name;
        actionProc.command = ["nmcli", "connection", up ? "up" : "down", "id", profile.name];
        actionProc.running = true;
    }
    function importVpn(kind) {
        if (!page.ctx || page.importing || importProc.running) return;
        page.actionError = "";
        page.importing = true;
        var filter = kind === "openvpn" ? "OpenVPN (*.ovpn) | *.ovpn"
                   : (kind === "wireguard" ? "WireGuard (*.conf) | *.conf"
                      : "VPN profiles | *.conf *.ovpn");
        var kfilter = kind === "openvpn" ? "*.ovpn"
                    : (kind === "wireguard" ? "*.conf" : "*.conf *.ovpn");
        if (!page.ctx.pickFile(I18n.tr("Import VPN configuration"), { zenity: filter, kdialog: kfilter }, function(filePath, err) {
            if (err === "nopicker") {
                page.importing = false;
                page.actionError = I18n.tr("No file picker is installed. Install zenity or kdialog to import a VPN configuration.");
                return;
            }
            if (filePath === "") {
                page.importing = false;
                return;
            }
            var t = kind || (/\.ovpn$/i.test(filePath) ? "openvpn" : "wireguard");
            importProc.command = ["nmcli", "connection", "import", "type", t, "file", filePath];
            importProc.running = true;
        }, page)) {
            page.importing = false;
        }
    }
    function openDetails(profile) {
        page.selectedVpn = profile;
        page.vpnDetails = ({});
        page.detailAutoconnect = !!profile.autoconnect;
        page.confirmDeleteVpn = false;
        detailSheet.open();
        detailProc.command = ["sh", page.ctlScript, "vpn-details", profile.name];
        detailProc.running = true;
    }
    function setDetailAutoconnect(on) {
        if (!page.selectedVpn || detailOpProc.running) return;
        page.detailAutoconnect = on;
        detailOpProc.command = ["sh", page.ctlScript, "vpn-autoconnect",
                                page.selectedVpn.name, on ? "yes" : "no"];
        detailOpProc.running = true;
    }
    function deleteSelectedVpn() {
        if (!page.selectedVpn || detailOpProc.running) return;
        if (!page.confirmDeleteVpn) { page.confirmDeleteVpn = true; return; }
        page.actionError = "";
        detailOpProc.command = ["sh", page.ctlScript, "vpn-delete", page.selectedVpn.name];
        detailOpProc.running = true;
        detailSheet.close();
    }
    function handleAddMenu(idx) {
        if (idx === 0) page.importVpn("wireguard");
        else if (idx === 1) page.importVpn("openvpn");
        else if (idx === 3) Quickshell.execDetached(["nm-connection-editor"]);
        else if (idx === 4) page.refresh();
    }

    Component.onCompleted: refresh()

    Process {
        id: listProc
        command: ["sh", page.ctlScript, "vpn-list"]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = Helpers.parseKeyValues(text, ["vpn"]);
                var rows = [];
                for (var i = 0; i < kv.vpn.length; i++) {
                    var p = kv.vpn[i].split("\t");
                    if (p.length >= 5) {
                        rows.push({
                            name: p[0],
                            type: p[1],
                            active: p[2] === "yes",
                            dev: p[3] === "--" ? "" : p[3],
                            autoconnect: p[4] === "yes"
                        });
                    }
                }
                page.vpns = rows;
            }
        }
        onExited: code => {
            if (code === 0) { page.profileError = ""; return; }
            page.vpns = [];
            page.profileError = code === 127 ? I18n.tr("NetworkManager (nmcli) is not installed.") : "";
        }
    }

    Process {
        id: actionProc
        stderr: StdioCollector { id: actionErr }
        onExited: code => {
            page.busyId = "";
            if (code !== 0)
                page.actionError = page.errorWithDetail(I18n.tr("The VPN operation failed."), actionErr.text);
            page.refresh();
        }
    }

    Process {
        id: importProc
        stderr: StdioCollector { id: importErr }
        onExited: code => {
            page.importing = false;
            if (code !== 0) {
                page.actionError = code === 127
                    ? I18n.tr("NetworkManager (nmcli) is not installed.")
                    : page.errorWithDetail(I18n.tr("The VPN configuration could not be imported."), importErr.text);
            }
            page.refresh();
        }
    }

    Process {
        id: detailProc
        stdout: StdioCollector {
            onStreamFinished: {
                var out = Helpers.parseKeyValues(text);
                page.vpnDetails = out;
                if (out.autoconnect !== undefined) page.detailAutoconnect = out.autoconnect === "yes";
            }
        }
    }

    Process {
        id: detailOpProc
        stderr: StdioCollector { id: detailOpErr }
        onExited: code => {
            if (code !== 0)
                page.actionError = page.errorWithDetail(I18n.tr("Could not update VPN configuration."), detailOpErr.text);
            page.refresh();
        }
    }

    Card {
        Repeater {
            model: page.vpns
            delegate: Field {
                required property var modelData
                highlight: page.routeProps.focus === "network.vpn"
                readonly property bool busy: page.busyId === modelData.name

                leading: Glyph {
                    width: 26; height: 26; radius: 7
                    wg: "vpn"
                    c1: Theme.glyph.c1
                    c2: Theme.glyph.c2
                }
                title: modelData.name
                subtitle: (busy ? I18n.tr("Working…")
                           : (modelData.active
                              ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Connected")
                              : "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> " + I18n.tr("Not connected")))
                          + " · " + page.typeLabel(modelData.type)
                Row {
                    spacing: 10
                    Toggle {
                        checked: modelData.active
                        enabled: page.busyId === ""
                        onToggled: v => page.activate(modelData, v)
                    }
                    InfoButton {
                        label: I18n.tr("VPN details")
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: page.openDetails(modelData)
                    }
                }
            }
        }

        Item {
            visible: page.vpns.length === 0
            width: parent.width
            height: 40
            Label {
                anchors.centerIn: parent
                width: implicitWidth
                leftPadding: 0
                text: I18n.tr("No VPN configurations")
                font.pixelSize: Theme.type.body
            }
        }
    }

    Label {
        visible: page.profileError !== ""
        text: page.profileError
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        secondary: false
    }

    Sheet {
        id: aboutSheet
        title: I18n.tr("VPNs & Privacy")
        primaryText: I18n.tr("OK")
        sheetWidth: 460

        Label {
            secondary: false
            text: I18n.tr("VPNs can be set up to control the routing of certain network traffic.")
            font.pixelSize: Theme.type.body
        }
        Label {
            text: I18n.tr("A virtual private network (VPN) is a service that can encrypt and route network traffic from your computer in a way that may hide your IP address from the websites and services you visit and interact with. Depending on your routing configuration, some local network traffic may remain outside the VPN so your computer can maintain connectivity.")
            font.pixelSize: Theme.type.body
        }
        Label {
            text: I18n.tr("You can import WireGuard (.conf) or OpenVPN (.ovpn) profiles directly from this pane using the Add (+) button, or configure additional VPN types such as IPsec/IKEv2 and L2TP through NetworkManager.")
            font.pixelSize: Theme.type.body
        }
        Label {
            text: I18n.tr("It is important that you only use a VPN service you trust. When a VPN configuration is active, your VPN provider can observe and route traffic sent through the tunnel.")
            font.pixelSize: Theme.type.body
        }
    }

    Sheet {
        id: detailSheet
        title: page.selectedVpn ? page.selectedVpn.name : I18n.tr("VPN Configuration")
        primaryText: I18n.tr("Done")
        leftText: page.confirmDeleteVpn ? I18n.tr("Confirm Remove") : I18n.tr("Remove Configuration…")
        leftVariant: "destructive"
        onLeftClicked: page.deleteSelectedVpn()

        Card {
            Field {
                title: I18n.tr("Type")
                Label {
                    width: implicitWidth
                    text: page.selectedVpn ? page.typeLabel(page.selectedVpn.type) : "—"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Status")
                Label {
                    width: implicitWidth
                    text: page.selectedVpn && page.selectedVpn.active
                          ? I18n.tr("Connected") : I18n.tr("Not connected")
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: !!page.vpnDetails.device && page.vpnDetails.device !== ""
                title: I18n.tr("Interface")
                Label {
                    width: implicitWidth
                    text: page.vpnDetails.device || ""
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: !!page.vpnDetails.ip && page.vpnDetails.ip !== ""
                title: I18n.tr("IP Address")
                Label {
                    width: implicitWidth
                    text: page.vpnDetails.ip || ""
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: !!page.vpnDetails.remote && page.vpnDetails.remote !== ""
                title: I18n.tr("Server Address")
                Label {
                    width: implicitWidth
                    text: page.vpnDetails.remote || ""
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Connect automatically")
                Toggle {
                    checked: page.detailAutoconnect
                    onToggled: v => page.setDetailAutoconnect(v)
                }
            }
        }
    }
}
