// Offscreen behaviour smoke for LerpSettings/BarFacade.qml audio and network
// delegation. Loads the real facade against the shared fake PipeWire and
// Networking modules, and a recording store. It proves the facade acts on the
// module objects, not config: every audio/Wi-Fi action changes fake module
// state and leaves store.patch() untouched; wifiJoin is the only shell IPC.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Networking

Item {
    id: host
    visible: false

    property var facade: null

    FakeNetworkModel { id: deviceModel }
    FakeNetworkModel { id: wlanNets }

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

    FakeDevice { id: wlan0; type: DeviceType.Wifi; name: "wlan0"; networks: wlanNets }
    FakeDevice { id: eth0; type: DeviceType.Wired; name: "eth0"; connected: true }

    Component { id: audioProto; FakeAudio { } }
    Component { id: nodeProto; FakeNode { } }

    QtObject {
        id: fakeStore
        property var calls: []
        property var bar: ({
            barEnabled: true,
            profile: "full",
            darkMode: true,
            appearanceMode: "dark",
            barWidgets: [],
            wallpaperDir: "/tmp",
            wallpaperFavs: []
        })
        property var plugins: ({})
        property var glass: ({})
        function patch(section, values) { calls.push(["patch", section, values]); }
    }

    function check(ok, message) {
        if (!ok) throw new Error(message);
    }
    function eq(actual, expected, message) {
        if (actual !== expected)
            throw new Error(message + ": got " + actual + " (" + typeof actual + "), expected " + expected);
    }
    function approx(actual, expected, message) {
        if (Math.abs(actual - expected) > 0.000001)
            throw new Error(message + ": got " + actual + ", expected " + expected);
    }
    function json(value) { return JSON.stringify(value); }
    function makeNode(opts) {
        var audio = audioProto.createObject(host);
        audio.volume = opts.volume === undefined ? 0.5 : opts.volume;
        audio.muted = opts.muted === true;
        var props = {
            name: opts.name || "",
            description: opts.description || "",
            isSink: opts.isSink === true,
            isStream: opts.isStream === true,
            audio: audio,
            properties: opts.properties || ({})
        };
        if (opts.id !== undefined) props.id = opts.id;
        if (opts.type !== undefined) props.type = opts.type;
        return nodeProto.createObject(host, props);
    }
    function makeFacade() {
        var component = Qt.createComponent("BarFacade.qml");
        if (component.status !== Component.Ready)
            throw new Error("BarFacade did not compile: " + component.errorString());
        var object = component.createObject(host, { store: fakeStore });
        if (!object) throw new Error("BarFacade could not be instantiated");
        return object;
    }
    function row(rows, ssid) {
        for (var i = 0; i < rows.length; i++) if (rows[i].ssid === ssid) return rows[i];
        return null;
    }
    function group(list, key) {
        for (var i = 0; i < list.length; i++) if (list[i].key === key) return list[i];
        return null;
    }

    function run() {
        FakeClock.reset();
        FakeNetworkLog.reset();
        Quickshell.reset();
        fakeStore.calls = [];

        allDisconnected();
        home1.connected = true;
        wlanNets.values = [home1, home2, cafe, saved];
        deviceModel.values = [wlan0, eth0];
        Networking.devices = deviceModel;
        Networking.backend = NetworkBackendType.NetworkManager;
        Networking.wifiEnabled = true;
        wlan0.scannerEnabled = false;

        var sink = makeNode({ id: 1, name: "sink", description: "Alpha Speaker",
                             type: PwNodeType.Sink, isSink: true, volume: 0.3, muted: true });
        var mic = makeNode({ id: 2, name: "mic", description: "Alpha Mic",
                            type: PwNodeType.Source, volume: 0.4, muted: true });
        var playerA = makeNode({ id: 3, name: "player-a", description: "Player A",
                                 isStream: true, type: PwNodeType.AudioOutStream,
                                 volume: 0.2, muted: true,
                                 properties: { "application.id": "ORG.Example.Player",
                                               "application.name": "Player" } });
        var playerB = makeNode({ id: 4, name: "player-b", description: "Player B",
                                 isStream: true, type: PwNodeType.AudioOutStream,
                                 volume: 0.8, muted: false,
                                 properties: { "application.id": "ORG.Example.Player",
                                               "application.name": "Player" } });
        var zulu = makeNode({ id: 5, name: "zulu", description: "Zulu",
                              isStream: true, type: PwNodeType.AudioOutStream,
                              volume: 0.5, muted: true,
                              properties: { "application.name": "Zulu" } });
        Pipewire.defaultAudioSink = sink;
        Pipewire.defaultAudioSource = mic;
        Pipewire.nodes.values = [sink, mic, playerA, playerB, zulu];
        facade = makeFacade();

        // ── audio state and actions stay on PipeWire ─────────────────
        eq(facade.sink, sink, "facade default sink");
        eq(facade.micSource, mic, "facade default source");
        approx(facade.volume, 0.3, "facade volume");
        eq(facade.muted, true, "facade muted");
        approx(facade.micVolume, 0.4, "facade mic volume");
        eq(facade.micMuted, true, "facade mic muted");
        facade.setVolume(2);
        approx(sink.audio.volume, 1, "facade setVolume clamps high");
        eq(sink.audio.muted, false, "facade setVolume unmutes");
        facade.setVolume(-1);
        approx(sink.audio.volume, 0, "facade setVolume clamps low");
        facade.toggleMute();
        eq(sink.audio.muted, true, "facade toggleMute");
        facade.toggleMute();
        eq(sink.audio.muted, false, "facade toggleMute back");
        facade.setMicVolume(2);
        approx(mic.audio.volume, 1, "facade mic clamp");
        eq(mic.audio.muted, false, "facade mic unmute");
        facade.toggleMicMute();
        eq(mic.audio.muted, true, "facade toggleMicMute");
        facade.toggleMicMute();
        eq(mic.audio.muted, false, "facade toggleMicMute back");

        eq(facade.audioOutputs.length, 1, "facade output list");
        eq(facade.audioInputs.length, 1, "facade input list");
        eq(facade.audioOutputs[0], sink, "facade output identity");
        eq(facade.audioInputs[0], mic, "facade input identity");

        var apps = facade.audioApps();
        eq(apps.length, 2, "facade app group count");
        var player = group(apps, "org.example.player");
        check(player !== null, "facade lowercased app id key");
        approx(player.volume, 0.5, "facade group volume average");
        eq(player.muted, false, "facade group mute");
        eq(player.nodes.length, 2, "facade group node count");
        check(group(apps, "zulu") !== null, "facade name-only key");
        var keys = facade.appAudioKeys;
        playerA.audio.volume = 0.4;
        facade.syncAppKeys();
        check(facade.appAudioKeys === keys, "facade key snapshot changed on volume");
        check(facade.appByKey("org.example.player") !== null, "facade appByKey");
        check(facade.appByKey("ORG.Example.Player") === null, "facade appByKey case");
        facade.setAppVolume(player, 2);
        approx(playerA.audio.volume, 1, "facade setAppVolume first node");
        approx(playerB.audio.volume, 1, "facade setAppVolume every node");
        eq(playerA.audio.muted, false, "facade setAppVolume unmute");

        // ── Wi-Fi state and actions stay on Networking ───────────────
        eq(facade.networkDevices.length, 2, "facade network devices");
        eq(facade.wifiDevice, wlan0, "facade first Wi-Fi device");
        eq(facade.wifiOn, true, "facade wifiOn");
        eq(facade.wifiSsid, "Home", "facade active SSID");
        eq(facade.wifiNets.length, 3, "facade Wi-Fi rows");
        eq(facade.wifiNets[0].ssid, "Home", "facade in-use row first");
        eq(facade.wifiNets[0].signal, 80, "facade duplicate max signal");
        eq(row(facade.wifiNets, "Home").secure, true, "facade duplicate secure OR");
        eq(row(facade.wifiNets, "Cafe").secure, false, "facade Open secure");
        eq(row(facade.wifiNets, "Saved").saved, true, "facade saved row");

        facade.scanWifi();
        eq(wlan0.scannerEnabled, true, "facade scan enabled the scanner");
        eq(facade.scanning, true, "facade scanning flag");
        eq(facade.wifiScanning, true, "facade wifiScanning alias");
        FakeClock.advance(2500);
        eq(facade.scanning, false, "facade scan timer");
        eq(wlan0.scannerEnabled, true, "facade scan timer disabled scanner");
        facade.scanWifi();
        facade.stopWifiScan();
        eq(facade.scanning, false, "facade stopWifiScan");
        eq(wlan0.scannerEnabled, false, "facade stop disabled scanner");

        facade.toggleWifi();
        eq(Networking.wifiEnabled, false, "facade toggleWifi off");
        facade.toggleWifi();
        eq(Networking.wifiEnabled, true, "facade toggleWifi on");
        eq(facade.scanning, false, "facade toggleWifi on scanned");

        allDisconnected();
        FakeNetworkLog.reset();
        facade.connectWifi("Home", "secret");
        eq(home1.pskCalls, 1, "facade PSK connect");
        eq(home1.lastPsk, "secret", "facade PSK value");
        home1.connected = true;

        var count = FakeNetworkLog.entries.length;
        facade.connectWifi("Nope", "x");
        eq(FakeNetworkLog.entries.length, count, "facade missing SSID made a call");

        cafe.connected = false;
        cafe.connectCalls = 0;
        cafe.pskCalls = 0;
        facade.connectWifi("Cafe", "");
        eq(cafe.connectCalls, 1, "facade empty password did not use plain connect");
        eq(cafe.pskCalls, 0, "facade empty password used connectWithPsk");

        facade.wifiJoin("Cafe");
        eq(json(Quickshell.calls[Quickshell.calls.length - 1]),
           json(["qs", "-c", "Lerp", "ipc", "call", "live", "wifiJoin", "--", "Cafe"]),
           "facade wifiJoin did not delegate to the shell");

        // ── no direct config writes from either delegation ───────────
        eq(fakeStore.calls.length, 0, "facade wrote config for audio/network actions");
        eq(json(Quickshell.calls), json([["qs", "-c", "Lerp", "ipc", "call", "live",
                                         "wifiJoin", "--", "Cafe"]]),
           "unexpected shell IPC from audio/network actions");
    }

    function allDisconnected() {
        home1.connected = false;
        home2.connected = false;
        cafe.connected = false;
        saved.connected = false;
    }

    Component.onCompleted: {
        try {
            run();
            console.log("backend-bar-facade: checks passed");
        } catch (e) {
            console.error("backend-bar-facade: FAIL: " + e.message);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        Qt.callLater(function () { Qt.exit(0); });
    }
}
