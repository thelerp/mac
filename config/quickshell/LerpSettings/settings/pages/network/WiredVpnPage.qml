import QtQuick
import UI
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n
import LerpSystem

PageBase {
    id: page
    title: I18n.tr("Network")
    description: I18n.tr("Wired connections, the firewall and other network services.")
    helpUrl: "https://wiki.archlinux.org/title/NetworkManager"
    footerRight: [
        PullDownButton {
            glyph: "dots"
            variant: "pill"
            label: I18n.tr("Network Actions")
            model: [
                I18n.tr("Add Service…"),
                I18n.tr("Add VPN Configuration…"),
                "-",
                I18n.tr("Manage Virtual Interfaces…"),
                I18n.tr("Set Service Order…"),
                "-",
                I18n.tr("NetworkManager Editor…"),
                I18n.tr("Refresh")
            ]
            onActivated: idx => page.handleMenu(idx)
        }
    ]

    readonly property var bar: ctx ? ctx.bar : null
    readonly property var networkDevices: Networking.devices ? Networking.devices.values : []
    readonly property string fwScript: Paths.asset("firewall-ctl.sh")

    property int wiredRevision: 0
    property var addresses: ({})
    property string fwBackend: "none"
    property bool fwActive: false
    property var nmServices: []
    property string actionError: ""
    property var _pendingOps: ({})

    property var selectedService: null
    property bool confirmDeleteService: false
    property int addTypeIndex: 0
    property string addName: ""
    property string addIfname: ""
    property var orderList: []

    readonly property string deviceError: Networking.backend === NetworkBackendType.NetworkManager
        ? "" : I18n.tr("NetworkManager is not available.")

    readonly property var wired: {
        wiredRevision;
        var out = [];
        for (var i = 0; i < networkDevices.length; i++) {
            var d = networkDevices[i];
            if (d.type !== DeviceType.Wired) continue;
            out.push({
                name: d.network ? d.network.name : I18n.tr("Ethernet"),
                con: d.network ? d.network.name : "",
                uuid: "",
                dev: d.name,
                type: "802-3-ethernet",
                wg: "ethernet",
                up: d.connected === true,
                ip: addresses[d.name] || "",
                mac: "",
                virtual: false
            });
        }
        return out;
    }

    readonly property var services: {
        var out = [], byCon = {}, seenDev = {};
        for (var i = 0; i < wired.length; i++) {
            var w = wired[i];
            out.push(w);
            if (w.con !== "") byCon[w.con] = w;
            if (w.dev !== "") seenDev[w.dev] = true;
        }
        for (var j = 0; j < nmServices.length; j++) {
            var s = nmServices[j];
            if (byCon[s.name]) {
                byCon[s.name].uuid = s.uuid || "";
                byCon[s.name].mac = s.mac;
                byCon[s.name].metric = s.metric;
                continue;
            }
            if (s.type === "802-3-ethernet" && s.dev !== "" && seenDev[s.dev]) continue;
            var isVirt = (s.type === "bridge" || s.type === "bond" || s.type === "vlan" || s.type === "dummy");
            out.push({
                name: s.name,
                con: s.name,
                uuid: s.uuid || "",
                dev: s.dev === "--" ? "" : s.dev,
                type: s.type,
                wg: isVirt ? "bolt" : (s.type === "bluetooth" ? "bluetooth" : "ethernet"),
                up: s.active,
                ip: s.ip || (s.dev ? (addresses[s.dev] || "") : ""),
                mac: s.mac || "",
                metric: s.metric,
                virtual: isVirt
            });
        }
        return out;
    }

    readonly property var virtualServices: services.filter(s => s.virtual)

    Instantiator {
        model: Networking.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectedChanged() { page.wiredRevision++; page.refreshAddresses(); }
            function onStateChanged() { page.wiredRevision++; page.refreshAddresses(); }
            function onNameChanged() { page.wiredRevision++; page.refreshAddresses(); }
        }
    }
    Connections {
        target: Networking.devices
        function onValuesChanged() { page.wiredRevision++; page.refreshAddresses(); }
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
    function loadServices() {
        var raw = NetworkBridge.services() || [];
        var rows = [];
        for (var i = 0; i < raw.length; i++) {
            var s = raw[i];
            if (!s || s.type === "802-11-wireless") continue;
            rows.push({
                name: String(s.name || ""),
                uuid: String(s.uuid || ""),
                type: String(s.type || ""),
                active: s.active === true,
                dev: String(s.device || ""),
                ip: String(s.ip || ""),
                mac: String(s.mac || ""),
                metric: s.metric !== undefined ? s.metric : -1
            });
        }
        page.nmServices = rows;
    }
    function refreshAddresses() { if (!ipProc.running) ipProc.running = true; }
    function refresh() {
        page.actionError = "";
        refreshAddresses();
        if (!fwProc.running) fwProc.running = true;
        page.loadServices();
    }
    function openServiceSheet(svc) {
        page.selectedService = svc;
        page.confirmDeleteService = false;
        serviceSheet.open();
    }
    function toggleSelectedService() {
        if (!page.selectedService || page.selectedService.con === "") return;
        page.actionError = "";
        page.trackOp("activateConnection");
        NetworkBridge.activateConnection(page.selectedService.uuid || page.selectedService.con,
                                         !page.selectedService.up);
        serviceSheet.close();
    }
    function deleteSelectedService() {
        if (!page.selectedService || page.selectedService.con === "") return;
        if (!page.confirmDeleteService) { page.confirmDeleteService = true; return; }
        page.actionError = "";
        page.trackOp("deleteConnection");
        NetworkBridge.deleteConnection(page.selectedService.uuid || page.selectedService.con);
        serviceSheet.close();
    }
    function openAddService(defaultType) {
        page.addTypeIndex = defaultType || 0;
        page.addName = "";
        page.addIfname = "";
        addServiceSheet.open();
    }
    function commitAddService() {
        var types = ["ethernet", "bridge", "bond", "vlan"];
        var t = types[page.addTypeIndex] || "ethernet";
        var n = page.addName.trim();
        var iface = page.addIfname.trim();
        if (n === "" || (t === "vlan" && iface === "")) return;
        page.actionError = "";
        page.trackOp("addService");
        NetworkBridge.addService(t, n, iface);
    }
    function openOrderSheet() {
        var list = [];
        for (var i = 0; i < page.services.length; i++) {
            if (page.services[i].con !== "") list.push(page.services[i].con);
        }
        if (page.bar && page.bar.wifiSsid !== "" && list.indexOf(page.bar.wifiSsid) < 0)
            list.unshift(page.bar.wifiSsid);
        page.orderList = list;
        orderSheet.open();
    }
    function moveOrder(idx, delta) {
        var target = idx + delta;
        if (target < 0 || target >= page.orderList.length) return;
        var next = page.orderList.slice();
        var tmp = next[idx];
        next[idx] = next[target];
        next[target] = tmp;
        page.orderList = next;
    }
    function commitOrder() {
        if (page.orderList.length === 0) return;
        page.actionError = "";
        page.trackOp("setServiceOrder");
        NetworkBridge.setServiceOrder(page.orderList);
    }
    function handleMenu(idx) {
        if (idx === 0) page.openAddService(0);
        else if (idx === 1) { if (page.ctx) page.ctx.push("vpn"); }
        else if (idx === 3) virtualSheet.open();
        else if (idx === 4) page.openOrderSheet();
        else if (idx === 6) Quickshell.execDetached(["nm-connection-editor"]);
        else if (idx === 7) page.refresh();
    }

    Component.onCompleted: refresh()

    Process {
        id: ipProc
        command: ["ip", "-4", "-o", "addr", "show", "scope", "global"]
        stdout: StdioCollector {
            onStreamFinished: {
                var map = {}, lines = String(text || "").split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var m = /^\d+:\s+(\S+)\s+inet\s+([0-9.]+)\//.exec(lines[i]);
                    if (m) map[m[1]] = m[2];
                }
                page.addresses = map;
            }
        }
    }
    Process {
        id: fwProc
        command: ["sh", page.fwScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = Helpers.parseKeyValues(text);
                if ("backend" in kv) page.fwBackend = kv.backend;
                if ("active" in kv) page.fwActive = kv.active === "1";
            }
        }
    }
    Connections {
        target: NetworkBridge
        function onNetworkChanged() {
            page.loadServices();
            page.refreshAddresses();
        }
        function onOperationFinished(op, ok, error) {
            if (!page.consumeOp(op)) return;
            if (!ok) {
                var detail = String(error || "").replace(/\s+/g, " ").trim();
                page.actionError = detail !== "" ? detail : I18n.tr("The network service operation failed.");
            }
            page.loadServices();
            page.refreshAddresses();
        }
    }

    Card {
        Field {
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("wifi")
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "wifi"
                c1: Theme.glyph.c1
                c2: Theme.glyph.c2
            }
            title: I18n.tr("Wi-Fi")
            subtitle: !page.bar || !page.bar.wifiOn
                      ? "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> " + I18n.tr("Off")
                      : (page.bar.wifiSsid !== ""
                         ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Connected")
                         : "<font color=\"" + Theme.colors.warn + "\">\u25cf</font> " + I18n.tr("Not connected"))
        }
    }

    Card {
        Field {
            chevron: true
            onClicked: if (page.ctx) page.ctx.push("firewall")
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "shield"
                c1: Qt.rgba(1.0, 0.62, 0.04, 1)
                c2: Qt.rgba(0.92, 0.44, 0.0, 1)
            }
            title: I18n.tr("Firewall")
            subtitle: page.fwBackend === "none"
                      ? "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> " + I18n.tr("Not installed")
                      : (page.fwActive
                         ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Active")
                         : "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> " + I18n.tr("Inactive"))
        }
    }

    Section {
        title: I18n.tr("Other Services")

        Repeater {
            model: page.services
            delegate: Field {
                required property var modelData
                highlight: page.routeProps.focus === "network.ethernet"
                chevron: true
                onClicked: page.openServiceSheet(modelData)
                leading: Glyph {
                    width: 26; height: 26; radius: 7
                    wg: modelData.wg || "ethernet"
                    c1: Qt.rgba(0.55, 0.55, 0.58, 1)
                    c2: Qt.rgba(0.38, 0.38, 0.40, 1)
                }
                title: modelData.name
                subtitle: (modelData.up
                           ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Connected")
                           : "<font color=\"" + Theme.colors.danger + "\">\u25cf</font> " + I18n.tr("Not connected"))
                          + (modelData.dev !== "" ? " · " + modelData.dev : "")
                          + (modelData.ip !== "" ? " · " + modelData.ip : "")
            }
        }

        Field {
            visible: page.services.length === 0
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "ethernet"
                c1: Qt.rgba(0.55, 0.55, 0.58, 1)
                c2: Qt.rgba(0.38, 0.38, 0.40, 1)
            }
            title: I18n.tr("Ethernet")
            subtitle: "<font color=\"" + Theme.colors.danger + "\">\u25cf</font> "
                      + (page.deviceError !== "" ? page.deviceError : I18n.tr("Not connected"))
        }
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        secondary: false
    }

    Sheet {
        id: serviceSheet
        title: page.selectedService ? page.selectedService.name : I18n.tr("Network Service")
        primaryText: I18n.tr("Done")
        leftText: page.selectedService && page.selectedService.con !== ""
                  ? (page.confirmDeleteService ? I18n.tr("Confirm Delete") : I18n.tr("Delete Service…"))
                  : ""
        leftVariant: "destructive"
        onLeftClicked: page.deleteSelectedService()

        Card {
            Field {
                title: I18n.tr("Status")
                Label {
                    width: implicitWidth
                    text: page.selectedService && page.selectedService.up
                          ? I18n.tr("Connected") : I18n.tr("Not connected")
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.selectedService && page.selectedService.dev !== ""
                title: I18n.tr("Interface")
                Label {
                    width: implicitWidth
                    text: page.selectedService ? page.selectedService.dev : ""
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.selectedService && page.selectedService.ip !== ""
                title: I18n.tr("IPv4 Address")
                Label {
                    width: implicitWidth
                    text: page.selectedService ? page.selectedService.ip : ""
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.selectedService && page.selectedService.mac !== ""
                title: I18n.tr("MAC address")
                Label {
                    width: implicitWidth
                    text: page.selectedService ? page.selectedService.mac : ""
                    font.pixelSize: Theme.type.body
                }
            }
        }

        Row {
            spacing: 8
            Button {
                visible: page.selectedService && page.selectedService.con !== ""
                text: page.selectedService && page.selectedService.up
                      ? I18n.tr("Make Inactive") : I18n.tr("Connect")
                onClicked: page.toggleSelectedService()
            }
            Button {
                text: I18n.tr("Details…")
                onClicked: {
                    serviceSheet.close();
                    Quickshell.execDetached(["nm-connection-editor"]);
                }
            }
        }
    }

    Sheet {
        id: addServiceSheet
        title: I18n.tr("Add Service")
        primaryText: I18n.tr("Create")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.addName.trim() !== "" && (page.addTypeIndex !== 3 || page.addIfname.trim() !== "")
        sheetWidth: 420
        onAccepted: page.commitAddService()

        Card {
            Field {
                title: I18n.tr("Interface")
                SPopUp {
                    label: I18n.tr("Interface")
                    model: [I18n.tr("Ethernet"), I18n.tr("Bridge"), I18n.tr("Bond"), I18n.tr("VLAN")]
                    current: page.addTypeIndex
                    onActivated: i => { page.addTypeIndex = i; }
                }
            }
            Field {
                title: I18n.tr("Service Name")
                TextField {
                    width: 210
                    placeholder: I18n.tr("e.g. Office Ethernet")
                    text: page.addName
                    onTextChanged: if (focused) page.addName = text
                }
            }
            Field {
                title: page.addTypeIndex === 3 ? I18n.tr("Parent interface (required)") : I18n.tr("Device (optional)")
                TextField {
                    width: 210
                    placeholder: page.addTypeIndex === 3 ? "eth0" : "eth0 / br0"
                    text: page.addIfname
                    onTextChanged: if (focused) page.addIfname = text
                }
            }
        }
    }

    Sheet {
        id: virtualSheet
        title: I18n.tr("Virtual Interfaces")
        primaryText: I18n.tr("Done")
        leftText: I18n.tr("New Bridge…")
        onLeftClicked: {
            virtualSheet.close();
            page.openAddService(1);
        }

        Card {
            Repeater {
                model: page.virtualServices
                delegate: Field {
                    required property var modelData
                    title: modelData.name
                    subtitle: modelData.type + (modelData.dev !== "" ? " · " + modelData.dev : "")
                    Button {
                        variant: "destructive"
                        text: I18n.tr("Remove")
                        onClicked: {
                            virtualSheet.close();
                            page.actionError = "";
                            page.trackOp("deleteConnection");
                            NetworkBridge.deleteConnection(modelData.uuid || modelData.con);
                        }
                    }
                }
            }
            Field {
                visible: page.virtualServices.length === 0
                title: I18n.tr("No virtual interfaces")
                subtitle: I18n.tr("Create a bridge, bond or VLAN interface via Add Service or NetworkManager Editor.")
            }
        }
    }

    Sheet {
        id: orderSheet
        title: I18n.tr("Set Service Order")
        primaryText: I18n.tr("OK")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.orderList.length > 0
        onAccepted: page.commitOrder()

        Label {
            text: I18n.tr("Connections higher in the list receive a lower IPv4 route metric and take priority when multiple interfaces are connected.")
        }
        Card {
            Repeater {
                model: page.orderList.length
                delegate: Field {
                    required property int index
                    title: String(page.orderList[index] || "")
                    subtitle: I18n.tr("Route metric ") + String((index + 1) * 100)
                    Row {
                        spacing: 6
                        Button {
                            text: "\u2191"
                            enabled: index > 0
                            onClicked: page.moveOrder(index, -1)
                        }
                        Button {
                            text: "\u2193"
                            enabled: index < page.orderList.length - 1
                            onClicked: page.moveOrder(index, 1)
                        }
                    }
                }
            }
            Field {
                visible: page.orderList.length === 0
                title: I18n.tr("No configurable services")
                subtitle: I18n.tr("Connect or save a network profile first.")
            }
        }
    }
}
