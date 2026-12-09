pragma Singleton
import QtQuick

QtObject {
    property var addresses: ({})
    property var rfkillState: ({})
    property var calls: []
    property bool setRfkillSucceeds: true
    signal rfkillChanged()

    function ipv4Address(iface) {
        var key = String(iface || "");
        calls.push(["ipv4Address", key]);
        return addresses[key] || "";
    }

    function ipv4Addresses() {
        calls.push(["ipv4Addresses"]);
        var out = {};
        for (var k in addresses) {
            if (k !== "" && addresses[k]) out[k] = addresses[k];
        }
        return out;
    }

    function rfkillBlocked(type) {
        var key = String(type || "");
        calls.push(["rfkillBlocked", key]);
        return rfkillState[key] === true;
    }

    function setRfkill(type, blocked) {
        var key = String(type || "");
        calls.push(["setRfkill", key, !!blocked]);
        if (!setRfkillSucceeds) return false;
        if (key === "all") {
            rfkillState = { wlan: !!blocked, bluetooth: !!blocked };
        } else {
            var next = {};
            for (var k in rfkillState) next[k] = rfkillState[k];
            next[key] = !!blocked;
            rfkillState = next;
        }
        return true;
    }

    function reset() {
        addresses = ({});
        rfkillState = ({});
        calls = [];
        setRfkillSucceeds = true;
    }
}
