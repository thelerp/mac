import QtQuick
import UI
import Quickshell
import Quickshell.Io
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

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

    property var vpns: []
    property string profileError: ""
    property string actionError: ""
    property string busyId: ""
    property bool importing: false
    property var _pendingOps: ({})

    property var selectedVpn: null
    property var vpnDetails: ({})
    property bool detailAutoconnect: false
    property bool confirmDeleteVpn: false

    readonly property string detailServiceType: page.vpnDetails && page.vpnDetails.serviceType
        ? String(page.vpnDetails.serviceType).trim() : ""
    readonly property string detailAddresses: page.joinList(page.vpnDetails ? page.vpnDetails.addresses : null,
                                                            page.vpnDetails ? page.vpnDetails.ip : "")
    readonly property string detailDns: page.joinList(page.vpnDetails ? page.vpnDetails.dns : null, "")
    readonly property string detailEndpoints: page.joinList(page.vpnDetails ? page.vpnDetails.endpoints : null,
                                                            page.vpnDetails ? page.vpnDetails.remote : "")

    function joinList(raw, fallback) {
        var out = [];
        if (raw && typeof raw === "object" && typeof raw.length === "number") {
            for (var i = 0; i < raw.length; i++) {
                var v = String(raw[i] || "").trim();
                if (v !== "" && out.indexOf(v) < 0) out.push(v);
            }
        } else if (raw !== undefined && raw !== null) {
            var s = String(raw).trim();
            if (s !== "") out.push(s);
        }
        if (out.length === 0 && fallback !== undefined && fallback !== null) {
            var fb = String(fallback).trim();
            if (fb !== "") out.push(fb);
        }
        return out.join(", ");
    }

    function trackOp(op) {
        var next = Object.assign({}, page._pendingOps);
        next[op] = (next[op] || 0) + 1;
        page._pendingOps = next;
    }
    function consumeOp(op) {
        if (!page._pendingOps[op]) return false;
        var next = Object.assign({}, page._pendingOps);
        if (next[op] <= 1) delete next[op];
        else next[op] = next[op] - 1;
        page._pendingOps = next;
        return true;
    }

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
    function applyVpnList(vpns) {
        var list = vpns || [];
        var rows = [];
        for (var i = 0; i < list.length; i++) {
            var item = list[i];
            rows.push({
                name: String(item.name || ""),
                uuid: String(item.uuid || ""),
                type: String(item.type || ""),
                active: item.active === true,
                dev: String(item.device || ""),
                autoconnect: item.autoconnect === true
            });
        }
        page.vpns = rows;
        if (detailSheet.opened && page.selectedVpn) {
            var updated = rows.find(r => (page.selectedVpn.uuid && r.uuid === page.selectedVpn.uuid)
                                      || r.name === page.selectedVpn.name) || null;
            if (updated) {
                page.selectedVpn = updated;
                page.loadDetails(updated);
            }
        }
    }
    function refresh() {
        if (!NetworkBridge.available) {
            page.vpns = [];
            page.profileError = I18n.tr("NetworkManager is not available.");
            return;
        }
        page.profileError = "";
        NetworkBridge.refreshVpnList();
    }
    function activate(profile, up) {
        if (!profile || page.busyId !== "") return;
        page.actionError = "";
        page.busyId = profile.name;
        page.trackOp("activateConnection");
        NetworkBridge.activateConnection(profile.uuid || profile.name, up);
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
    function applyVpnDetails(nameOrUuid, d) {
        if (!page.selectedVpn) return;
        var currentId = page.selectedVpn.uuid || page.selectedVpn.name;
        if (nameOrUuid !== currentId) return;
        if (d && d.found) {
            page.vpnDetails = d;
            page.detailAutoconnect = d.autoconnect === true;
        } else {
            page.vpnDetails = ({});
        }
    }
    function loadDetails(profile) {
        if (!profile) return;
        NetworkBridge.refreshVpnDetails(profile.uuid || profile.name);
    }
    function openDetails(profile) {
        page.selectedVpn = profile;
        page.vpnDetails = ({});
        page.detailAutoconnect = !!profile.autoconnect;
        page.confirmDeleteVpn = false;
        page.loadDetails(profile);
        detailSheet.open();
    }
    function setDetailAutoconnect(on) {
        if (!page.selectedVpn) return;
        page.actionError = "";
        page.detailAutoconnect = on;
        page.trackOp("setConnectionAutoconnect");
        NetworkBridge.setConnectionAutoconnect(page.selectedVpn.uuid || page.selectedVpn.name, on);
    }
    function deleteSelectedVpn() {
        if (!page.selectedVpn) return;
        if (!page.confirmDeleteVpn) { page.confirmDeleteVpn = true; return; }
        page.actionError = "";
        page.trackOp("deleteConnection");
        NetworkBridge.deleteConnection(page.selectedVpn.uuid || page.selectedVpn.name);
        detailSheet.close();
    }
    function handleAddMenu(idx) {
        if (idx === 0) page.importVpn("wireguard");
        else if (idx === 1) page.importVpn("openvpn");
        else if (idx === 3) Quickshell.execDetached(["nm-connection-editor"]);
        else if (idx === 4) page.refresh();
    }

    Component.onCompleted: refresh()
    Component.onDestruction: NetworkBridge.cancelPending()

    Connections {
        target: NetworkBridge
        function onVpnListReady(vpns) {
            page.applyVpnList(vpns);
        }
        function onVpnDetailsReady(nameOrUuid, info) {
            page.applyVpnDetails(nameOrUuid, info);
        }
        function onNetworkChanged() {
            page.refresh();
        }
        function onOperationFinished(op, ok, error) {
            if (!page.consumeOp(op)) return;
            if (op === "activateConnection") {
                page.busyId = "";
                if (!ok) {
                    page.actionError = page.errorWithDetail(I18n.tr("The VPN operation failed."), error);
                }
            } else if (op === "setConnectionAutoconnect" || op === "deleteConnection") {
                if (!ok) {
                    page.actionError = page.errorWithDetail(I18n.tr("Could not update VPN configuration."), error);
                }
            }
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

    Card {
        Repeater {
            id: vpnRepeater
            model: NetworkBridge.vpnModel
            delegate: Field {
                required property var modelData
                readonly property string vpnName: modelData && modelData.name ? String(modelData.name) : ""
                readonly property bool vpnActive: !!(modelData && modelData.active)
                readonly property string vpnType: modelData && modelData.type ? String(modelData.type) : ""
                highlight: page.routeProps.focus === "network.vpn"
                readonly property bool busy: vpnName !== "" && page.busyId === vpnName

                leading: Glyph {
                    width: 26; height: 26; radius: 7
                    wg: "vpn"
                    c1: Theme.glyph.c1
                    c2: Theme.glyph.c2
                }
                title: vpnName
                subtitle: (busy ? I18n.tr("Working…")
                           : (vpnActive
                              ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Connected")
                              : "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> " + I18n.tr("Not connected")))
                          + " · " + page.typeLabel(vpnType)
                Row {
                    spacing: 10
                    Toggle {
                        checked: vpnActive
                        enabled: page.busyId === "" && !!modelData
                        onToggled: v => { if (modelData) page.activate(modelData, v); }
                    }
                    InfoButton {
                        label: I18n.tr("VPN details")
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: if (modelData) page.openDetails(modelData)
                    }
                }
            }
        }

        Item {
            visible: vpnRepeater.count === 0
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
                visible: page.detailServiceType !== ""
                title: I18n.tr("Service Type")
                Label {
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                    text: page.detailServiceType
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
                visible: page.detailAddresses !== ""
                title: I18n.tr("IP Address")
                Label {
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                    text: page.detailAddresses
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.detailDns !== ""
                title: I18n.tr("DNS")
                Label {
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                    text: page.detailDns
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.detailEndpoints !== ""
                title: I18n.tr("Server Address")
                Label {
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                    text: page.detailEndpoints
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
