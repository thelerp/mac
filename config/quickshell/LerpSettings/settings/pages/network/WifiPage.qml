import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Wi-Fi")
    description: I18n.tr("Wireless networks, saved connections and signal quality.")
    helpUrl: "https://wiki.archlinux.org/title/NetworkManager"
    footerRight: [
        Button {
            text: I18n.tr("Advanced…")
            onClicked: page.openAdvanced()
        }
    ]

    readonly property var bar: ctx ? ctx.bar : null
    readonly property var nets: bar ? bar.wifiNets : []
    readonly property var saved: nets.filter(n => n.saved || n.inUse)
    readonly property var nearby: nets.filter(n => !n.saved && !n.inUse)
    readonly property var activeNet: nets.find(n => n.inUse) || null

    property bool wifiEnabled: false
    property int askJoinIndex: 1          // 0 Off, 1 Notify, 2 Ask
    property int askHotspotIndex: 1       // 0 Never, 1 Ask To Join, 2 Automatic
    property string wifiMac: ""
    property var advKnown: []
    property bool advLoading: false
    property string advError: ""
    property string actionError: ""
    property bool _reloadAdvAfterAction: false
    property var _pendingOps: ({})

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

    function signalBars(pct) {
        var p = Number(pct) || 0;
        return p >= 67 ? 3 : (p >= 34 ? 2 : (p > 0 ? 1 : 0));
    }
    function join(net) {
        if (!bar || !net || net.inUse) return;
        if (net.saved || !net.secure) {
            bar.connectWifi(net.ssid, "");
        } else {
            ctx.dock.closeSettings();
            bar.wifiJoin(net.ssid);
        }
    }
    function joinOther() {
        if (!page.bar) return;
        if (page.ctx) page.ctx.dock.closeSettings();
        page.bar.wifiJoin("");
    }
    function knownAction(net, idx) {
        if (!net) return;
        if (idx === 0) {
            if (page.ctx) page.ctx.push("wifi-details", { ssid: net.ssid });
        } else if (idx === 1) {
            if (net.inUse) {
                page.actionError = "";
                page.trackOp("activateConnection");
                NetworkBridge.activateConnection(net.ssid, false);
            } else {
                page.join(net);
            }
        } else if (idx === 3) {
            page.actionError = "";
            page.trackOp("deleteConnection");
            NetworkBridge.deleteConnection(net.ssid);
        }
    }
    function advKnownAction(entry, idx) {
        if (!entry) return;
        if (idx === 0) {
            page.actionError = "";
            page._reloadAdvAfterAction = true;
            page.trackOp("setConnectionAutoconnect");
            NetworkBridge.setConnectionAutoconnect(entry.uuid || entry.name, !entry.autoconnect);
        } else if (idx === 1) {
            advSheet.close();
            if (page.ctx) page.ctx.push("wifi-details", { ssid: entry.name });
        } else if (idx === 3) {
            page.actionError = "";
            page._reloadAdvAfterAction = true;
            page.trackOp("deleteConnection");
            NetworkBridge.deleteConnection(entry.uuid || entry.name);
        }
    }
    function setAskJoin(i) {
        page.askJoinIndex = i;
        page.actionError = "";
        page.trackOp("setWifiDeviceAutoconnect");
        NetworkBridge.setWifiDeviceAutoconnect(i !== 0);
    }
    function setAskHotspot(i) {
        page.askHotspotIndex = i;
        page.actionError = "";
        page.trackOp("setHotspotAutoconnect");
        NetworkBridge.setHotspotAutoconnect(i === 2);
    }
    function applyWifiState(st) {
        if (!st || !st.available) return;
        page.wifiEnabled = st.enabled === true;
        if (st.mac) page.wifiMac = String(st.mac);
        if (st.autoconnect !== undefined) {
            if (!st.autoconnect) page.askJoinIndex = 0;
            else if (page.askJoinIndex === 0) page.askJoinIndex = 1;
        }
    }
    function loadState() {
        NetworkBridge.refreshWifiState();
    }
    function applyAdvanced(adv) {
        page.advLoading = false;
        if (!adv || !adv.available) {
            page.advKnown = [];
            page.advError = I18n.tr("NetworkManager is not available.");
            return;
        }
        if (adv.mac) page.wifiMac = String(adv.mac);
        var list = adv.known || [];
        var rows = [];
        for (var i = 0; i < list.length; i++) {
            var item = list[i];
            rows.push({
                name: String(item.name || ""),
                ssid: String(item.ssid || ""),
                uuid: String(item.uuid || ""),
                security: String(item.security || ""),
                autoconnect: item.autoconnect === true,
                active: item.active === true,
                secure: item.secure === true
            });
        }
        page.advKnown = rows;
    }
    function loadAdvanced() {
        page.advError = "";
        page.advLoading = true;
        NetworkBridge.refreshWifiAdvanced();
    }
    function openAdvanced() {
        page.loadAdvanced();
        advSheet.open();
    }

    Component.onCompleted: {
        if (page.bar && page.bar.wifiOn) page.bar.scanWifi();
        page.loadState();
    }
    Component.onDestruction: {
        if (page.bar) page.bar.stopWifiScan();
        NetworkBridge.cancelPending();
    }

    Connections {
        target: NetworkBridge
        function onWifiStateReady(state) {
            page.applyWifiState(state);
        }
        function onWifiAdvancedReady(info) {
            page.applyAdvanced(info);
        }
        function onNetworkChanged() {
            page.loadState();
            if (advSheet.opened) page.loadAdvanced();
        }
        function onOperationFinished(op, ok, error) {
            if (!page.consumeOp(op)) return;
            if (!ok) {
                var detail = String(error || "").replace(/\s+/g, " ").trim();
                page.actionError = detail !== "" ? detail : I18n.tr("The Wi-Fi operation failed.");
                if (op === "setWifiEnabled" || op === "setWifiDeviceAutoconnect") {
                    page.loadState();
                }
            }
            if (page._reloadAdvAfterAction) {
                page._reloadAdvAfterAction = false;
                page.loadAdvanced();
            }
        }
    }

    Card {
        PaneHeaderRow {
            wg: "wifi"
            c1: Theme.glyph.c1
            c2: Theme.glyph.c2
            title: I18n.tr("Wi-Fi")
            description: I18n.tr("Set up Wi-Fi to wirelessly connect to the internet. Turn on Wi-Fi, then choose a network to join.")
                         + " <a href=\"https://wiki.archlinux.org/title/NetworkManager\">"
                         + I18n.tr("Learn More…") + "</a>"
            Toggle {
                large: true
                checked: page.bar ? page.bar.wifiOn : page.wifiEnabled
                onToggled: v => {
                    if ((page.bar ? page.bar.wifiOn : page.wifiEnabled) !== v) {
                        page.actionError = "";
                        page.wifiEnabled = v;
                        page.trackOp("setWifiEnabled");
                        NetworkBridge.setWifiEnabled(v);
                    }
                }
            }
        }

        Field {
            visible: page.bar && page.bar.wifiOn && page.bar.wifiSsid !== ""
            highlight: page.routeProps.focus === "wifi.current"
            title: page.bar ? page.bar.wifiSsid : ""
            subtitle: "<font color=\"" + Theme.colors.ok + "\">\u25cf</font> " + I18n.tr("Connected")
            Row {
                spacing: 10
                WGlyph {
                    visible: !page.activeNet || page.activeNet.secure
                    width: 13; height: 13
                    kind: "lock"
                    color: Theme.colors.text
                    anchors.verticalCenter: parent.verticalCenter
                }
                WGlyph {
                    width: 15; height: 15
                    kind: "wifi"
                    level: page.activeNet ? page.signalBars(page.activeNet.signal) : 3
                    color: Theme.colors.text
                    anchors.verticalCenter: parent.verticalCenter
                }
                Button {
                    text: I18n.tr("Details…")
                    onClicked: if (page.ctx) page.ctx.push("wifi-details", { ssid: page.bar.wifiSsid })
                }
            }
        }

        Field {
            visible: page.bar && page.bar.wifiOn && page.bar.wifiSsid === ""
            highlight: page.routeProps.focus === "wifi.toggle"
            title: I18n.tr("Not Connected")
            subtitle: "<font color=\"" + Theme.colors.text3 + "\">\u25cf</font> "
                      + I18n.tr("Choose a network below to connect.")
        }
    }

    Section {
        visible: page.bar && page.bar.wifiOn && page.saved.length > 0
        title: page.saved.length === 1 ? I18n.tr("Known Network") : I18n.tr("Known Networks")

        Repeater {
            model: page.saved
            delegate: Field {
                required property var modelData
                clickable: !modelData.inUse
                onClicked: page.join(modelData)
                leading: WGlyph {
                    visible: modelData.inUse
                    width: 13; height: 13
                    kind: "check"
                    color: Theme.colors.text
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                title: modelData.ssid
                Row {
                    spacing: 10
                    WGlyph {
                        visible: modelData.secure
                        width: 13; height: 13
                        kind: "lock"
                        color: Theme.colors.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    WGlyph {
                        width: 15; height: 15
                        kind: "wifi"
                        level: page.signalBars(modelData.signal)
                        color: Theme.colors.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PullDownButton {
                        variant: "circle"
                        glyph: "dots"
                        label: modelData.ssid
                        anchors.verticalCenter: parent.verticalCenter
                        model: [
                            I18n.tr("Network Settings…"),
                            modelData.inUse ? I18n.tr("Disconnect") : I18n.tr("Connect"),
                            "-",
                            I18n.tr("Forget This Network…")
                        ]
                        onActivated: idx => page.knownAction(modelData, idx)
                    }
                }
            }
        }
    }

    Section {
        visible: page.bar && page.bar.wifiOn
        title: I18n.tr("Other Networks")
        headerAccessory: Spinner {
            running: !!(page.bar && page.bar.wifiScanning)
            visible: running
            size: 15
        }

        Repeater {
            model: page.nearby
            delegate: Field {
                required property var modelData
                clickable: true
                onClicked: page.join(modelData)
                title: modelData.ssid
                Row {
                    spacing: 10
                    WGlyph {
                        visible: modelData.secure
                        width: 13; height: 13
                        kind: "lock"
                        color: Theme.colors.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    WGlyph {
                        width: 15; height: 15
                        kind: "wifi"
                        level: page.signalBars(modelData.signal)
                        color: Theme.colors.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PullDownButton {
                        variant: "circle"
                        glyph: "dots"
                        label: modelData.ssid
                        anchors.verticalCenter: parent.verticalCenter
                        model: [modelData.secure ? I18n.tr("Join…") : I18n.tr("Connect")]
                        onActivated: idx => page.join(modelData)
                    }
                }
            }
        }

        Field {
            highlight: page.routeProps.focus === "wifi.scan"
            visible: page.nearby.length === 0
            title: page.bar && page.bar.wifiScanning
                   ? I18n.tr("Searching for networks…")
                   : I18n.tr("No other networks found")
            subtitle: I18n.tr("Move closer to the access point, then scan again.")
        }
    }

    Item {
        visible: page.bar && page.bar.wifiOn
        width: parent.width
        height: Theme.control.buttonHeight
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Button {
                text: I18n.tr("Scan Again")
                enabled: page.bar && page.bar.wifiOn && !page.bar.wifiScanning
                onClicked: if (page.bar) page.bar.scanWifi()
            }
            Button {
                text: I18n.tr("Other…")
                enabled: page.bar && page.bar.wifiOn
                onClicked: page.joinOther()
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Ask to join networks")
            subtitle: I18n.tr("Known networks will be joined automatically. If no known networks are available, you will be notified of available networks.")
            SPopUp {
                label: I18n.tr("Ask to join networks")
                model: [I18n.tr("Off"), I18n.tr("Notify"), I18n.tr("Ask")]
                current: page.askJoinIndex
                onActivated: i => page.setAskJoin(i)
            }
        }
        Field {
            title: I18n.tr("Ask to join hotspots")
            subtitle: I18n.tr("Allow this computer to automatically discover nearby personal hotspots when no Wi-Fi network is available.")
            SPopUp {
                label: I18n.tr("Ask to join hotspots")
                model: [I18n.tr("Never"), I18n.tr("Ask To Join"), I18n.tr("Automatic")]
                current: page.askHotspotIndex
                onActivated: i => page.setAskHotspot(i)
            }
        }
    }

    Label {
        visible: page.actionError !== ""
        text: page.actionError
        secondary: false
    }

    Sheet {
        id: advSheet
        title: I18n.tr("Advanced")
        primaryText: I18n.tr("Done")

        Card {
            Field {
                title: I18n.tr("Wi-Fi MAC address")
                Label {
                    width: implicitWidth
                    text: page.wifiMac !== "" ? page.wifiMac : I18n.tr("Unavailable")
                    font.pixelSize: Theme.type.body
                }
            }
        }

        Section {
            title: I18n.tr("Known Networks")
            headerAccessory: Spinner {
                running: page.advLoading
                visible: running
                size: 14
            }

            Repeater {
                model: page.advKnown
                delegate: Field {
                    required property var modelData
                    leading: WGlyph {
                        visible: modelData.secure
                        width: 13; height: 13
                        kind: "lock"
                        color: Theme.colors.text
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                    title: modelData.name
                    subtitle: modelData.security + (modelData.active ? " · " + I18n.tr("Connected") : "")
                    PullDownButton {
                        variant: "circle"
                        glyph: "dots"
                        label: modelData.name
                        model: [
                            { text: I18n.tr("Auto-Join"), checked: modelData.autoconnect },
                            I18n.tr("Network Settings…"),
                            "-",
                            I18n.tr("Remove From List")
                        ]
                        onActivated: idx => page.advKnownAction(modelData, idx)
                    }
                }
            }

            Field {
                visible: !page.advLoading && page.advKnown.length === 0
                title: page.advError !== "" ? I18n.tr("Known networks unavailable") : I18n.tr("No known networks")
                subtitle: page.advError !== "" ? page.advError : I18n.tr("Saved Wi-Fi networks will appear here.")
            }
        }
    }
}
