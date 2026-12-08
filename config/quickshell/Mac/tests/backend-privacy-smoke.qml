// Behaviour smoke for the real services/PrivacyService.qml.
//
// Run by backend-privacy.test.sh with a temporary import path:
//   QtQuick                       fake Timer + TestClock
//   Quickshell                    env()/execDetached recorder
//   Quickshell.Hyprland           monitor model
//   Quickshell.Io                 recording Process + FakeIo start log
//   Quickshell.Services.Pipewire  assignable fake link graph
//   LerpTestServices              copied PrivacyService + Settings/Notifications
//
// The real ui/I18n.js and ui/Recording.js are copied too. Assertions are on
// privacy rows/dots, recorder state, the exact command argv, guard/timer state
// and notification text: never source text, never a live PipeWire/recorder.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import LerpTestServices 1.0

QtObject {
    id: t

    property var failures: []
    property int checks: 0
    property var shellRecorder: []
    property var shellCleanup: []
    property var shellMulti: []
    property var shellMultiCleanup: []
    property var shellOrphan: []

    readonly property var micColor: "#FF9F0A"
    readonly property var camColor: "#30D158"
    readonly property var shareColor: "#BF5AF2"

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual);
        var e = JSON.stringify(expected);
        if (a !== e) failures.push(message + " | expected " + e + " | got " + a);
    }

    function node(type, props, extra) {
        var o = { type: type, properties: props || {} };
        if (extra) for (var k in extra) o[k] = extra[k];
        return o;
    }

    function link(source, target, state) {
        return {
            state: state === undefined ? PwLinkState.Active : state,
            source: source,
            target: target
        };
    }

    function setLinks(list) {
        Pipewire.linkGroups = ({ values: list });
    }

    function emptyPrivacy() {
        return { mic: [], cam: [], share: [] };
    }

    function recorderStarts() {
        return FakeIo.countStarted("lerp-recorder.sh record");
    }
    function recorderProc() {
        return FakeIo.lastStarted("lerp-recorder.sh record");
    }
    function lastCleanup() {
        var calls = Quickshell.calls;
        for (var i = calls.length - 1; i >= 0; i--)
            if (calls[i].length >= 8 && calls[i][2] === "cleanup") return calls[i];
        return [];
    }
    function lastStopCall() {
        var calls = Quickshell.calls;
        for (var i = calls.length - 1; i >= 0; i--)
            if (calls[i].length >= 4 && calls[i][2] === "stop") return calls[i];
        return [];
    }

    function base() {
        PrivacyService.recRun = false;
        PrivacyService.recording = false;
        TestClock.advance(10500);
        Pipewire.linkGroups = ({ values: [] });
        Hyprland.monitors = ({ values: [] });
        Hyprland.focusedMonitor = ({ name: "" });
        Settings.bar = ({});
        Settings.system = ({});
        Quickshell.vars = ({});
        Quickshell.reset();
        FakeIo.reset();
        NotificationService.reset();
        PrivacyService.recording = false;
        PrivacyService.recSecs = 0;
        PrivacyService.recGuardUntil = 0;
        PrivacyService.recAllOutputs = false;
        PrivacyService.recOutputCount = 0;
        PrivacyService.recordFile = "";
    }

    function setupRecording(dir, monitors, focused, all, audio) {
        base();
        Settings.system = ({
            recordDir: dir,
            recordAllOutputs: all === true,
            recordAudio: audio === true
        });
        Hyprland.monitors = ({ values: monitors || [] });
        Hyprland.focusedMonitor = ({ name: focused === undefined ? "" : focused });
    }

    function startRecording() {
        PrivacyService.recGuardUntil = 0;
        PrivacyService.toggleRecording();
    }

    function stopRecording() {
        PrivacyService.recGuardUntil = 0;
        PrivacyService.toggleRecording();
    }

    function checkStartup() {
        check(FakeIo.countStarted("lerp-recorder.sh orphans") >= 1,
              "service creation did not scan for orphaned recorders");
        var scan = FakeIo.lastStarted("lerp-recorder.sh orphans");
        check(scan !== null && scan.command[1] === PrivacyService.recorderScript
              && scan.command[2] === "orphans",
              "the startup scan does not run the service's orphan helper");
        if (scan !== null) shellOrphan = scan.command.slice();
        eq(NotificationService.posts.length, 0,
           "the startup orphan cleanup posted a notification");
        eq(PrivacyService.recording, false, "recording does not start false");
        eq(PrivacyService.recSecs, 0, "recSecs does not start 0");
        eq(PrivacyService.privacy, emptyPrivacy(), "the empty graph did not yield empty lists");
        eq(PrivacyService.privacyAny, false, "privacyAny starts true");
        eq(PrivacyService.privacyDots, [], "privacyDots starts non-empty");
        eq(PrivacyService.privacyRows, [], "privacyRows starts non-empty");
    }

    function checkGraph() {
        base();
        // P1: null, inactive, missing and undefined-type groups are skipped.
        setLinks([
            null,
            link(node(PwNodeType.Source, {}), node(PwNodeType.AudioInStream, {}), PwLinkState.Inactive),
            { state: PwLinkState.Active, source: null, target: node(PwNodeType.AudioInStream, {}) },
            { state: PwLinkState.Active, source: node(PwNodeType.Source, {}), target: null },
            link({ properties: {} }, node(PwNodeType.AudioInStream, { "application.name": "NoType" }))
        ]);
        eq(PrivacyService.privacy, emptyPrivacy(), "inactive/malformed links produced privacy entries");
        eq(PrivacyService.privacyAny, false, "inactive/malformed links set privacyAny");
        eq(PrivacyService.privacyDots, [], "inactive/malformed links produced dots");
        eq(PrivacyService.privacyRows, [], "inactive/malformed links produced rows");

        // P2: one active audio-in link becomes a microphone row.
        setLinks([
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Firefox" }))
        ]);
        eq(PrivacyService.privacy, { mic: ["Firefox"], cam: [], share: [] },
           "an active microphone link was not classified");
        eq(PrivacyService.privacyAny, true, "microphone use did not set privacyAny");
        eq(PrivacyService.privacyDots, [micColor], "microphone use produced the wrong dots");
        eq(PrivacyService.privacyRows, [{
            k: "mic", glyph: "mic", c: micColor, title: "Microphone", sub: "Firefox"
        }], "microphone row fields are wrong");

        // P3: a sink/monitor source is not microphone capture.
        setLinks([
            link(node(PwNodeType.Sink, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Monitor" }))
        ]);
        eq(PrivacyService.privacy.mic, [], "a sink monitor was classified as a microphone");
        eq(PrivacyService.privacyAny, false, "a sink monitor set privacyAny");

        // P4: peak detect and pavucontrol are control streams.
        setLinks([
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Peak", "media.name": "Peak Detect" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, {
                     "application.name": "Mixer", "application.id": "org.pavucontrol.desktop"
                 }))
        ]);
        eq(PrivacyService.privacy.mic, [], "peak detect/pavucontrol were counted as microphone use");
        eq(PrivacyService.privacyAny, false, "peak detect/pavucontrol set privacyAny");

        // P5: camera signals and generic screen share.
        setLinks([
            link(node(PwNodeType.Video, { "device.api": "" }),
                 node(PwNodeType.Video, { "application.name": "Cam API" })),
            link(node(PwNodeType.Video, { "media.role": "Camera" }),
                 node(PwNodeType.Video, { "application.name": "Cam Role" })),
            link(node(PwNodeType.Video, { "node.name": "v4l2-1" }),
                 node(PwNodeType.Video, { "application.name": "Cam V4L2" })),
            link(node(PwNodeType.Video, { "node.name": "libcamera-0" }),
                 node(PwNodeType.Video, { "application.name": "Cam Lib" })),
            link(node(PwNodeType.Video, { "node.name": "screen-0" }),
                 node(PwNodeType.Video, { "application.name": "Screen Share" }))
        ]);
        eq(PrivacyService.privacy.cam, ["Cam API", "Cam Role", "Cam V4L2", "Cam Lib"],
           "camera links were not classified in order");
        eq(PrivacyService.privacy.share, ["Screen Share"],
           "a generic video link was not classified as screen share");
        eq(PrivacyService.privacyDots, [camColor, shareColor],
           "camera/share dots are wrong");

        // P7: trailing input/output is stripped once; fallback name order.
        setLinks([
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Firefox input" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "node.description": "Discord output" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, {}, { description: "Game output" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "node.name": "node output" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, {}, { name: "bare name" })),
            link(node(PwNodeType.Source, {}), node(PwNodeType.AudioInStream, {}))
        ]);
        eq(PrivacyService.privacy.mic,
           ["Firefox", "Discord", "Game", "node", "bare name", "An app"],
           "name fallback order or suffix stripping is wrong");

        // P8: per-list de-duplication preserves first-seen order.
        setLinks([
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Firefox" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Discord" })),
            link(node(PwNodeType.Source, {}),
                 node(PwNodeType.AudioInStream, { "application.name": "Firefox" })),
            link(node(PwNodeType.Video, { "media.role": "Camera" }),
                 node(PwNodeType.Video, { "application.name": "Firefox" }))
        ]);
        eq(PrivacyService.privacy.mic, ["Firefox", "Discord"],
           "microphone names were not de-duplicated in order");
        eq(PrivacyService.privacy.cam, ["Firefox"],
           "the same name was not allowed in another list");
        eq(PrivacyService.privacyRows[0].sub, "Firefox, Discord",
           "row names were not joined with comma+space");

        // P9/P10: recording rows and the shared purple dot.
        base();
        PrivacyService.recording = true;
        eq(PrivacyService.privacyAny, true, "recording did not set privacyAny");
        eq(PrivacyService.privacyDots, [shareColor], "recording produced the wrong dot");
        eq(PrivacyService.privacyRows, [{
            k: "rec", glyph: "monitor", c: shareColor,
            title: "Screen Recording", sub: "Recording 0:00"
        }], "recording row fields are wrong");

        setLinks([
            link(node(PwNodeType.Video, {}),
                 node(PwNodeType.Video, { "application.name": "Meet" }))
        ]);
        eq(PrivacyService.privacyDots, [shareColor],
           "share + recording did not stay one purple dot");
        eq(PrivacyService.privacyRows.length, 2, "share + recording did not produce two rows");
        eq(PrivacyService.privacyRows[0].k, "share", "the share row came after the recording row");
        eq(PrivacyService.privacyRows[1].k, "rec", "the recording row is missing");
        PrivacyService.recording = false;

        // P11: recTime formatting is not capped and minutes are not padded.
        var times = [[0, "0:00"], [5, "0:05"], [59, "0:59"], [60, "1:00"],
                     [3599, "59:59"], [3600, "60:00"], [3601, "60:01"]];
        for (var i = 0; i < times.length; i++) {
            PrivacyService.recSecs = times[i][0];
            eq(PrivacyService.recTime(), times[i][1],
               "recTime(" + times[i][0] + ") is wrong");
        }
        PrivacyService.recSecs = 0;
    }

    function checkDirectories() {
        base();
        Settings.system = ({ recordDir: "relative" });
        startRecording();
        eq(PrivacyService.recording, false, "a relative recording folder started a run");
        eq(recorderStarts(), 0, "a relative recording folder started the recorder");
        eq(NotificationService.posts.length, 1, "a bad folder did not notify once");
        eq(NotificationService.posts[0].title, "Screen Recording Failed",
           "the bad-folder notification title is wrong");
        eq(NotificationService.posts[0].body,
           "Choose an absolute recording folder, or leave it empty for Videos.",
           "the bad-folder notification body is wrong");
        var guard = PrivacyService.recGuardUntil;
        check(guard > Date.now(), "a rejected start did not extend the guard");

        Settings.system = ({ recordDir: "/tmp/lerp-privacy-rec" });
        Hyprland.monitors = ({ values: [{ name: "DP-1" }] });
        Hyprland.focusedMonitor = ({ name: "DP-1" });
        PrivacyService.toggleRecording();
        eq(PrivacyService.recording, false, "a toggle inside the guard started a run");
        eq(NotificationService.posts.length, 1, "a guarded toggle posted a notification");
        eq(recorderStarts(), 0, "a guarded toggle started the recorder");

        PrivacyService.recGuardUntil = 0;
        Settings.system = ({ recordDir: "/tmp/lerp\ntest" });
        startRecording();
        eq(NotificationService.posts.length, 2, "a newline folder did not notify");
        eq(PrivacyService.recording, false, "a newline folder started a run");
        eq(recorderStarts(), 0, "a newline folder started the recorder");
        eq(NotificationService.posts[1].body,
           "Choose an absolute recording folder, or leave it empty for Videos.",
           "the newline-folder body is wrong");

        PrivacyService.recGuardUntil = 0;
        Settings.system = ({ recordDir: "/tmp/lerp\u0000test" });
        startRecording();
        eq(NotificationService.posts.length, 3, "a NUL folder did not notify");
        eq(PrivacyService.recording, false, "a NUL folder started a run");
        eq(recorderStarts(), 0, "a NUL folder started the recorder");
        eq(NotificationService.posts[2].body,
           "Choose an absolute recording folder, or leave it empty for Videos.",
           "the NUL-folder body is wrong");

        Settings.system = null;
        Quickshell.vars = ({ XDG_VIDEOS_DIR: "/tmp/videos-fallback", HOME: "/tmp/lerp-tester" });
        eq(PrivacyService.recordDirectory(), "/tmp/videos-fallback",
           "XDG_VIDEOS_DIR was not used when recordDir was missing");
        Quickshell.vars = ({ XDG_VIDEOS_DIR: "", HOME: "/tmp/lerp-tester" });
        eq(PrivacyService.recordDirectory(), "/tmp/lerp-tester/Videos",
           "the HOME/Videos fallback is wrong");
        Quickshell.vars = ({ XDG_VIDEOS_DIR: "", HOME: "" });
        eq(PrivacyService.recordDirectory(), "/Videos",
           "the empty-HOME fallback is wrong");

        Quickshell.vars = ({ XDG_VIDEOS_DIR: "/tmp/videos-fallback", HOME: "/tmp/lerp-tester" });
        var dirs = [
            ["", "/tmp/videos-fallback"],
            ["~/Rec", "/tmp/lerp-tester/Rec"],
            ["/tmp/rec/", "/tmp/rec"],
            ["~", "/tmp/lerp-tester"],
            ["/", "/"]
        ];
        for (var i = 0; i < dirs.length; i++) {
            Settings.system = ({ recordDir: dirs[i][0] });
            eq(PrivacyService.recordDirectory(), dirs[i][1],
               "recordDirectory(" + JSON.stringify(dirs[i][0]) + ") is wrong");
        }

        base();
        Settings.system = ({ recordDir: "/tmp/lerp-privacy-rec" });
        Hyprland.monitors = ({ values: [] });
        Hyprland.focusedMonitor = ({ name: "" });
        startRecording();
        eq(PrivacyService.recording, false, "a run started with no display");
        eq(NotificationService.posts.length, 1, "no-display start did not notify once");
        eq(NotificationService.posts[0].body, "No display is available to record.",
           "the no-display notification body is wrong");
        eq(recorderStarts(), 0, "a no-display start launched a recorder");
    }

    function checkOutputs() {
        base();
        Settings.system = ({ recordAllOutputs: true });
        Hyprland.monitors = ({ values: [
            { name: "DP-1" }, { name: "DP-1" }, { name: "DP-2" }
        ] });
        Hyprland.focusedMonitor = ({ name: "DP-2" });
        eq(PrivacyService.recordAllOutputsSetting(), true, "all-outputs setting was not read");
        eq(PrivacyService.recordOutputs(), ["DP-1", "DP-2"],
           "all-outputs names were not ordered/deduplicated");

        Settings.system = ({ recordAllOutputs: false });
        eq(PrivacyService.recordOutputs(), ["DP-2"],
           "focused-only outputs are wrong");

        Settings.system = ({ recordAllOutputs: true });
        Hyprland.monitors = ({ values: [] });
        Hyprland.focusedMonitor = ({ name: "DP-2" });
        eq(PrivacyService.recordOutputs(), ["DP-2"],
           "all-outputs did not fall back to the focused display");
        Hyprland.focusedMonitor = ({ name: "" });
        eq(PrivacyService.recordOutputs(), [], "no monitors/focus did not yield []");

        Settings.system = null;
        eq(PrivacyService.recordAllOutputsSetting(), false,
           "missing Settings.bar did not default all-outputs false");
    }

    function checkSingleRecording() {
        setupRecording("/tmp/lerp-privacy-rec",
                       [{ name: "DP-1" }, { name: "DP-2" }], "DP-1", false, false);
        startRecording();
        eq(PrivacyService.recording, true, "a valid start did not set recording immediately");
        eq(PrivacyService.recSecs, 0, "a valid start did not reset recSecs");
        eq(PrivacyService.recAllOutputs, false, "single-output run was marked multi");
        eq(PrivacyService.recOutputCount, 1, "single-output run counted the wrong outputs");
        check(/^\/tmp\/lerp-privacy-rec\/Screen-Recording-\d{8}-\d{6}\.mp4$/
              .test(PrivacyService.recordFile), "single-output file name is wrong");
        var file = PrivacyService.recordFile;
        eq(recorderStarts(), 0, "the recorder started before the 900 ms delay");

        TestClock.advance(899);
        eq(recorderStarts(), 0, "the recorder started before 900 ms");
        TestClock.advance(1);
        eq(recorderStarts(), 1, "the recorder did not start after 900 ms");
        var p = recorderProc();
        check(p !== null, "the recorder Process is missing");
        eq(p.command[1], PrivacyService.recorderScript, "the recorder helper path is wrong");
        eq(p.command[2], "record", "the recorder subcommand is wrong");
        eq(p.command[4], file, "the recorder target argument is wrong");
        eq(p.command[5], "DP-1", "the recorder output argument is wrong");
        eq(p.command[6], "0", "the audio flag is wrong for recordAudio=false");
        eq(p.command[7], "0", "the multi flag is wrong for a single-output run");

        TestClock.advance(1000);
        eq(PrivacyService.recSecs, 1, "the one-second counter did not run");
        p.finish(0);
        eq(PrivacyService.recording, false, "a natural exit did not clear recording");
        eq(PrivacyService.recRun, false, "a natural exit left the run allowance");
        eq(PrivacyService.recSecs, 1, "an exit reset recSecs");
        var cleanup = lastCleanup();
        check(cleanup.length >= 8, "an exit did not dispatch the notification shell");
        if (cleanup.length >= 8) {
            eq(cleanup[1], PrivacyService.recorderScript, "the cleanup helper path is wrong");
            eq(cleanup[2], "cleanup", "the cleanup subcommand is wrong");
            eq(cleanup[4], "0", "the cleanup multi flag is wrong");
            eq(cleanup[5], file, "the cleanup target is wrong");
            eq(cleanup[6], "0", "the cleanup exit code is wrong");
            eq(cleanup[7], "1", "the cleanup expected-file count is wrong");
            shellRecorder = p.command.slice();
            shellCleanup = cleanup.slice();
        }
    }

    function checkMultiRecording() {
        setupRecording("/tmp/lerp-privacy-rec",
                       [{ name: "DP-1" }, { name: "DP-1" }, { name: "DP-2" }],
                       "DP-2", true, true);
        startRecording();
        eq(PrivacyService.recording, true, "a multi-output start failed");
        eq(PrivacyService.recAllOutputs, true, "all-outputs was not stored");
        eq(PrivacyService.recOutputCount, 2, "multi-output count is wrong");
        check(PrivacyService.recordFile.indexOf(".mp4") < 0,
              "the multi-output target still has an .mp4 extension");
        TestClock.advance(900);
        var p = recorderProc();
        check(p !== null, "the multi-output recorder did not start");
        if (p !== null) {
            shellMulti = p.command.slice();
            eq(p.command[5], "DP-1\nDP-2", "multi-output names are not newline-joined");
            eq(p.command[6], "1", "the audio flag is wrong for recordAudio=true");
            eq(p.command[7], "1", "the multi flag is wrong");
        }
        if (p !== null) p.finish(0);
        var cleanup = lastCleanup();
        if (cleanup.length >= 8) {
            eq(cleanup[4], "1", "the multi cleanup flag is wrong");
            eq(cleanup[7], "2", "the multi expected count is wrong");
            shellMultiCleanup = cleanup.slice();
        } else {
            check(false, "a multi-output exit did not dispatch the notification shell");
        }

        // One display with all-outputs on stays a single-file run.
        setupRecording("/tmp/lerp-privacy-rec", [{ name: "DP-1" }], "DP-1", true, false);
        startRecording();
        eq(PrivacyService.recAllOutputs, false, "one display with all-outputs was marked multi");
        check(PrivacyService.recordFile.slice(-4) === ".mp4",
              "one display with all-outputs lost its .mp4 extension");
        TestClock.advance(900);
        p = recorderProc();
        eq(p.command[5], "DP-1", "single-display output argument is wrong");
        eq(p.command[7], "0", "single-display multi flag is wrong");
        p.finish(0);
    }

    function checkGuard() {
        setupRecording("/tmp/lerp-privacy-rec", [{ name: "DP-1" }], "DP-1", false, false);
        PrivacyService.recGuardUntil = 0;
        PrivacyService.toggleRecording();
        eq(PrivacyService.recording, true, "the guard fixture did not start");
        PrivacyService.toggleRecording();
        eq(PrivacyService.recording, true, "a second toggle inside the guard stopped the run");
        eq(recorderStarts(), 0, "a second toggle inside the guard started a process");

        PrivacyService.recGuardUntil = 0;
        PrivacyService.toggleRecording();
        eq(PrivacyService.recording, false, "stop after the guard did not work");
        TestClock.advance(900);
        eq(recorderStarts(), 0, "a stopped run still launched the recorder");
    }

    function checkStopBeforeLaunch() {
        setupRecording("/tmp/lerp-privacy-rec", [{ name: "DP-1" }], "DP-1", false, false);
        startRecording();
        var file = PrivacyService.recordFile;
        TestClock.advance(300);
        stopRecording();
        eq(PrivacyService.recording, false, "a pre-launch stop did not clear recording");
        eq(NotificationService.posts.length, 0, "a pre-launch stop notified");
        eq(recorderStarts(), 0, "a pre-launch stop started a recorder");
        TestClock.advance(1000);
        eq(recorderStarts(), 0, "the cancelled launch delay still fired");
        eq(PrivacyService.recordFile, file, "a pre-launch stop cleared the target early");
        eq(PrivacyService.recAllOutputs, false, "a pre-launch stop changed the run flags");
    }

    function checkStopAfterLaunch() {
        setupRecording("/tmp/lerp-privacy-rec", [{ name: "DP-1" }], "DP-1", false, false);
        startRecording();
        TestClock.advance(900);
        eq(recorderStarts(), 1, "the stop fixture did not launch");
        var p = recorderProc();
        stopRecording();
        eq(PrivacyService.recording, false, "stop did not clear recording immediately");
        eq(PrivacyService.recRun, true, "stop cleared the allowance before the recorder exited");
        var call = lastStopCall();
        check(call.length >= 4, "stop did not dispatch the kill shell");
        if (call.length >= 4) {
            eq(call[1], PrivacyService.recorderScript, "stop helper path is wrong");
            eq(call[2], "stop", "stop subcommand is wrong");
        }
        TestClock.advance(10000);
        eq(PrivacyService.recRun, false, "the 10 s force timer did not clear the allowance");
        eq(p.running, false, "the recorder process stayed on after the force timer");
        p.finish(130);
        eq(PrivacyService.recording, false, "a stopped run's exit resurrected recording");
    }

    function checkStartWhileWindingDown() {
        setupRecording("/tmp/lerp-privacy-rec", [{ name: "DP-1" }], "DP-1", false, false);
        startRecording();
        TestClock.advance(900);
        var p = recorderProc();
        eq(recorderStarts(), 1, "the winding-down fixture did not launch");
        stopRecording();
        PrivacyService.recGuardUntil = 0;
        PrivacyService.toggleRecording();
        eq(PrivacyService.recording, false, "a new run started before the old recorder exited");
        eq(recorderStarts(), 1, "a new recorder started before the old one exited");
        p.finish(0);
        eq(PrivacyService.recRun, false, "the old exit did not clear the allowance");
        eq(PrivacyService.recording, false, "the old exit changed the current recording state");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-privacy: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-privacy: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-privacy: " + checks + " behaviour checks");
        console.log("backend-privacy-shell: single " + JSON.stringify(shellRecorder));
        console.log("backend-privacy-shell: singleCleanup " + JSON.stringify(shellCleanup));
        console.log("backend-privacy-shell: multi " + JSON.stringify(shellMulti));
        console.log("backend-privacy-shell: multiCleanup " + JSON.stringify(shellMultiCleanup));
        console.log("backend-privacy-shell: orphan " + JSON.stringify(shellOrphan));
        Qt.exit(0);
    }

    function run() {
        void PrivacyService.recorderScript;
        checkStartup();
        base();
        checkGraph();
        checkDirectories();
        checkOutputs();
        checkSingleRecording();
        checkMultiRecording();
        checkGuard();
        checkStopBeforeLaunch();
        checkStopAfterLaunch();
        checkStartWhileWindingDown();
        finish();
    }

    Component.onCompleted: {
        try {
            Qt.uiLanguage = "en";
            Quickshell.vars = ({ XDG_VIDEOS_DIR: "", HOME: "/tmp/lerp-tester" });
            run();
        } catch (e) {
            console.error("backend-privacy: exception: " + e);
            Qt.exit(2);
        }
    }
}
