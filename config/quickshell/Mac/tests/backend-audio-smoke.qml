// Offscreen behaviour smoke for services/AudioService.qml.
//
// Instantiates the real singleton against a writable fake PipeWire module
// (tests/qml-stubs-backend-audio) and asserts observable state: default
// sink/source absence, volume/mute clamps, volLevel buckets, hardware-key OSD
// values, device filtering/sorting, presentation helpers, app grouping, key
// stability, per-app writes and default-device commands. No PipeWire, no
// shell, no Wayland and no settings/file write.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import LerpSystem

Item {
    id: host
    visible: false

    property var service: null
    property var quiet: []
    property var osd: []

    Component { id: audioProto; FakeAudio { } }
    Component { id: nodeProto; FakeNode { } }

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
        var audio = null;
        if (!opts.noAudio) {
            audio = audioProto.createObject(host);
            audio.volume = opts.volume === undefined ? 0.5 : opts.volume;
            audio.muted = opts.muted === true;
        }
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
    function makeService() {
        var component = Qt.createComponent("services/AudioService.qml");
        if (component.status !== Component.Ready)
            throw new Error("AudioService did not compile: " + component.errorString());
        var object = component.createObject(host);
        if (!object) throw new Error("AudioService could not be instantiated");
        object.quietOsd = function (kind, ms) { host.quiet.push([kind, ms]); };
        object.osdRequested.connect(function (kind, value) { host.osd.push([kind, value]); });
        return object;
    }
    function group(list, key) {
        for (var i = 0; i < list.length; i++) if (list[i].key === key) return list[i];
        return null;
    }
    function names(list) {
        var out = [];
        for (var i = 0; i < list.length; i++) out.push(list[i].description || list[i].name);
        return out.join(",");
    }
    function lastQuiet() { return quiet.length > 0 ? quiet[quiet.length - 1] : null; }
    function lastOsd() { return osd.length > 0 ? osd[osd.length - 1] : null; }

    function run() {
        Pipewire.defaultAudioSink = null;
        Pipewire.defaultAudioSource = null;
        Pipewire.nodes.values = [];
        service = makeService();
        var s = service;

        // ── absent sink/source ────────────────────────────────────────
        eq(s.volume, 0, "absent sink volume");
        eq(s.muted, false, "absent sink muted");
        eq(s.micMuted, true, "absent source must report muted");
        eq(s.micVolume, 0, "absent source volume");
        eq(s.volLevel, 0, "absent sink level");
        eq(s.audioOutputs.length, 0, "absent graph outputs");
        eq(s.audioInputs.length, 0, "absent graph inputs");
        s.setVolume(0.5);
        s.toggleMute();
        s.setMicVolume(0.5);
        s.toggleMicMute();
        s.hwVolume(0.1);
        s.hwMute();
        s.hwMicMute();
        eq(quiet.length, 2, "software setters must still open the quiet window without a sink");
        eq(json(lastQuiet()), json(["volume", 600]), "absent-sink quiet window");
        eq(osd.length, 0, "hardware keys emitted without a device");

        // ── output controls ───────────────────────────────────────────
        var sink = makeNode({ id: 1, name: "sink-a", description: "Alpha Speaker",
                             type: PwNodeType.Sink, isSink: true, volume: 0.3, muted: true });
        var sinkAudio = sink.audio;
        var mic = makeNode({ id: 2, name: "source-a", description: "Alpha Mic",
                            type: PwNodeType.Source, volume: 0.4, muted: true });
        var micAudio = mic.audio;
        Pipewire.defaultAudioSink = sink;
        Pipewire.defaultAudioSource = mic;
        eq(s.volume, 0.3, "sink volume is not live");
        eq(s.muted, true, "sink mute is not live");

        var q0 = quiet.length;
        s.setVolume(2);
        approx(s.volume, 1, "setVolume clamps high");
        eq(s.muted, false, "setVolume must unmute");
        eq(quiet.length, q0 + 1, "setVolume quiet calls");
        eq(json(lastQuiet()), json(["volume", 600]), "setVolume quiet window");
        s.setVolume(-1);
        approx(s.volume, 0, "setVolume clamps low");
        eq(s.muted, false, "setVolume at zero stays unmuted");
        s.setVolume(0);
        approx(s.volume, 0, "setVolume zero");
        s.toggleMute();
        eq(s.muted, true, "toggleMute on");
        s.toggleMute();
        eq(s.muted, false, "toggleMute off");

        // ── volLevel buckets ─────────────────────────────────────────
        var levels = [[0, 0], [0.001, 0], [0.0011, 1], [0.339, 1], [0.34, 2],
                      [0.669, 2], [0.67, 3], [1, 3]];
        for (var i = 0; i < levels.length; i++) {
            sinkAudio.muted = false;
            sinkAudio.volume = levels[i][0];
            eq(s.volLevel, levels[i][1], "volLevel at " + levels[i][0]);
        }
        sinkAudio.volume = 0.5;
        sinkAudio.muted = true;
        eq(s.volLevel, 0, "volLevel muted");

        // ── microphone controls ──────────────────────────────────────
        micAudio.volume = 0.4;
        micAudio.muted = true;
        q0 = quiet.length;
        var osd0 = osd.length;
        s.setMicVolume(2);
        approx(s.micVolume, 1, "setMicVolume clamps high");
        eq(s.micMuted, false, "setMicVolume must unmute");
        s.setMicVolume(-1);
        approx(s.micVolume, 0, "setMicVolume clamps low");
        s.toggleMicMute();
        eq(s.micMuted, true, "toggleMicMute on");
        s.toggleMicMute();
        eq(s.micMuted, false, "toggleMicMute off");
        eq(quiet.length, q0, "software mic controls must not open the quiet window");
        eq(osd.length, osd0, "software mic controls must not emit an OSD");

        // ── hardware keys ────────────────────────────────────────────
        sinkAudio.volume = 0.5;
        sinkAudio.muted = true;
        q0 = quiet.length;
        osd0 = osd.length;
        s.hwVolume(0.1);
        approx(sinkAudio.volume, 0.6, "hwVolume positive step");
        eq(sinkAudio.muted, false, "positive hwVolume step must unmute");
        eq(osd.length, osd0 + 1, "hwVolume must emit");
        eq(lastOsd()[0], "volume", "hwVolume OSD kind");
        approx(lastOsd()[1], 0.6, "hwVolume OSD value");

        sinkAudio.volume = 0.5;
        sinkAudio.muted = true;
        s.hwVolume(-0.2);
        approx(sinkAudio.volume, 0.3, "hwVolume negative step");
        eq(sinkAudio.muted, true, "negative hwVolume must not unmute");
        approx(lastOsd()[1], 0, "muted hwVolume OSD value");

        sinkAudio.volume = 0.333;
        sinkAudio.muted = false;
        s.hwVolume(0.111);
        approx(sinkAudio.volume, 0.44, "hwVolume rounds to two decimals");

        sinkAudio.volume = 0.98;
        sinkAudio.muted = false;
        s.hwVolume(0.05);
        approx(sinkAudio.volume, 1, "hwVolume clamps at one");
        approx(lastOsd()[1], 1, "hwVolume clamped OSD value");

        sinkAudio.volume = 0.02;
        sinkAudio.muted = false;
        s.hwVolume(-0.05);
        approx(sinkAudio.volume, 0, "hwVolume clamps at zero");
        approx(lastOsd()[1], 0, "hwVolume zero OSD value");

        sinkAudio.volume = 0.5;
        sinkAudio.muted = true;
        s.hwVolume(0);
        approx(sinkAudio.volume, 0.5, "zero hwVolume step");
        eq(sinkAudio.muted, true, "zero hwVolume step must not unmute");
        approx(lastOsd()[1], 0, "muted zero-step OSD value");

        sinkAudio.volume = 0.4;
        sinkAudio.muted = false;
        s.hwMute();
        eq(sinkAudio.muted, true, "hwMute mutes");
        approx(lastOsd()[1], 0, "hwMute muted OSD value");
        s.hwMute();
        eq(sinkAudio.muted, false, "hwMute unmutes");
        approx(lastOsd()[1], 0.4, "hwMute unmuted OSD value");

        micAudio.volume = 0.3;
        micAudio.muted = false;
        s.hwMicMute();
        eq(micAudio.muted, true, "hwMicMute mutes");
        eq(lastOsd()[0], "mic", "hwMicMute OSD kind");
        eq(lastOsd()[1], 0, "hwMicMute muted value");
        s.hwMicMute();
        eq(micAudio.muted, false, "hwMicMute unmutes");
        eq(lastOsd()[1], 1, "hwMicMute unmuted value is binary");
        eq(quiet.length, q0, "hardware keys must not open the quiet window");

        // ── device lists ─────────────────────────────────────────────
        var sinkA = makeNode({ id: 10, name: "sink-a", description: "Alpha Speaker",
                              type: PwNodeType.Sink, isSink: true });
        var sinkZ = makeNode({ id: 11, name: "sink-z", description: "Zulu Speaker",
                              type: PwNodeType.Sink, isSink: true });
        var sourceA = makeNode({ id: 12, name: "source-a", description: "Alpha Mic",
                                type: PwNodeType.Source });
        var sourceZ = makeNode({ id: 13, name: "source-z", description: "Zulu Mic",
                                type: PwNodeType.Source });
        var both = makeNode({ id: 14, name: "both", description: "Both Ways",
                             type: PwNodeType.Sink | PwNodeType.Source });
        var stream = makeNode({ id: 15, name: "stream", description: "A Stream",
                               type: PwNodeType.AudioOutStream, isStream: true });
        var noAudio = nodeProto.createObject(host, { name: "No Audio", description: "No Audio" });
        var fallbackOut = makeNode({ id: 16, name: "fallback-out", description: "Mmm Output", isSink: true });
        var fallbackIn = makeNode({ id: 17, name: "fallback-in", description: "Nnn Input", isSink: false });
        var all = [null, noAudio, sinkZ, sinkA, sourceZ, sourceA, both, stream, fallbackOut, fallbackIn];
        Pipewire.nodes.values = all;
        eq(names(s.audioOutputs), "Alpha Speaker,Mmm Output,Zulu Speaker", "output list filtering/sorting");
        eq(names(s.audioInputs), "Alpha Mic,Nnn Input,Zulu Mic", "input list filtering/sorting");
        check(s.audioOutputs.indexOf(sinkA) >= 0, "output list lost live node identity");
        check(s.audioOutputs.indexOf(both) < 0, "both-bit node must not be an output");
        check(s.audioInputs.indexOf(both) < 0, "both-bit node must not be an input");
        check(s.audioOutputs.indexOf(stream) < 0, "stream node leaked into devices");
        check(s.audioOutputs.indexOf(noAudio) < 0, "node without audio leaked into devices");
        Pipewire.nodes.values = [sinkA];
        eq(s.audioOutputs.length, 1, "node list change did not refresh outputs");
        eq(s.audioInputs.length, 0, "node list change did not refresh inputs");

        // ── presentation helpers ─────────────────────────────────────
        eq(s.audioKind(null, false), "mic", "input kind");
        eq(s.audioKind({ description: "Headphones", name: "x", properties: {} }, true), "headphones",
           "headphone text");
        eq(s.audioKind({ description: "Speakers", name: "x",
                         properties: { "device.form-factor": "headset" } }, true), "headphones",
           "headset form factor");
        eq(s.audioKind({ description: "Monitor", name: "x",
                         properties: { "device.form-factor": "hdmi" } }, true), "monitor",
           "hdmi form factor");
        eq(s.audioKind({ description: "Headphones", name: "x",
                         properties: { "device.form-factor": "hdmi" } }, true), "headphones",
           "headphone token beats monitor form factor");
        eq(s.audioKind({ description: "bluez_output.foo", name: "x", properties: {} }, true),
           "headphones", "bluez token");
        eq(s.audioKind({ description: "DisplayPort output", name: "x", properties: {} }, true),
           "monitor", "displayport token");
        eq(s.audioKind({ description: "display port output", name: "x", properties: {} }, true),
           "monitor", "display port token");
        eq(s.audioKind({ description: "", name: "", properties: {} }, true), "speaker",
           "unknown output kind");
        eq(s.audioSplit("Family 17h HD Audio Controller Analog Stereo")[0],
           "Family 17h HD Audio Controller", "audioSplit long prefix");
        eq(s.audioSplit("Family 17h HD Audio Controller Analog Stereo")[1], "Analog Stereo",
           "audioSplit suffix");
        eq(json(s.audioSplit("Headphones")), json(["Headphones", ""]), "audioSplit bare word");
        eq(json(s.audioSplit("AB Analog Stereo")), json(["AB Analog Stereo", ""]),
           "audioSplit two-character prefix");
        eq(json(s.audioSplit("")), json(["", ""]), "audioSplit empty");
        eq(json(s.audioSplit("Card ANALOG STEREO")), json(["Card", "ANALOG STEREO"]),
           "audioSplit case");
        eq(json(s.audioSplit("USB Audio Speakers")), json(["USB Audio Speakers", ""]),
           "audioSplit no match");

        // ── per-application grouping ─────────────────────────────────
        var playerA = makeNode({ id: 21, name: "player-a", description: "Player A",
                                 isStream: true, type: PwNodeType.AudioOutStream,
                                 volume: 0.2, muted: true,
                                 properties: { "application.id": "ORG.Example.Player",
                                               "application.name": "Player" } });
        var playerB = makeNode({ id: 22, name: "player-b", description: "Player B",
                                 isStream: true, type: PwNodeType.AudioOutStream,
                                 volume: 0.8, muted: false,
                                 properties: { "application.id": "ORG.Example.Player",
                                               "application.name": "Player" } });
        var firefox = makeNode({ id: 23, name: "firefox", description: "Firefox Stream",
                                 isStream: true, type: PwNodeType.AudioOutStream,
                                 volume: 0.5, muted: false,
                                 properties: { "application.process.binary": "firefox",
                                               "application.name": "Firefox" } });
        var zulu = makeNode({ id: 24, name: "zulu", description: "Zulu Stream",
                              isStream: true, type: PwNodeType.AudioOutStream,
                              volume: 0.5, muted: true,
                              properties: { "application.name": "Zulu" } });
        var peak = makeNode({ id: 25, name: "peak", description: "Peak",
                              isStream: true, type: PwNodeType.AudioOutStream,
                              properties: { "application.name": "Peak Detect" } });
        var recorder = makeNode({ id: 26, name: "recorder", description: "Recorder",
                                  isStream: true, type: PwNodeType.AudioInStream,
                                  properties: { "application.name": "Recorder" } });
        var nonStream = makeNode({ id: 27, name: "device", description: "Device",
                                   type: PwNodeType.Sink, isSink: true });
        var appNodes = [playerA, playerB, firefox, zulu, peak, recorder, nonStream];
        Pipewire.nodes.values = appNodes;
        var apps = s.audioApps();
        eq(apps.length, 3, "app grouping included a non-playback or peak-detect stream");
        eq(apps[0].name, "Firefox", "app list order first");
        eq(apps[1].name, "Player", "app list order second");
        eq(apps[2].name, "Zulu", "app list order third");
        var player = group(apps, "org.example.player");
        check(player !== null, "app key was not lowercased application.id");
        approx(player.volume, 0.5, "group volume is the mean of streams");
        eq(player.muted, false, "one unmuted stream must clear group mute");
        eq(player.nodes.length, 2, "group lost a stream");
        var zuluGroup = group(apps, "zulu");
        check(zuluGroup !== null, "name-only app key");
        eq(zuluGroup.muted, true, "all-muted group");
        check(group(apps, "peak detect") === null, "peak detect stream was not discarded");

        // ── key snapshot, invalidation and per-app writes ───────────
        var before = s.appAudioStreams;
        s.audioTick++;
        check(s.appAudioStreams !== before, "audioTick did not rebuild the app list");
        var keysBefore = s.appAudioKeys;
        eq(json(keysBefore), json(["firefox", "org.example.player", "zulu"]), "app key snapshot");
        playerA.audio.volume = 0.4;
        s.syncAppKeys();
        check(s.appAudioKeys === keysBefore, "a volume tick replaced the key snapshot");
        var extra = makeNode({ id: 28, name: "extra", description: "Extra", isStream: true,
                               type: PwNodeType.AudioOutStream,
                               properties: { "application.name": "Extra" } });
        Pipewire.nodes.values = appNodes.concat([extra]);
        eq(json(s.appAudioKeys), json(["extra", "firefox", "org.example.player", "zulu"]),
           "membership change did not refresh keys");
        check(s.appByKey("org.example.player") !== null, "appByKey exact key");
        check(s.appByKey("ORG.Example.Player") === null, "appByKey must be case-sensitive");
        check(s.appByKey("missing") === null, "appByKey missing");

        var livePlayer = s.appByKey("org.example.player");
        q0 = quiet.length;
        s.setAppVolume(livePlayer, 2);
        approx(playerA.audio.volume, 1, "setAppVolume writes the first stream");
        approx(playerB.audio.volume, 1, "setAppVolume writes every stream");
        eq(playerA.audio.muted, false, "setAppVolume unmutes the first stream");
        eq(playerB.audio.muted, false, "setAppVolume unmutes every stream");
        eq(quiet.length, q0 + 1, "setAppVolume quiet calls");
        eq(json(lastQuiet()), json(["volume", 600]), "setAppVolume quiet window");
        s.setAppVolume(livePlayer, -1);
        approx(playerA.audio.volume, 0, "setAppVolume clamps low");
        q0 = quiet.length;
        s.setAppVolume(null, 0.5);
        s.setAppVolume({ key: "no-nodes" }, 0.5);
        eq(quiet.length, q0, "null/no-nodes setAppVolume must return before the quiet hook");

        // ── default-device selection ─────────────────────────────────
        Pipewire.nodes.values = [sinkA, sourceA, fallbackOut, fallbackIn];
        Pipewire.preferredDefaultAudioSink = null;
        Pipewire.preferredDefaultAudioSource = null;
        q0 = quiet.length;
        var calls0 = Quickshell.calls.length;
        s.chooseAudio(null);
        eq(quiet.length, q0, "null chooseAudio must not open the quiet window");
        eq(Quickshell.calls.length, calls0, "null chooseAudio ran a command");
        s.chooseAudio(sinkA);
        eq(quiet.length, q0 + 1, "chooseAudio quiet calls");
        eq(json(lastQuiet()), json(["volume", 1500]), "chooseAudio quiet window");
        eq(Quickshell.calls.length, calls0, "in-graph chooseAudio sink spawned a process");
        eq(Pipewire.preferredDefaultAudioSink, sinkA, "chooseAudio did not set preferredDefaultAudioSink");
        s.chooseAudio(sourceA);
        eq(Quickshell.calls.length, calls0, "in-graph chooseAudio source spawned a process");
        eq(Pipewire.preferredDefaultAudioSource, sourceA, "chooseAudio did not set preferredDefaultAudioSource");
        s.chooseAudio(fallbackOut);
        eq(Pipewire.preferredDefaultAudioSink, fallbackOut, "type-absent isSink chooseAudio");
        s.chooseAudio(fallbackIn);
        eq(Pipewire.preferredDefaultAudioSource, fallbackIn, "type-absent non-sink chooseAudio");

        // Off-graph node uses native SystemInfo when it succeeds, and falls back to wpctl when it returns false.
        var offGraph = makeNode({ id: 99, name: "off-graph", description: "Off Graph",
                                  type: PwNodeType.Sink, isSink: true });
        SystemInfo.reset();
        SystemInfo.defaultNodeResult = true;
        s.chooseAudio(offGraph);
        eq(SystemInfo.calls.length, 1, "off-graph chooseAudio did not call SystemInfo.setDefaultAudioNode");
        eq(json(SystemInfo.calls[0]), json({ nodeName: "off-graph", isSource: false }),
           "off-graph chooseAudio native args");
        eq(Quickshell.calls.length, calls0, "native SystemInfo success must not fall back to wpctl");

        SystemInfo.defaultNodeResult = false;
        s.chooseAudio(offGraph);
        eq(SystemInfo.calls.length, 2, "off-graph fallback did not attempt SystemInfo first");
        eq(Quickshell.calls.length, calls0 + 1, "off-graph chooseAudio did not fall back to wpctl");
        eq(json(Quickshell.calls[calls0]), json(["wpctl", "set-default", "99"]),
           "off-graph chooseAudio wpctl command");

        // No persistence or shell IPC: the only detached commands are wpctl fallback.
        for (var c = 0; c < Quickshell.calls.length; c++) {
            var call = Quickshell.calls[c];
            check(call[0] === "wpctl" && call[1] === "set-default",
                  "unexpected detached command: " + json(call));
        }
    }

    Component.onCompleted: {
        try {
            run();
            console.log("backend-audio: checks passed");
        } catch (e) {
            console.error("backend-audio: FAIL: " + e.message);
            Qt.callLater(function () { Qt.exit(1); });
            return;
        }
        Qt.callLater(function () { Qt.exit(0); });
    }
}
