import QtQuick
import UI
import Quickshell.Io
import "../.."
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: page.ssid !== "" ? page.ssid : I18n.tr("Wi-Fi Details")
    description: I18n.tr("Address, DNS, proxies, hardware and saved-connection options.")

    readonly property string ssid: routeProps && routeProps.ssid !== undefined
                                   ? String(routeProps.ssid) : ""
    readonly property string ctlScript: Paths.asset("network-ctl.sh")

    property int tab: 0
    property var details: ({})
    property string actionError: ""
    property bool confirmForget: false
    property bool forgetting: false
    property bool dirty: false
    property bool saving: false

    property bool autoConnect: true
    property int privateMacIndex: 0       // 0 Off (permanent), 1 Fixed (stable), 2 Rotating (random)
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

    property string addKind: "dns"
    property string addDraft: ""

    readonly property bool isConnected: page.value("device") !== ""
    readonly property string ipv4Display: {
        var live = page.value("live_ipv4");
        if (live !== "") return live;
        var list = page.listValue("IP4.ADDRESS");
        return list !== "" ? list.split(",")[0].split("/")[0].trim() : "";
    }
    readonly property string securityLabel: {
        var sec = page.value("security");
        if (sec === "") return I18n.tr("Open network");
        if (sec === "sae") return "WPA3 Personal";
        if (sec === "wpa-psk") return "WPA2 Personal";
        if (sec.indexOf("wpa") === 0) return "WPA / WPA2 / WPA3";
        return sec.toUpperCase();
    }

    function value(name) {
        var v = page.details[name];
        return (v === undefined || v === null || v === "") ? "" : String(v);
    }
    // nmcli repeats list keys as IP4.ADDRESS[1], IP4.ADDRESS[2]…; join them.
    function listArray(prefix) {
        var out = [];
        for (var k in page.details) {
            if (k === prefix || k.indexOf(prefix + "[") === 0) {
                var v = String(page.details[k] || "").trim();
                if (v !== "" && out.indexOf(v) < 0) out.push(v);
            }
        }
        return out;
    }
    function listValue(prefix) {
        return page.listArray(prefix).join(", ");
    }
    function hostPort(h, p) {
        return h !== "" ? (p !== "" && p !== "0" ? h + ":" + p : h) : "";
    }
    function parse(text) {
        var out = {}, lines = String(text || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (line === "") continue;
            var eq = line.indexOf("="), colon = line.indexOf(":");
            var at = (eq >= 0 && (colon < 0 || eq < colon)) ? eq : colon;
            if (at <= 0) continue;
            var key = line.substring(0, at);
            var val = line.substring(at + 1).replace(/\\:/g, ":").replace(/\\\\/g, "\\");
            out[key] = out[key] === undefined ? val : String(out[key]) + ", " + val;
        }
        return out;
    }
    function splitNonEmpty(raw) {
        var parts = String(raw || "").split(/[\s,;]+/), out = [];
        for (var i = 0; i < parts.length; i++) {
            var p = parts[i].trim();
            if (p !== "" && out.indexOf(p) < 0) out.push(p);
        }
        return out;
    }
    function hydrate() {
        page.autoConnect = page.value("autoconnect") !== "no";
        var cm = page.value("cloned_mac").toLowerCase();
        page.privateMacIndex = cm === "random" ? 2 : (cm === "stable" ? 1 : 0);
        var mt = page.value("metered").toLowerCase();
        page.lowDataMode = (mt === "yes" || mt === "1");

        var m4 = page.value("ipv4_method").toLowerCase();
        page.ipv4MethodIndex = m4 === "manual" ? 1 : (m4 === "link-local" ? 2 : (m4 === "disabled" ? 3 : 0));
        var cfgAddr = page.value("ipv4_addresses").split(",")[0].trim();
        page.ipv4AddressInput = cfgAddr !== "" ? cfgAddr.split("/")[0] : page.ipv4Display;
        page.ipv4MaskInput = page.value("live_mask") !== "" ? page.value("live_mask") : "255.255.255.0";
        page.ipv4GatewayInput = page.value("ipv4_gateway_cfg") !== ""
            ? page.value("ipv4_gateway_cfg") : page.value("IP4.GATEWAY");
        page.dhcpClientId = page.value("ipv4_dhcp_client_id");

        var m6 = page.value("ipv6_method").toLowerCase();
        page.ipv6MethodIndex = m6 === "link-local" ? 1 : ((m6 === "disabled" || m6 === "ignore") ? 2 : 0);

        var cfgDns = page.splitNonEmpty(page.value("ipv4_dns_cfg"));
        page.dnsCustom = cfgDns.length > 0;
        page.dnsList = page.dnsCustom ? cfgDns : page.listArray("IP4.DNS");
        var cfgSearch = page.splitNonEmpty(page.value("ipv4_dns_search_cfg"));
        page.searchDomains = cfgSearch.length > 0 ? cfgSearch : page.listArray("IP4.DOMAIN");

        var pm = page.value("proxy_method").toLowerCase();
        var pac = page.value("proxy_pac_url");
        page.gsettingsProxy = page.value("gsettings_proxy") === "1";
        var gsMode = page.value("gs_mode");
        page.proxyPacUrl = pac !== "" ? pac : page.value("gs_pac");
        page.proxyPacEnabled = (pm === "auto" || gsMode === "auto") && page.proxyPacUrl !== "";
        page.proxyAutoDiscovery = (pm === "auto" || gsMode === "auto") && !page.proxyPacEnabled;

        page.httpProxyHost = page.hostPort(page.value("gs_http_host"), page.value("gs_http_port"));
        page.httpProxyEnabled = gsMode === "manual" && page.httpProxyHost !== "";
        page.httpsProxyHost = page.hostPort(page.value("gs_https_host"), page.value("gs_https_port"));
        page.httpsProxyEnabled = gsMode === "manual" && page.httpsProxyHost !== "";
        page.socksProxyHost = page.hostPort(page.value("gs_socks_host"), page.value("gs_socks_port"));
        page.socksProxyEnabled = gsMode === "manual" && page.socksProxyHost !== "";
        page.proxyBypass = page.value("gs_ignore");

        var mtuNum = parseInt(page.value("mtu"), 10);
        page.mtuManual = !isNaN(mtuNum) && mtuNum > 0;
        page.mtuValue = page.mtuManual ? mtuNum : 1500;
        page.dirty = false;
    }
    function lastUsed() {
        var raw = Number(page.value("lastused"));
        if (!isFinite(raw) || raw <= 0) return I18n.tr("Never");
        return new Date(raw * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat);
    }
    function refresh() {
        page.actionError = "";
        if (page.ssid !== "" && !detailProc.running) detailProc.running = true;
    }
    function disconnect() {
        if (page.ssid === "" || actionProc.running) return;
        page.actionError = "";
        actionProc.command = ["nmcli", "connection", "down", "id", page.ssid];
        actionProc.running = true;
    }
    function renewDhcp() {
        if (page.ssid === "" || actionProc.running) return;
        page.actionError = "";
        actionProc.command = ["sh", page.ctlScript, "wifi-renew", page.ssid];
        actionProc.running = true;
    }
    function forget() {
        if (page.ssid === "" || actionProc.running) return;
        if (!page.confirmForget) { page.confirmForget = true; return; }
        page.actionError = "";
        actionProc.command = ["nmcli", "connection", "delete", "id", page.ssid];
        page.forgetting = true;
        actionProc.running = true;
    }
    function applyChanges() {
        if (page.ssid === "" || applyProc.running) return;
        page.actionError = "";
        page.saving = true;
        var macModes = ["permanent", "stable", "random"];
        var m4Modes = ["auto", "manual", "link-local", "disabled"];
        var m6Modes = ["auto", "link-local", "disabled"];
        applyProc.command = [
            "sh", page.ctlScript, "wifi-apply", page.ssid,
            "autoconnect=" + (page.autoConnect ? "yes" : "no"),
            "metered=" + (page.lowDataMode ? "yes" : "no"),
            "cloned_mac=" + macModes[page.privateMacIndex],
            "mtu=" + (page.mtuManual ? String(page.mtuValue) : "auto"),
            "ipv4_method=" + m4Modes[page.ipv4MethodIndex],
            "ipv4_ip=" + page.ipv4AddressInput.trim(),
            "ipv4_mask=" + page.ipv4MaskInput.trim(),
            "ipv4_gw=" + page.ipv4GatewayInput.trim(),
            "dhcp_id=" + page.dhcpClientId.trim(),
            "ipv6_method=" + m6Modes[page.ipv6MethodIndex],
            "dns_custom=" + (page.dnsCustom ? "1" : "0"),
            "dns_list=" + page.dnsList.join(","),
            "dns_search=" + page.searchDomains.join(","),
            "proxy_auto=" + (page.proxyAutoDiscovery ? "1" : "0"),
            "proxy_pac=" + (page.proxyPacEnabled ? "1" : "0"),
            "proxy_pac_url=" + page.proxyPacUrl.trim(),
            "http_on=" + (page.httpProxyEnabled ? "1" : "0"),
            "http_srv=" + page.httpProxyHost.trim(),
            "https_on=" + (page.httpsProxyEnabled ? "1" : "0"),
            "https_srv=" + page.httpsProxyHost.trim(),
            "socks_on=" + (page.socksProxyEnabled ? "1" : "0"),
            "socks_srv=" + page.socksProxyHost.trim(),
            "bypass=" + page.proxyBypass.trim(),
            "reapply=" + (page.isConnected ? "1" : "0")
        ];
        applyProc.running = true;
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
        page.dirty = true;
    }

    Component.onCompleted: refresh()
    onRoutePropsChanged: {
        page.details = ({});
        page.confirmForget = false;
        page.forgetting = false;
        page.dirty = false;
        page.tab = 0;
        refresh();
    }

    Process {
        id: detailProc
        command: ["sh", page.ctlScript, "wifi-details", page.ssid]
        stdout: StdioCollector {
            onStreamFinished: {
                page.details = page.parse(text);
                page.hydrate();
            }
        }
        onExited: code => {
            if (code !== 0) {
                page.details = ({});
                page.actionError = code === 127
                    ? I18n.tr("NetworkManager (nmcli) is not installed.")
                    : I18n.tr("Could not read the connection details.");
            } else {
                page.actionError = "";
            }
        }
    }

    Process {
        id: actionProc
        onExited: code => {
            if (code !== 0) {
                page.actionError = I18n.tr("The network operation failed.");
                page.forgetting = false;
                page.confirmForget = false;
                return;
            }
            if (page.forgetting) {
                page.forgetting = false;
                if (page.ctx) page.ctx.pop();
            } else {
                detailProc.running = true;
            }
        }
    }

    Process {
        id: applyProc
        stderr: StdioCollector { id: applyErr }
        onExited: code => {
            page.saving = false;
            if (code !== 0) {
                var detail = String(applyErr.text || "").replace(/\s+/g, " ").trim();
                page.actionError = detail !== "" ? detail : I18n.tr("Could not save network settings.");
                return;
            }
            page.dirty = false;
            page.refresh();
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
                    onActivated: i => { page.privateMacIndex = i; page.dirty = true; }
                }
            }
            Field {
                title: I18n.tr("Wi-Fi address")
                Label {
                    width: implicitWidth
                    text: page.value("active_mac") || page.value("hw_mac") || "—"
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
                    text: page.value("IP4.GATEWAY") !== "" ? page.value("IP4.GATEWAY") : "—"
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
                    text: page.value("live_mask") !== "" ? page.value("live_mask") : "—"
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
                    text: page.value("IP4.GATEWAY") !== "" ? page.value("IP4.GATEWAY") : "—"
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
                visible: page.listValue("IP6.ADDRESS") !== ""
                title: I18n.tr("IPv6 Address")
                Label {
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideRight
                    text: page.listValue("IP6.ADDRESS")
                    font.pixelSize: Theme.type.body
                }
            }
            Field {
                visible: page.value("IP6.GATEWAY") !== ""
                title: I18n.tr("Router")
                Label {
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideRight
                    text: page.value("IP6.GATEWAY")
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
                    text: page.value("hw_mac") !== "" ? page.value("hw_mac") : "—"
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
                        if (!page.mtuManual) page.mtuValue = 1500;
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
                    text: String(page.mtuValue)
                    onTextChanged: {
                        if (!focused) return;
                        var n = parseInt(text, 10);
                        if (!isNaN(n) && n >= 576 && n <= 9000) page.mtuValue = n;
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
