import QtQuick
import UI
import "../.."
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: page.deviceName !== "" ? page.deviceName : I18n.tr("Bluetooth Device")
    description: I18n.tr("Connection state, device type, address and pairing options.")

    readonly property string mac: routeProps && routeProps.mac !== undefined ? String(routeProps.mac) : ""
    readonly property string initialName: routeProps && routeProps.name !== undefined ? String(routeProps.name) : ""
    readonly property string initialIcon: routeProps && routeProps.icon !== undefined ? String(routeProps.icon) : ""
    readonly property var bar: ctx ? ctx.bar : null

    readonly property var device: {
        var list = page.bar ? page.bar.btDevices : [];
        return list.find(d => String(d.mac) === page.mac) || null;
    }
    readonly property string deviceName: page.device ? String(page.device.name)
                                         : (page.initialName !== "" ? page.initialName : page.mac)
    readonly property string btError: page.bar ? String(page.bar.btError || "") : ""
    property bool confirmForget: false
    // Removal is async; treat disappearance after a forget request as success.
    property bool forgetPending: false
    readonly property bool forgot: page.forgetPending && !page.device && page.btError === ""

    property bool btCtlAvailable: false
    property string btIconRaw: ""
    property string btModalias: ""
    property bool btTrusted: false
    property string trustError: ""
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

    readonly property string deviceTypeLabel: {
        var ic = (page.btIconRaw || (page.device ? page.device.icon : "") || page.initialIcon || "").toLowerCase();
        if (ic.indexOf("headset") >= 0) return I18n.tr("Headset");
        if (ic.indexOf("headphone") >= 0) return I18n.tr("Headphones");
        if (ic.indexOf("speaker") >= 0 || ic.indexOf("audio-card") >= 0) return I18n.tr("Speaker");
        if (ic.indexOf("keyboard") >= 0) return I18n.tr("Keyboard");
        if (ic.indexOf("mouse") >= 0 || ic.indexOf("trackpad") >= 0) return I18n.tr("Mouse");
        if (ic.indexOf("gaming") >= 0 || ic.indexOf("gamepad") >= 0) return I18n.tr("Game Controller");
        if (ic.indexOf("phone") >= 0) return I18n.tr("Phone");
        if (ic.indexOf("computer") >= 0) return I18n.tr("Computer");
        return I18n.tr("Other");
    }
    readonly property string versionLabel: {
        var m = /d([0-9A-Fa-f]{4})/.exec(page.btModalias);
        if (!m) return "";
        return parseInt(m[1].slice(0, 2), 16) + "." + parseInt(m[1].slice(2, 3), 16) + "." + parseInt(m[1].slice(3, 4), 16);
    }

    function applyInfo(info) {
        if (!info) return;
        page.btCtlAvailable = info.available === true && info.found === true;
        if (info.found) {
            page.btIconRaw = String(info.icon || "");
            page.btModalias = String(info.modalias || "");
            page.btTrusted = info.trusted === true;
        }
    }
    function loadInfo() {
        if (page.mac === "") return;
        NetworkBridge.refreshBtInfo(page.mac);
    }
    function setTrusted(on) {
        if (page.mac === "") return;
        page.trustError = "";
        page.btTrusted = on;
        page.trackOp("btSetTrusted");
        NetworkBridge.btSetTrusted(page.mac, on);
    }
    function forget() {
        if (!page.bar || page.mac === "") return;
        if (!page.confirmForget) { page.confirmForget = true; return; }
        page.confirmForget = false;
        page.forgetPending = true;
        page.bar.forgetBt(page.mac);
    }

    Component.onCompleted: {
        if (page.bar) page.bar.refreshBt();
        page.loadInfo();
    }
    Component.onDestruction: NetworkBridge.cancelPending()
    onMacChanged: {
        page.confirmForget = false;
        page.forgetPending = false;
        page.btIconRaw = "";
        page.btModalias = "";
        page.loadInfo();
    }

    Connections {
        target: NetworkBridge
        function onBtInfoReady(mac, info) {
            if (page.mac !== "" && mac === page.mac)
                page.applyInfo(info);
        }
        function onBluetoothChanged() {
            page.loadInfo();
        }
        function onOperationFinished(op, ok, error) {
            if (!page.consumeOp(op)) return;
            if (!ok) {
                var detail = String(error || "").replace(/\s+/g, " ").trim();
                page.trustError = detail !== "" ? detail : I18n.tr("Could not update device trust state.");
                page.loadInfo();
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Name")
            Label {
                width: Math.min(implicitWidth, 260)
                elide: Text.ElideRight
                text: page.deviceName !== "" ? page.deviceName : "—"
                font.pixelSize: Theme.type.body
            }
        }
    }

    Card {
        Field {
            title: I18n.tr("Device Type")
            Label {
                width: implicitWidth
                text: page.deviceTypeLabel
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.versionLabel !== ""
            title: I18n.tr("Version")
            Label {
                width: implicitWidth
                text: page.versionLabel
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            title: I18n.tr("Status")
            Label {
                width: implicitWidth
                text: !page.device ? I18n.tr("Not available")
                      : (page.device.connected ? I18n.tr("Connected")
                         : (page.device.paired ? I18n.tr("Not Connected") : I18n.tr("Not paired")))
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.mac !== ""
            title: I18n.tr("Address")
            Label {
                width: implicitWidth
                text: page.mac
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.device && page.device.bat !== ""
            title: I18n.tr("Battery")
            Label {
                width: implicitWidth
                text: page.device ? page.device.bat + "%" : ""
                font.pixelSize: Theme.type.body
            }
        }
        Field {
            visible: page.btCtlAvailable && page.mac !== "" && !page.forgot
            title: I18n.tr("Trusted")
            subtitle: I18n.tr("Allow this device to reconnect automatically.")
            Toggle {
                checked: page.btTrusted
                onToggled: v => page.setTrusted(v)
            }
        }
    }

    Label {
        visible: page.forgot
        text: I18n.tr("The device was removed. You can pair it again from the Bluetooth page.")
        secondary: false
    }

    Label {
        visible: page.btError !== "" || page.trustError !== ""
        text: page.btError !== "" ? page.btError : page.trustError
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
                visible: page.device && page.device.paired && !page.forgot
                variant: "destructive"
                text: page.confirmForget ? I18n.tr("Forget Device") : I18n.tr("Forget This Device…")
                enabled: page.bar && page.bar.btBusy === ""
                onClicked: page.forget()
            }
            Button {
                visible: page.confirmForget
                text: I18n.tr("Cancel")
                onClicked: page.confirmForget = false
            }
            Button {
                visible: page.device && !page.forgot
                text: page.device && page.device.connected ? I18n.tr("Disconnect") : I18n.tr("Connect")
                enabled: page.bar && page.bar.btBusy === ""
                onClicked: if (page.bar && page.device) page.bar.connectBt(page.mac, page.device.connected)
            }
        }

        Button {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            variant: "primary"
            text: I18n.tr("Done")
            onClicked: if (page.ctx) page.ctx.pop()
        }
    }
}
