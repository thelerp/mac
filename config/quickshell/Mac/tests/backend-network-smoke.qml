// Offscreen behaviour smoke for services/NetworkService.qml.
//
// Instantiates the real singleton against a writable fake Networking module,
// a manual clock (Quickshell.Timer shadow) and a fake `ip` process
// (tests/qml-stubs-backend-network). It drives device selection, Wi-Fi rows,
// address parsing, scan lifetime, join/disconnect watchdogs, radio writes,
// errors/no-ops and the no-persistence rule. No NetworkManager, no nmcli, no
// shell, no Wayland.
import QtQuick
import Quickshell
import Quickshell.Networking
import LerpSystem

Item {
    id: host
    visible: false

    property var service: null

    FakeNetworkModel { id: deviceModel }
    FakeNetworkModel { id: wlanNets }
    FakeNetworkModel { id: wlan2Nets }

    FakeNetwork {
        id: home1
        name: "Home"
        signalStrength: 0.5
        security: WifiSecurityType.Wpa2Psk
        connected: true
        known: true
    }
    FakeNetwork {
        id: home2
        name: "Home"
        signalStrength: 0.8
        security: WifiSecurityType.Open
    }
    FakeNetwork {
        id: cafe
        name: "Cafe"
        signalStrength: 0.3
        security: WifiSecurityType.Open
    }
    FakeNetwork {
        id: saved
        name: "Saved"
        signalStrength: 0.1
        security: WifiSecurityType.WpaPsk
        known: true
    }
    FakeNetwork {
        id: weak
        name: "Weak"
        signalStrength: 0.05
    }
    FakeNetwork {
        id: mystery
        name: "Mystery"
        signalStrength: 0.07
    }
    FakeNetwork { id: emptyName; name: ""; signalStrength: 1.0 }
    FakeNetwork {
        id: other
        name: "Other"
        signalStrength: 1.0
        connected: true
    }

    FakeDevice { id: wlan0; type: DeviceType.Wifi; name: "wlan0"; networks: wlanNets }
    FakeDevice { id: wlan1; type: DeviceType.Wifi; name: "wlan1"; networks: wlan2Nets }
    FakeDevice { id: eth0; type: DeviceType.Wired; name: "eth0" }
    FakeDevice { id: eth1; type: DeviceType.Wired; name: "eth1"; connected: true }

    function check(ok, message) {
        if (!ok) throw new Error(message);
    }
    function eq(actual, expected, message) {
        if (actual !== expected)
            throw new Error(message + ": got " + actual + " (" + typeof actual + "), expected " + expected);
    }
    function json(value) { return JSON.stringify(value); }
    function makeService() {
        var component = Qt.createComponent("services/NetworkService.qml");
        if (component.status !== Component.Ready)
            throw new Error("NetworkService did not compile: " + component.errorString());
        var object = component.createObject(host);
        if (!object) throw new Error("NetworkService could not be instantiated");
        return object;
    }
    function row(rows, ssid) {
        for (var i = 0; i < rows.length; i++) if (rows[i].ssid === ssid) return rows[i];
        return null;
    }
    function rowKeys(rows) {
        var keys = [];
        for (var i = 0; i < rows.length; i++) {
            var names = [];
            for (var key in rows[i]) names.push(key);
            keys.push(names.sort().join(","));
        }
        return keys.join(";");
    }
    function completeJoin(network) { network.connected = true; }
    function allDisconnected() {
        home1.connected = false;
        home2.connected = false;
        cafe.connected = false;
        saved.connected = false;
        weak.connected = false;
        mystery.connected = false;
    }

    function run() {
        FakeClock.reset();
        FakeNetworkLog.reset();
        NetworkHelpers.reset();
        Quickshell.reset();

        allDisconnected();
        home1.connected = true;
        home1.signalStrength = 0.5;
        wlanNets.values = [home1, home2, cafe, saved, weak, mystery, emptyName];
        wlan2Nets.values = [other];
        wlan0.scannerEnabled = false;
        wlan1.scannerEnabled = false;
        deviceModel.values = [wlan0, wlan1, eth0, eth1];
        Networking.devices = deviceModel;
        Networking.backend = NetworkBackendType.NetworkManager;
        Networking.wifiEnabled = true;
        Networking.wifiHardwareEnabled = true;
        service = makeService();

        // ── devices and radio ────────────────────────────────────────
        eq(service.devices.length, 4, "device model length");
        eq(service.wifiDevices.length, 2, "Wi-Fi device filter");
        eq(service.wiredDevices.length, 2, "wired device filter");
        eq(service.wifiDevice, wlan0, "first Wi-Fi device in module order");
        eq(service.wiredDevice, eth1, "connected wired device wins");
        eq(service.ethernetUp, true, "ethernetUp with a connected wired device");
        eq(service.available, true, "NetworkManager backend availability");
        eq(service.wifiOn, true, "strict wifiOn");
        eq(service.wifiHardwareEnabled, true, "wifiHardwareEnabled pass-through");
        Networking.wifiEnabled = "true";
        eq(service.wifiOn, false, "wifiOn must require a strict true");
        Networking.wifiEnabled = true;
        Networking.wifiHardwareEnabled = false;
        eq(service.wifiHardwareEnabled, false, "wifiHardwareEnabled is not live");
        Networking.wifiHardwareEnabled = true;
        Networking.backend = NetworkBackendType.None;
        eq(service.available, false, "non-NetworkManager backend availability");
        Networking.backend = NetworkBackendType.NetworkManager;

        // ── active network and Wi-Fi rows ───────────────────────────
        eq(service.wifiSsid, "Home", "active SSID");
        eq(service.wifiSignal, 50, "active signal");
        eq(service.wifiNets.length, 5, "Wi-Fi row projection length");
        eq(service.wifiNets[0].ssid, "Home", "in-use row first");
        eq(service.wifiNets[1].ssid, "Cafe", "descending signal after in-use");
        eq(service.wifiNets[2].ssid, "Saved", "saved row order");
        eq(service.wifiNets[3].ssid, "Mystery", "unclamped duplicate order");
        eq(service.wifiNets[4].ssid, "Weak", "last row order");
        var homeRow = row(service.wifiNets, "Home");
        eq(homeRow.signal, 80, "duplicate SSID keeps the maximum signal");
        eq(homeRow.secure, true, "duplicate secure is OR-ed");
        eq(homeRow.inUse, true, "duplicate inUse is OR-ed");
        eq(homeRow.saved, true, "duplicate saved is OR-ed");
        eq(row(service.wifiNets, "Cafe").secure, false, "Open is not secure");
        eq(row(service.wifiNets, "Saved").saved, true, "saved/known row");
        eq(row(service.wifiNets, "Weak").secure, true, "undefined security is secure");
        eq(row(service.wifiNets, "Other"), null, "second Wi-Fi device leaked into rows");
        eq(rowKeys(service.wifiNets), "inUse,saved,secure,signal,ssid;inUse,saved,secure,signal,ssid;"
           + "inUse,saved,secure,signal,ssid;inUse,saved,secure,signal,ssid;inUse,saved,secure,signal,ssid",
           "row shape has extra keys");

        // Active network is the first connected row in module order.
        cafe.connected = true;
        eq(service.wifiSsid, "Home", "first connected network wins");
        cafe.connected = false;
        home1.connected = false;
        saved.connected = true;
        eq(service.wifiSsid, "Saved", "active network re-selected after disconnect");
        saved.connected = false;
        home1.connected = true;

        // Signal clamping is only on wifiSignal; row signal stays unclamped.
        home1.signalStrength = 1.2;
        eq(service.wifiSignal, 100, "active signal clamps at 100");
        eq(row(service.wifiNets, "Home").signal, 120, "row signal must not clamp");
        home1.signalStrength = 0.5;

        // ── watched network changes bump netRevision ─────────────────
        var revision = service.netRevision;
        home1.signalStrength = 0.6;
        eq(service.netRevision, revision + 1, "signal change did not bump netRevision");
        revision = service.netRevision;
        home1.connected = false;
        eq(service.netRevision, revision + 1, "connected change did not bump netRevision");
        home1.connected = true;
        revision = service.netRevision;
        saved.known = false;
        eq(service.netRevision, revision + 1, "known change did not bump netRevision");
        saved.known = true;
        revision = service.netRevision;
        cafe.name = "Cafe2";
        eq(service.netRevision, revision + 1, "name change did not bump netRevision");
        cafe.name = "Cafe";
        revision = service.netRevision;
        cafe.state = 2;
        eq(service.netRevision, revision + 1, "state change did not bump netRevision");
        revision = service.netRevision;
        wlanNets.values = [home1, home2, cafe, saved, weak, mystery, emptyName];
        eq(service.netRevision, revision + 1, "model values change did not bump netRevision");
        revision = service.netRevision;
        saved.security = WifiSecurityType.StaticWep;
        eq(service.netRevision, revision, "security-only change must not bump netRevision");

        // ── IPv4 address reader ─────────────────────────────────────
        NetworkHelpers.addresses = { wlan0: "192.168.1.5", eth1: "10.0.0.8" };
        var addrRev = service.addressRevision;
        service.refreshAddresses();
        eq(service.addressRevision, addrRev + 1, "refreshAddresses did not bump addressRevision");
        eq(service.wifiIp, "192.168.1.5", "wifiIp");
        eq(service.wiredIp, "10.0.0.8", "wiredIp");

        NetworkHelpers.addresses = {};
        service.refreshAddresses();
        eq(service.wifiIp, "", "wifiIp after empty addresses");
        eq(service.wiredIp, "", "wiredIp after empty addresses");

        addrRev = service.addressRevision;
        eth1.connected = false;
        eq(service.addressRevision, addrRev + 1, "device connected change did not refresh addresses");
        eq(service.wiredDevice, eth0, "wiredDevice did not fall back to the first wired device");
        eq(service.ethernetUp, false, "ethernetUp with no connected wired device");
        addrRev = service.addressRevision;
        eth1.connected = true;
        eq(service.addressRevision, addrRev + 1, "device reconnect did not refresh addresses");

        addrRev = service.addressRevision;
        deviceModel.values = [wlan0, wlan1, eth0, eth1];
        eq(service.addressRevision, addrRev + 1, "device model change did not refresh addresses");
        NetworkHelpers.addresses = { "wlan-test": "10.1.2.3" };
        addrRev = service.addressRevision;
        wlan0.name = "wlan-test";
        eq(service.addressRevision, addrRev + 1, "device name change did not refresh addresses");
        eq(service.wifiIp, "10.1.2.3", "wifiIp followed the renamed interface");
        wlan0.name = "wlan0";
        NetworkHelpers.addresses = {};
        service.refreshAddresses();

        // Airplane mode via NetworkHelpers.setRfkill.
        Networking.wifiEnabled = true;
        NetworkHelpers.calls = [];
        service.toggleAirplane();
        eq(service.airplane, true, "toggleAirplane on");
        eq(Networking.wifiEnabled, false, "airplane on disabled Wi-Fi");
        eq(NetworkHelpers.rfkillState.wlan, true, "airplane on blocked rfkill");
        service.toggleAirplane();
        eq(service.airplane, false, "toggleAirplane off");
        eq(Networking.wifiEnabled, true, "airplane off restored Wi-Fi");
        eq(NetworkHelpers.rfkillState.wlan, false, "airplane off unblocked rfkill");

        // Hardware rfkill switch events update airplane immediately via rfkillChanged.
        NetworkHelpers.rfkillState = { wlan: true, bluetooth: true };
        NetworkHelpers.rfkillChanged();
        eq(service.airplane, true, "rfkillChanged did not enable airplane mode");
        NetworkHelpers.rfkillState = { wlan: false, bluetooth: false };
        NetworkHelpers.rfkillChanged();
        eq(service.airplane, false, "rfkillChanged did not clear airplane mode");

        // ── scan lifetime ───────────────────────────────────────────
        Networking.wifiEnabled = true;
        eq(service.scanning, false, "scanning must start false");
        service.scanWifi();
        eq(wlan0.scannerEnabled, true, "scanWifi did not enable the scanner");
        eq(service.scanning, true, "scanWifi did not set scanning");
        FakeClock.advance(2499);
        eq(service.scanning, true, "scan flag cleared too early");
        FakeClock.advance(1);
        eq(service.scanning, false, "scan idle did not clear scanning");
        eq(wlan0.scannerEnabled, true, "scan idle must not disable the scanner");

        service.scanWifi();
        FakeClock.advance(2000);
        service.scanWifi();
        FakeClock.advance(1000);
        eq(service.scanning, true, "repeated scan did not restart the idle timer");
        FakeClock.advance(1500);
        eq(service.scanning, false, "restarted scan idle did not fire");

        service.scanWifi();
        service.stopWifiScan();
        eq(service.scanning, false, "stopWifiScan did not clear scanning");
        eq(wlan0.scannerEnabled, false, "stopWifiScan did not disable the scanner");
        FakeClock.advance(10000);
        eq(service.scanning, false, "stopped scan idle fired");

        deviceModel.values = [eth0, eth1];
        service.scanWifi();
        eq(service.scanning, false, "scan with no Wi-Fi device");
        deviceModel.values = [wlan0, wlan1, eth0, eth1];
        Networking.wifiEnabled = false;
        service.scanWifi();
        eq(service.scanning, false, "scan with the radio off");
        Networking.wifiEnabled = true;

        service.scanWifi();
        deviceModel.values = [eth0, eth1];
        eq(service.scanning, true, "device disappearance must not clear the scan flag immediately");
        FakeClock.advance(2500);
        eq(service.scanning, false, "scan idle did not clear after device disappearance");
        deviceModel.values = [wlan0, wlan1, eth0, eth1];

        // ── join: success, state-only, failures, watchdog ───────────
        allDisconnected();
        service.error = "";
        FakeNetworkLog.reset();
        service.connectWifi("Home", "secret");
        eq(service.busy, "Home", "connectWifi busy");
        eq(service.error, "", "connectWifi cleared the error");
        eq(service.connectTarget, home1, "connectTarget identity");
        eq(home1.pskCalls, 1, "connectWithPsk call count");
        eq(home1.lastPsk, "secret", "PSK was not passed unchanged");
        var logCount = FakeNetworkLog.entries.length;
        service.connectWifi("Cafe", "");
        eq(FakeNetworkLog.entries.length, logCount, "second join while busy was not ignored");
        service.disconnectWifi();
        eq(service.disconnecting, false, "disconnect while busy was not ignored");
        home1.connected = true;
        eq(service.busy, "", "connectedChanged did not clear busy");
        eq(service.error, "", "connectedChanged did not clear error");
        FakeClock.advance(30000);
        eq(service.error, "", "join watchdog ran after success");

        cafe.connected = true;
        service.connectWifi("Cafe", "");
        service.error = "keep";
        cafe.state = 2;
        cafe.stateChanged();
        eq(service.busy, "", "stateChanged did not clear busy");
        eq(service.error, "keep", "stateChanged must not clear the error");
        cafe.connected = false;

        weak.connected = false;
        service.connectWifi("Weak", "");
        weak.connectionFailed(ConnectionFailReason.NoSecrets);
        eq(service.error, "Incorrect password.", "NoSecrets error text");
        eq(service.busy, "", "failure did not clear busy");
        eq(service.connectTarget, weak, "failure must keep connectTarget");
        FakeClock.advance(30000);
        eq(service.error, "Incorrect password.", "watchdog ran after failure");

        saved.connected = false;
        service.connectWifi("Saved", "");
        saved.connectionFailed(ConnectionFailReason.Timeout);
        eq(service.error, "Couldn't join the network.", "generic join failure text");
        eq(service.busy, "", "generic failure did not clear busy");

        service.connectWifi("Weak", "");
        FakeClock.advance(29999);
        eq(service.busy, "Weak", "join watchdog fired early");
        FakeClock.advance(1);
        eq(service.error, "Couldn't join the network.", "join watchdog error text");
        eq(service.busy, "", "join watchdog did not clear busy");
        eq(service.connectTarget, weak, "join watchdog must keep connectTarget");
        weak.connectionFailed(ConnectionFailReason.NoSecrets);
        eq(service.error, "Incorrect password.", "late failure after timeout");

        service.connectWifi("Weak", "");
        Networking.wifiEnabled = false;
        eq(service.busy, "Weak", "radio change cancelled the join");
        FakeClock.advance(30000);
        eq(service.error, "Couldn't join the network.", "join watchdog after radio change");
        eq(service.busy, "", "join watchdog after radio change did not clear busy");
        Networking.wifiEnabled = true;

        Networking.backend = NetworkBackendType.None;
        Networking.wifiEnabled = false;
        cafe.connected = false;
        service.connectWifi("Cafe", " ");
        eq(cafe.pskCalls, 1, "join has an available/radio guard");
        eq(cafe.lastPsk, " ", "whitespace password was not passed unchanged");
        cafe.connected = true;
        eq(service.busy, "", "guard-test join did not complete");
        Networking.backend = NetworkBackendType.NetworkManager;
        Networking.wifiEnabled = true;

        service.error = "";
        service.connectWifi("Nope", "x");
        eq(service.error, "Network not found.", "missing SSID error text");
        eq(service.busy, "", "missing SSID set busy");

        mystery.connected = false;
        service.connectWifi("Mystery", "");
        eq(mystery.connectCalls, 1, "empty password did not use plain connect");
        eq(mystery.pskCalls, 0, "empty password used connectWithPsk");
        mystery.connected = true;
        eq(service.busy, "", "plain-connect join did not complete");

        // ── disconnect ─────────────────────────────────────────────
        allDisconnected();
        service.error = "old";
        FakeNetworkLog.reset();
        home1.connected = true;
        service.disconnectWifi();
        eq(service.disconnecting, true, "disconnect did not enter the disconnecting state");
        eq(service.error, "", "disconnect did not clear the error");
        eq(home1.disconnectCalls, 1, "active network was not asked to disconnect");
        home1.connected = false;
        eq(service.disconnecting, false, "connectedChanged did not finish the disconnect");
        eq(service.error, "", "successful disconnect has an error");
        FakeClock.advance(15000);
        eq(service.error, "", "disconnect watchdog ran after success");

        allDisconnected();
        service.disconnectWifi();
        eq(wlan0.disconnectCalls > 0, true, "disconnect did not fall back to the device");
        FakeClock.advance(15000);
        eq(service.error, "Couldn't disconnect.", "disconnect watchdog error text");
        eq(service.disconnecting, false, "disconnect watchdog did not clear the flag");

        deviceModel.values = [eth0, eth1];
        service.disconnectWifi();
        eq(service.disconnecting, true, "no-device disconnect is not a no-op");
        FakeClock.advance(15000);
        eq(service.error, "Couldn't disconnect.", "no-device disconnect watchdog text");
        eq(service.disconnecting, false, "no-device watchdog did not clear the flag");
        deviceModel.values = [wlan0, wlan1, eth0, eth1];

        // ── radio actions and error lifecycle ──────────────────────
        Networking.backend = NetworkBackendType.None;
        Networking.wifiEnabled = false;
        service.toggleWifi();
        eq(service.error, "NetworkManager is not available.", "unavailable backend error text");
        eq(Networking.wifiEnabled, false, "unavailable toggle changed the radio");
        Networking.backend = NetworkBackendType.NetworkManager;

        Networking.wifiEnabled = true;
        service.scanWifi();
        service.error = "keep";
        service.toggleWifi();
        eq(Networking.wifiEnabled, false, "toggleWifi did not turn the radio off");
        eq(service.scanning, false, "radio off did not stop scanning");
        eq(wlan0.scannerEnabled, false, "radio off did not disable the scanner");
        eq(service.error, "", "toggleWifi did not clear the error");
        service.toggleWifi();
        eq(Networking.wifiEnabled, true, "toggleWifi did not turn the radio on");
        eq(service.scanning, false, "radio on started a scan");

        service.scanWifi();
        eq(service.scanning, true, "scan before setWifiOn equality check");
        service.setWifiOn(true);
        eq(service.scanning, true, "setWifiOn equal value stopped the scan");
        service.stopWifiScan();

        service.error = "keep";
        service.setWifiOn(false);
        eq(Networking.wifiEnabled, false, "setWifiOn did not write off");
        eq(service.error, "keep", "setWifiOn cleared the error");
        eq(service.scanning, false, "setWifiOn off stopped the scan");
        service.setWifiOn(true);
        eq(Networking.wifiEnabled, true, "setWifiOn did not write on");
        eq(service.error, "keep", "setWifiOn on cleared the error");
        eq(service.scanning, false, "setWifiOn on started a scan");

        service.setError(null);
        eq(service.error, "", "setError(null)");
        service.setError(42);
        eq(service.error, "42", "setError does not coerce to string");
        service.setError(false);
        eq(service.error, "", "setError(false)");
        service.setError("x");
        service.clearError();
        eq(service.error, "", "clearError");

        service.error = "keep";
        service.scanWifi();
        eq(service.error, "keep", "scan cleared the error");
        service.stopWifiScan();
        eq(service.error, "keep", "stopWifiScan cleared the error");
        service.refreshAddresses();
        eq(service.error, "keep", "refreshAddresses cleared the error");
        service.toggleWifi();
        eq(service.error, "", "toggleWifi did not clear the error");
        Networking.wifiEnabled = true;

        service.error = "old";
        home1.connected = false;
        service.connectWifi("Home", "");
        eq(service.error, "", "join start did not clear the error");
        home1.connected = true;
        eq(service.busy, "", "join-start test did not complete");

        service.error = "old";
        home1.connected = true;
        service.disconnectWifi();
        eq(service.error, "", "disconnect start did not clear the error");
        home1.connected = false;
        FakeClock.advance(15000);
        service.error = "";

        eq(Quickshell.calls.length, 0, "NetworkService performed a shell/IPC action");
    }

    Component.onCompleted: {
        try {
            run();
            console.log("backend-network: checks passed");
        } catch (e) {
            console.error("backend-network: FAIL: " + e.message);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        Qt.callLater(function () { Qt.exit(0); });
    }
}
