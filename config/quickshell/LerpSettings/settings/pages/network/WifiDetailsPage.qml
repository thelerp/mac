import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSystem
import LerpSettingsBackend

PageBase {
    id: page
    title: page.ssid !== "" ? page.ssid : I18n.tr("Wi-Fi Details")
    description: I18n.tr("Address, DNS, proxies, hardware and saved-connection options.")

    readonly property string ssid: routeProps && routeProps.ssid !== undefined
                                   ? String(routeProps.ssid) : ""
    readonly property string uuid: page.value("uuid")

    property int tab: 0
    property var details: ({})
    property string actionError: ""
    property bool confirmForget: false
    property bool forgetting: false
    property bool dirty: false
    property bool saving: false
    property var _pendingOps: ({})

    property bool autoConnect: true
    property int privateMacIndex: 0       // 0 Off (permanent), 1 Fixed (stable), 2 Rotating (random)
    property bool privateMacDirty: false
    property string clonedMacRaw: ""
    property bool lowDataMode: false
    property int ipv4MethodIndex: 0       // 0 auto, 1 manual, 2 link-local, 3 disabled
    property string ipv4AddressInput: ""
    property string ipv4MaskInput: "255.255.255.0"
    property string ipv4GatewayInput: ""
    property string dhcpClientId: ""
    property int ipv6MethodIndex: 0       // 0 auto, 1 link-local, 2 disabled
    property var dnsList: []
    property bool dnsCustom: false
    property var searchDomains: []
    property bool searchDomainsCustom: false
    property bool proxyAutoDiscovery: false
    property bool proxyPacEnabled: false
    property string proxyPacUrl: ""
    property bool httpProxyEnabled: false
    property string httpProxyHost: ""
    property bool httpsProxyEnabled: false
    property string httpsProxyHost: ""
    property bool socksProxyEnabled: false
    property string socksProxyHost: ""
    property string proxyBypass: ""
    property bool gsettingsProxy: false
    property bool mtuManual: false
    property int mtuValue: 1500
    property string mtuInput: "1500"

    property string addKind: "dns"
    property string addDraft: ""

    readonly property bool isConnected: (page.details && page.details.active === true) || page.value("device") !== ""
    readonly property string ipv4Display: {
        var live = page.value("liveIpv4");
        if (live !== "") return live;
        var list = page.listArray("ip4Addresses");
        return list.length > 0 ? list[0].split("/")[0].trim() : "";
    }
    readonly property string securityLabel: {
        var sec = page.value("security");
        if (sec === "") return I18n.tr("Open network");
        if (sec === "sae") return "WPA3 Personal";
        if (sec === "wpa-psk") return "WPA2 Personal";
        if (sec.indexOf("wpa") === 0) return "WPA / WPA2 / WPA3";
        return sec.toUpperCase();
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
    function value(name) {
        var v = page.details[name];
        return (v === undefined || v === null || v === "") ? "" : String(v);
    }
    function listArray(name) {
        var raw = page.details ? page.details[name] : null;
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
        return out;
    }
    function listValue(name) {
        return page.listArray(name).join(", ");
    }
    function hostPort(h, p) {
        return h !== "" ? (p !== "" && p !== "0" ? h + ":" + p : h) : "";
    }
    function parseHostPort(raw) {
        var trimmed = String(raw || "").trim();
        if (trimmed === "") return { host: "", port: 0 };
        var idx = trimmed.lastIndexOf(":");
        if (idx > 0 && trimmed.indexOf("]") < idx) {
            var p = parseInt(trimmed.substring(idx + 1), 10);
            if (!isNaN(p) && p >= 0 && p <= 65535) {
                return { host: trimmed.substring(0, idx).trim(), port: p };
            }
        }
        return { host: trimmed, port: 0 };
    }
    function splitNonEmpty(raw) {
        var parts = String(raw || "").split(/[\s,;]+/), out = [];
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i].trim();
            if (p !== "" && out.indexOf(p) < 0) out.push(p);
        }
        return out;
    }
    function applyProxyGSettings() {
        if (!GSettingsBridge.hasSchema("org.gnome.system.proxy")) return;
        var pacUrl = page.proxyPacUrl.trim();
        if (page.proxyPacEnabled || page.proxyAutoDiscovery) {
            GSettingsBridge.set("org.gnome.system.proxy", "mode", "auto");
            GSettingsBridge.set("org.gnome.system.proxy", "autoconfig-url", page.proxyPacEnabled ? pacUrl : "");
        } else if (page.httpProxyEnabled || page.httpsProxyEnabled || page.socksProxyEnabled) {
            GSettingsBridge.set("org.gnome.system.proxy", "mode", "manual");
            GSettingsBridge.set("org.gnome.system.proxy", "autoconfig-url", "");
        } else {
            GSettingsBridge.set("org.gnome.system.proxy", "mode", "none");
            GSettingsBridge.set("org.gnome.system.proxy", "autoconfig-url", "");
        }
        var writeProto = function(schema, enabled, raw) {
            if (!GSettingsBridge.hasSchema(schema)) return;
            if (enabled && String(raw || "").trim() !== "") {
                var hp = page.parseHostPort(raw);
                GSettingsBridge.set(schema, "host", hp.host);
                GSettingsBridge.set(schema, "port", hp.port);
            } else {
                GSettingsBridge.set(schema, "host", "");
                GSettingsBridge.set(schema, "port", 0);
            }
        };
        writeProto("org.gnome.system.proxy.http", page.httpProxyEnabled, page.httpProxyHost);
        writeProto("org.gnome.system.proxy.https", page.httpsProxyEnabled, page.httpsProxyHost);
        writeProto("org.gnome.system.proxy.socks", page.socksProxyEnabled, page.socksProxyHost);

        var bypassItems = page.splitNonEmpty(page.proxyBypass);
        GSettingsBridge.set("org.gnome.system.proxy", "ignore-hosts", bypassItems);
    }
    function hydrate() {
        page.autoConnect = page.details.autoconnect !== false;
        page.clonedMacRaw = page.value("clonedMac");
        var cm = page.clonedMacRaw.toLowerCase();
        page.privateMacIndex = cm === "random" ? 2 : (cm === "stable" ? 1 : 0);
        page.privateMacDirty = false;
        page.lowDataMode = page.details.lowDataMode === true || Number(page.details.metered) === 1;

        var m4 = page.value("ipv4Method").toLowerCase();
        page.ipv4MethodIndex = m4 === "manual" ? 1 : (m4 === "link-local" ? 2 : (m4 === "disabled" ? 3 : 0));
        var cfgAddrs = page.listArray("ipv4Addresses");
        var cfgAddr = cfgAddrs.length > 0 ? cfgAddrs[0] : "";
        page.ipv4AddressInput = cfgAddr !== "" ? cfgAddr.split("/")[0] : page.ipv4Display;
        page.ipv4MaskInput = page.value("ipv4MaskCfg") !== ""
            ? page.value("ipv4MaskCfg")
            : (page.value("liveMask") !== "" ? page.value("liveMask") : "255.255.255.0");
        page.ipv4GatewayInput = page.value("ipv4GatewayCfg") !== ""
            ? page.value("ipv4GatewayCfg") : page.value("ip4Gateway");
        page.dhcpClientId = page.value("ipv4DhcpClientId");

        var m6 = page.value("ipv6Method").toLowerCase();
        page.ipv6MethodIndex = m6 === "link-local" ? 1 : ((m6 === "disabled" || m6 === "ignore") ? 2 : 0);

        var cfgDns = page.listArray("ipv4DnsCfg");
        page.dnsCustom = cfgDns.length > 0;
        page.dnsList = page.dnsCustom ? cfgDns : page.listArray("ip4Dns");
        var cfgSearch = page.listArray("ipv4DnsSearchCfg");
        page.searchDomainsCustom = cfgSearch.length > 0;
        page.searchDomains = page.searchDomainsCustom ? cfgSearch : page.listArray("ip4Domains");

        var pm = page.value("proxyMethod").toLowerCase();
        var pac = page.value("proxyPacUrl");
        page.gsettingsProxy = GSettingsBridge.hasSchema("org.gnome.system.proxy");
        var gsMode = "";
        var gsPac = "";
        var gsHttpHost = "";
        var gsHttpPort = "";
        var gsHttpsHost = "";
        var gsHttpsPort = "";
        var gsSocksHost = "";
        var gsSocksPort = "";
        var gsIgnore = "";
        if (page.gsettingsProxy) {
            gsMode = String(GSettingsBridge.get("org.gnome.system.proxy", "mode", "none") || "");
            gsPac = String(GSettingsBridge.get("org.gnome.system.proxy", "autoconfig-url", "") || "");
            if (GSettingsBridge.hasSchema("org.gnome.system.proxy.http")) {
                gsHttpHost = String(GSettingsBridge.get("org.gnome.system.proxy.http", "host", "") || "");
                gsHttpPort = String(GSettingsBridge.get("org.gnome.system.proxy.http", "port", 0));
            }
            if (GSettingsBridge.hasSchema("org.gnome.system.proxy.https")) {
                gsHttpsHost = String(GSettingsBridge.get("org.gnome.system.proxy.https", "host", "") || "");
                gsHttpsPort = String(GSettingsBridge.get("org.gnome.system.proxy.https", "port", 0));
            }
            if (GSettingsBridge.hasSchema("org.gnome.system.proxy.socks")) {
                gsSocksHost = String(GSettingsBridge.get("org.gnome.system.proxy.socks", "host", "") || "");
                gsSocksPort = String(GSettingsBridge.get("org.gnome.system.proxy.socks", "port", 0));
            }
            var rawIgnore = GSettingsBridge.get("org.gnome.system.proxy", "ignore-hosts", []);
            if (rawIgnore && typeof rawIgnore === "object" && typeof rawIgnore.length === "number") {
                var ignoreList = [];
                for (var ii = 0; ii < rawIgnore.length; ii++) {
                    var ih = String(rawIgnore[ii] || "").trim();
                    if (ih !== "") ignoreList.push(ih);
                }
                gsIgnore = ignoreList.join(", ");
            } else if (rawIgnore !== undefined && rawIgnore !== null) {
                gsIgnore = String(rawIgnore);
            }
        }
        page.proxyPacUrl = pac !== "" ? pac : gsPac;
        page.proxyPacEnabled = (pm === "auto" || gsMode === "auto") && page.proxyPacUrl !== "";
        page.proxyAutoDiscovery = (pm === "auto" || gsMode === "auto") && !page.proxyPacEnabled;

        page.httpProxyHost = page.hostPort(gsHttpHost, gsHttpPort);
        page.httpProxyEnabled = gsMode === "manual" && page.httpProxyHost !== "";
        page.httpsProxyHost = page.hostPort(gsHttpsHost, gsHttpsPort);
        page.httpsProxyEnabled = gsMode === "manual" && page.httpsProxyHost !== "";
        page.socksProxyHost = page.hostPort(gsSocksHost, gsSocksPort);
        page.socksProxyEnabled = gsMode === "manual" && page.socksProxyHost !== "";
        page.proxyBypass = gsIgnore;

        var mtuNum = Number(page.details.mtu);
        page.mtuManual = isFinite(mtuNum) && mtuNum > 0;
        page.mtuValue = page.mtuManual ? mtuNum : 1500;
        page.mtuInput = String(page.mtuValue);
        page.dirty = false;
    }
    function lastUsed() {
        var raw = Number(page.value("lastused"));
        if (!isFinite(raw) || raw <= 0) return I18n.tr("Never");
        return new Date(raw * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat);
    }
    function applyDetails(d) {
        if (!d || !d.available) {
            page.details = ({});
            page.actionError = I18n.tr("NetworkManager is not available.");
            return;
        }
        if (!d.found) {
            page.details = ({});
            page.actionError = I18n.tr("Could not read the connection details.");
            return;
        }
        page.details = d;
        page.hydrate();
    }
    function refresh() {
        page.actionError = "";
        if (page.ssid === "") return;
        NetworkBridge.refreshWifiDetails(page.ssid);
    }
    function disconnect() {
        if (page.ssid === "" || page.saving) return;
        page.actionError = "";
        page.trackOp("activateConnection");
        NetworkBridge.activateConnection(page.uuid || page.ssid, false);
    }
    function renewDhcp() {
        if (page.ssid === "" || page.saving) return;
        page.actionError = "";
        page.trackOp("renewWifiLease");
        NetworkBridge.renewWifiLease(page.uuid || page.ssid);
    }
    function forget() {
        if (page.ssid === "" || page.saving || page.forgetting) return;
        if (!page.confirmForget) { page.confirmForget = true; return; }
        page.actionError = "";
        page.forgetting = true;
        page.trackOp("deleteConnection");
        NetworkBridge.deleteConnection(page.uuid || page.ssid);
    }
    function applyChanges() {
        if (page.ssid === "" || page.saving) return;
        page.actionError = "";
        var mtuToSave = 0;
        if (page.mtuManual) {
            var rawMtu = page.mtuInput.trim();
            if (!/^\d+$/.test(rawMtu)) {
                page.actionError = I18n.tr("MTU must be a whole number between 68 and 9000.");
                return;
            }
            var parsedMtu = parseInt(rawMtu, 10);
            if (!isFinite(parsedMtu) || parsedMtu < 68 || parsedMtu > 9000) {
                page.actionError = I18n.tr("MTU must be between 68 and 9000.");
                return;
            }
            mtuToSave = parsedMtu;
            page.mtuValue = parsedMtu;
        }
        page.saving = true;
        var macModes = ["permanent", "stable", "random"];
        var m4Modes = ["auto", "manual", "link-local", "disabled"];
        var m6Modes = ["auto", "link-local", "disabled"];
        var changes = {
            autoconnect: page.autoConnect,
            lowDataMode: page.lowDataMode,
            mtu: mtuToSave,
            ipv4Method: m4Modes[page.ipv4MethodIndex],
            ipv4Address: page.ipv4AddressInput.trim(),
            ipv4Mask: page.ipv4MaskInput.trim(),
            ipv4Gateway: page.ipv4GatewayInput.trim(),
            dhcpClientId: page.dhcpClientId.trim(),
            ipv6Method: m6Modes[page.ipv6MethodIndex],
            dnsCustom: page.dnsCustom,
            dnsList: page.dnsList,
            dnsSearch: page.searchDomainsCustom ? page.searchDomains : [],
            proxyAuto: page.proxyAutoDiscovery,
            proxyPac: page.proxyPacEnabled,
            proxyPacUrl: page.proxyPacUrl.trim(),
            reapply: page.isConnected
        };
        if (page.privateMacDirty) {
            changes.clonedMac = macModes[page.privateMacIndex];
        }
        page.trackOp("applyWifiDetails");
        NetworkBridge.applyWifiDetails(page.uuid || page.ssid, changes);
    }
    function openAddDialog(kind) {
        page.addKind = kind;
        page.addDraft = "";
        addSheet.open();
    }
    function commitAdd() {
        var v = page.addDraft.trim();
        if (v === "") return;
        if (page.addKind === "dns") {
            var next = page.dnsList.slice();
            if (next.indexOf(v) < 0) next.push(v);
            page.dnsList = next;
            page.dnsCustom = true;
        } else {
            var nextS = page.searchDomains.slice();
            if (nextS.indexOf(v) < 0) nextS.push(v);
            page.searchDomains = nextS;
            page.searchDomainsCustom = true;
        }
        page.dirty = true;
    }
    function removeDns(index) {
        if (index < 0 || index >= page.dnsList.length) return;
        var next = page.dnsList.slice();
        next.splice(index, 1);
        page.dnsList = next;
        page.dnsCustom = next.length > 0;
        page.dirty = true;
    }
    function removeSearch(index) {
        if (index < 0 || index >= page.searchDomains.length) return;
        var next = page.searchDomains.slice();
        next.splice(index, 1);
        page.searchDomains = next;
        page.searchDomainsCustom = next.length > 0;
        page.dirty = true;
    }

    Component.onCompleted: refresh()
    Component.onDestruction: NetworkBridge.cancelPending()
    onRoutePropsChanged: {
        page.details = ({});
        page.confirmForget = false;
        page.forgetting = false;
        page.privateMacDirty = false;
        page.searchDomainsCustom = false;
        page.dirty = false;
        page.tab = 0;
        refresh();
    }

    Connections {
        target: NetworkBridge
        function onWifiDetailsReady(ssid, info) {
            if (page.ssid !== "" && ssid === page.ssid)
                page.applyDetails(info);
        }
        function onNetworkChanged() {
            if (!page.dirty && !page.saving && !page.forgetting && page.ssid !== "") {
                page.refresh();
            }
        }
        function onOperationFinished(op, ok, error) {
            if (!page.consumeOp(op)) return;
            var detail = String(error || "").replace(/\s+/g, " ").trim();
            if (op === "applyWifiDetails") {
                page.saving = false;
                if (!ok) {
                    page.actionError = detail !== "" ? detail : I18n.tr("Could not save network settings.");
                    return;
                }
                page.applyProxyGSettings();
                page.dirty = false;
                page.refresh();
                return;
            }
            if (op === "deleteConnection") {
                if (!ok) {
                    page.actionError = detail !== "" ? detail : I18n.tr("The network operation failed.");
                    page.forgetting = false;
                    page.confirmForget = false;
                    return;
                }
                if (page.forgetting) {
                    page.forgetting = false;
                    if (page.ctx) page.ctx.pop();
                }
                return;
            }
            if (op === "activateConnection" || op === "renewWifiLease") {
                if (!ok) {
                    page.actionError = detail !== "" ? detail : I18n.tr("The network operation failed.");
                    return;
                }
                page.refresh();
            }
        }
    }

    Card {
        Field {
            leading: Glyph {
                width: 26; height: 26; radius: 7
                wg: "wifi"
                c1: Theme.glyph.c1
                c2: Theme.glyph.c2
            }
            title: page.value("name") !== "" ? page.value("name")
                   : (page.ssid !== "" ? page.ssid : I18n.tr("Wi-Fi Network"))
            subtitle: page.isConnected
                      ? "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> "
                        + I18n.tr("Connected") + " · " + page.value("device")
                      : "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> "
                        + I18n.tr("Not currently connected")
            Row {
                spacing: 8
                Button {
                    visible: page.isConnected
                    text: I18n.tr("Disconnect")
                    onClicked: page.disconnect()
                }
                Button {
                    text: I18n.tr("Refresh")
                    onClicked: page.refresh()
                }
            }
        }
    }

    Item {
        width: parent.width
        height: tabSeg.height
        Segmented {
            id: tabSeg
            anchors.horizontalCenter: parent.horizontalCenter
            segWidth: Math.floor((parent.width - 4) / 5)
            label: I18n.tr("Network settings sections")
            model: [
                I18n.tr("Details"),
                I18n.tr("TCP/IP"),
                I18n.tr("DNS"),
                I18n.tr("Proxies"),
                I18n.tr("Hardware")
            ]
            current: page.tab
            onPicked: i => { page.tab = i; }
        }
    }

    Column {
        visible: page.tab === 0
        width: parent.width
        spacing: 10

        Card {
            Field {
                title: I18n.tr("Automatically join this network")
                Toggle {
                    checked: page.autoConnect
                    onToggled: v => { page.autoConnect = v; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Private Wi-Fi address")
                subtitle: I18n.tr("Using a private address helps reduce tracking of your computer by Wi-Fi network operators.")
                SPopUp {
                    label: I18n.tr("Private Wi-Fi address")
                    model: [I18n.tr("Off"), I18n.tr("Fixed"), I18n.tr("Rotating")]
                    current: page.privateMacIndex
                    onActivated: i => { page.privateMacIndex = i; page.privateMacDirty = true; page.dirty = true; }
                }
            }
            Field {
                title: I18n.tr("Wi-Fi address")
                Label {
                    width: implicitWidth
                    text: page.value("activeMac") || page.value("hwMac") || "—"
                    font.pixelSize: Theme.type.body
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Low Data mode")
                subtitle: I18n.tr("Low Data mode helps reduce your computer's data usage over specific Wi-Fi networks you select.")
                Toggle {
                    checked: page.lowDataMode
                    onToggled: v => { page.lowDataMode = v; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("IP address")
                Label {
                    width: implicitWidth
                    text: page.ipv4Display !== "" ? page.ipv4Display : "—"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Router")
                Label {
                    width: implicitWidth
                    text: page.value("ip4Gateway") !== "" ? page.value("ip4Gateway") : "—"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Security")
                Label {
                    width: implicitWidth
                    text: page.securityLabel
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Last Used")
                Label {
                    width: implicitWidth
                    text: page.lastUsed()
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }

    Column {
        visible: page.tab === 1
        width: parent.width
        spacing: 10

        Card {
            Field {
                title: I18n.tr("Configure IPv4")
                SPopUp {
                    label: I18n.tr("Configure IPv4")
                    model: [
                        I18n.tr("Using DHCP"),
                        I18n.tr("Manually"),
                        I18n.tr("Link-Local Only"),
                        I18n.tr("Off")
                    ]
                    current: page.ipv4MethodIndex
                    onActivated: i => { page.ipv4MethodIndex = i; page.dirty = true; }
                }
            }
            Field {
                visible: page.ipv4MethodIndex !== 3
                title: I18n.tr("IP address")
                Label {
                    visible: page.ipv4MethodIndex !== 1
                    width: implicitWidth
                    text: page.ipv4Display !== "" ? page.ipv4Display : "—"
                    font.pixelSize: Theme.type.body
                }
                TextField {
                    visible: page.ipv4MethodIndex === 1
                    width: 190
                    placeholder: "192.168.1.50"
                    text: page.ipv4AddressInput
                    onTextChanged: if (focused) { page.ipv4AddressInput = text; page.dirty = true; }
                }
            }
            Field {
                visible: page.ipv4MethodIndex !== 3
                title: I18n.tr("Subnet mask")
                Label {
                    visible: page.ipv4MethodIndex !== 1
                    width: implicitWidth
                    text: page.value("liveMask") !== "" ? page.value("liveMask") : "—"
                    font.pixelSize: Theme.type.body
                }
                TextField {
                    visible: page.ipv4MethodIndex === 1
                    width: 190
                    placeholder: "255.255.255.0"
                    text: page.ipv4MaskInput
                    onTextChanged: if (focused) { page.ipv4MaskInput = text; page.dirty = true; }
                }
            }
            Field {
                visible: page.ipv4MethodIndex === 0 || page.ipv4MethodIndex === 1
                title: I18n.tr("Router")
                Label {
                    visible: page.ipv4MethodIndex !== 1
                    width: implicitWidth
                    text: page.value("ip4Gateway") !== "" ? page.value("ip4Gateway") : "—"
                    font.pixelSize: Theme.type.body
                }
                TextField {
                    visible: page.ipv4MethodIndex === 1
                    width: 190
                    placeholder: "192.168.1.1"
                    text: page.ipv4GatewayInput
                    onTextChanged: if (focused) { page.ipv4GatewayInput = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("DHCP lease")
                Button {
                    text: I18n.tr("Renew DHCP Lease")
                    enabled: page.isConnected && !page.saving
                    onClicked: page.renewDhcp()
                }
            }
            Field {
                title: I18n.tr("DHCP client ID (if required)")
                TextField {
                    width: 180
                    placeholder: I18n.tr("DHCP client ID")
                    text: page.dhcpClientId
                    onTextChanged: if (focused) { page.dhcpClientId = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Configure IPv6")
                SPopUp {
                    label: I18n.tr("Configure IPv6")
                    model: [
                        I18n.tr("Automatically"),
                        I18n.tr("Link-Local Only"),
                        I18n.tr("Off")
                    ]
                    current: page.ipv6MethodIndex
                    onActivated: i => { page.ipv6MethodIndex = i; page.dirty = true; }
                }
            }
            Field {
                visible: page.listValue("ip6Addresses") !== ""
                title: I18n.tr("IPv6 Address")
                Label {
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideRight
                    text: page.listValue("ip6Addresses")
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.value("ip6Gateway") !== ""
                title: I18n.tr("Router")
                Label {
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideRight
                    text: page.value("ip6Gateway")
                    font.pixelSize: Theme.type.body
                }
            }
        }
    }

    Column {
        visible: page.tab === 2
        width: parent.width
        spacing: 10

        Label {
            header: true
            text: I18n.tr("DNS Servers")
        }
        Label {
            text: page.dnsCustom
                  ? I18n.tr("Custom DNS servers (overrides automatic DHCP servers)")
                  : I18n.tr("DNS server IP addresses")
        }
        PlusMinusList {
            items: page.dnsList
            emptyText: I18n.tr("No DNS Servers")
            onAddRequested: page.openAddDialog("dns")
            onRemoveRequested: idx => page.removeDns(idx)
        }

        Item { width: 1; height: 6 }

        Label {
            header: true
            text: I18n.tr("Search Domains")
        }
        PlusMinusList {
            items: page.searchDomains
            emptyText: I18n.tr("No Search Domains")
            onAddRequested: page.openAddDialog("search")
            onRemoveRequested: idx => page.removeSearch(idx)
        }
    }

    Column {
        visible: page.tab === 3
        width: parent.width
        spacing: 10

        Card {
            Field {
                title: I18n.tr("Auto proxy discovery")
                Toggle {
                    checked: page.proxyAutoDiscovery
                    onToggled: v => {
                        page.proxyAutoDiscovery = v;
                        if (v) page.proxyPacEnabled = false;
                        page.dirty = true;
                    }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Automatic proxy configuration")
                Toggle {
                    checked: page.proxyPacEnabled
                    onToggled: v => {
                        page.proxyPacEnabled = v;
                        if (v) page.proxyAutoDiscovery = false;
                        page.dirty = true;
                    }
                }
            }
            Field {
                visible: page.proxyPacEnabled
                title: I18n.tr("URL")
                TextField {
                    width: 240
                    placeholder: "http://proxy.example.com/proxy.pac"
                    text: page.proxyPacUrl
                    onTextChanged: if (focused) { page.proxyPacUrl = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Web proxy (HTTP)")
                Toggle {
                    checked: page.httpProxyEnabled
                    enabled: page.gsettingsProxy
                    onToggled: v => { page.httpProxyEnabled = v; page.dirty = true; }
                }
            }
            Field {
                visible: page.httpProxyEnabled
                title: I18n.tr("Server")
                TextField {
                    width: 220
                    placeholder: "proxy.example.com:8080"
                    text: page.httpProxyHost
                    onTextChanged: if (focused) { page.httpProxyHost = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Secure web proxy (HTTPS)")
                Toggle {
                    checked: page.httpsProxyEnabled
                    enabled: page.gsettingsProxy
                    onToggled: v => { page.httpsProxyEnabled = v; page.dirty = true; }
                }
            }
            Field {
                visible: page.httpsProxyEnabled
                title: I18n.tr("Server")
                TextField {
                    width: 220
                    placeholder: "proxy.example.com:8443"
                    text: page.httpsProxyHost
                    onTextChanged: if (focused) { page.httpsProxyHost = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("SOCKS proxy")
                Toggle {
                    checked: page.socksProxyEnabled
                    enabled: page.gsettingsProxy
                    onToggled: v => { page.socksProxyEnabled = v; page.dirty = true; }
                }
            }
            Field {
                visible: page.socksProxyEnabled
                title: I18n.tr("Server")
                TextField {
                    width: 220
                    placeholder: "127.0.0.1:1080"
                    text: page.socksProxyHost
                    onTextChanged: if (focused) { page.socksProxyHost = text; page.dirty = true; }
                }
            }
        }

        Card {
            Field {
                title: I18n.tr("Bypass proxy settings for these hosts and domains")
                TextField {
                    width: 200
                    enabled: page.gsettingsProxy
                    placeholder: "localhost, *.local"
                    text: page.proxyBypass
                    onTextChanged: if (focused) { page.proxyBypass = text; page.dirty = true; }
                }
            }
        }

        Label {
            visible: !page.gsettingsProxy
            text: I18n.tr("PAC / auto proxy is saved per connection in NetworkManager. Manual HTTP, HTTPS and SOCKS proxy controls require the GNOME proxy gsettings schema.")
        }
    }

    Column {
        visible: page.tab === 4
        width: parent.width
        spacing: 10

        Card {
            Field {
                title: I18n.tr("MAC address")
                Label {
                    width: implicitWidth
                    text: page.value("hwMac") !== "" ? page.value("hwMac") : "—"
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                title: I18n.tr("Configure")
                SPopUp {
                    label: I18n.tr("Configure")
                    model: [I18n.tr("Automatically"), I18n.tr("Manually")]
                    current: page.mtuManual ? 1 : 0
                    onActivated: i => {
                        page.mtuManual = (i === 1);
                        if (!page.mtuManual) {
                            page.mtuValue = 1500;
                            page.mtuInput = "1500";
                        }
                        page.dirty = true;
                    }
                }
            }
            Field {
                title: I18n.tr("MTU")
                enabled: page.mtuManual
                Label {
                    visible: !page.mtuManual
                    width: implicitWidth
                    text: I18n.tr("Standard (1,500)")
                    font.pixelSize: Theme.type.body
                }
                TextField {
                    visible: page.mtuManual
                    width: 120
                    placeholder: "1500"
                    text: page.mtuInput
                    onTextChanged: {
                        if (!focused) return;
                        page.mtuInput = text;
                        page.dirty = true;
                    }
                }
            }
        }
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        secondary: false
    }

    Item {
        width: parent.width
        height: Theme.control.buttonHeight + 8

        Row {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            spacing: 8
            Button {
                variant: "destructive"
                enabled: page.ssid !== "" && !page.saving
                text: page.confirmForget ? I18n.tr("Forget Network") : I18n.tr("Forget This Network…")
                onClicked: page.forget()
            }
            Button {
                visible: page.confirmForget
                text: I18n.tr("Cancel")
                onClicked: page.confirmForget = false
            }
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 8
            Button {
                visible: page.dirty
                text: I18n.tr("Cancel")
                onClicked: page.refresh()
            }
            Button {
                variant: "primary"
                enabled: page.dirty && !page.saving && page.ssid !== ""
                text: page.saving ? I18n.tr("Saving…") : I18n.tr("OK")
                onClicked: page.applyChanges()
            }
        }
    }

    Sheet {
        id: addSheet
        title: page.addKind === "dns" ? I18n.tr("Add DNS Server") : I18n.tr("Add Search Domain")
        primaryText: I18n.tr("Add")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.addDraft.trim() !== ""
        sheetWidth: 380
        onAccepted: page.commitAdd()

        Card {
            Field {
                title: page.addKind === "dns" ? I18n.tr("Address") : I18n.tr("Domain")
                TextField {
                    width: 210
                    placeholder: page.addKind === "dns" ? "1.1.1.1" : "example.local"
                    text: page.addDraft
                    onTextChanged: if (focused) page.addDraft = text
                }
            }
        }
    }
}
