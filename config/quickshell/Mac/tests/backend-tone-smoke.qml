// Behaviour smoke for the real services/ToneService.qml.
//
// Run by backend-tone.test.sh with a temporary import path:
//   QtQuick              fake Timer + TestClock
//   Quickshell           writable screens (property-change signal)
//   Quickshell.Io        recording Process + StdioCollector + FakeIo log
//   LerpTestServices     copied ToneService, fake Settings/Display/Notifications
//
// The real components/ToneMap.js is copied too. Assertions are on readings,
// tones, gates, queue/process argv and notifications: never source text and
// never a real grim/tone.sh/audio process.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import LerpFiles
import LerpTestServices 1.0

QtObject {
    id: t

    property var failures: []
    property int checks: 0

    readonly property var screenA: ({ name: "DP-1", x: 0, y: 0, width: 1920, height: 1080 })
    readonly property var screenB: ({ name: "DP-2", x: -1280, y: 10.6, width: 1280, height: 720 })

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

    function sampleCount() { return FakeIo.countStarted(" 0.25 "); }
    function probeCount() { return FakeIo.countStarted("--check"); }
    function sampleProc() { return FakeIo.lastRunning(" 0.25 "); }
    function probeProc() { return FakeIo.lastRunning("--check"); }

    function finishSample(code, out, err) {
        var p = sampleProc();
        if (p) p.finish(code, out, err);
        return p;
    }
    function finishProbe(code, out, err) {
        var p = probeProc();
        if (p) p.finish(code, out, err);
        return p;
    }

    // Stop every pending timer branch and leave the singleton in the default
    // settings with tools good and no readings. Gaming blocks new samples
    // while the 350 ms debounce and 120 ms stagger are drained.
    function settle(s) {
        s.gaming = true;
        for (var i = 0; i < 12; i++) {
            TestClock.advance(700);
            finishProbe(0, "ok grim=1 image=magick", "");
            if (!sampleProc()) break;
            finishSample(1, "", "settle");
        }
        s.gaming = false;
        s.reset();
        s.queue = [];
        s.sampling = "";
        s.toolsChecked = true;
        s.toolsOk = true;
        s.toolError = "";
        s.lastError = "";
        s.lastNotifyAt = 0;
        s.lastLogAt = 0;
        s.barTone = 0;
        s.wallpaperAccent = null;
        s.glassClients = null;
        Settings.bar = ({});
        DisplayService.monitorPrimary = "";
        Quickshell.screens = [];
        NotificationService.reset();
        FakeIo.reset();
    }

    function drainSample(s) {
        TestClock.advance(200);
        if (sampleProc()) finishSample(1, "", "drain");
        TestClock.advance(200);
    }

    function checkDefaults(s) {
        eq(s.barCfg, {}, "missing Settings.bar did not become an empty object");
        eq(s.darkMode, true, "darkMode does not default true");
        eq(s.barEnabled, true, "barEnabled does not default true");
        eq(s.autoContrast, true, "autoContrast does not default true");
        eq(s.barBackgroundMode, "transparent", "barBackgroundMode does not default transparent");
        eq(s.barTone, 0, "barTone does not start 0");
        check(s.revision >= 0, "revision is not a non-negative counter");
        eq(s.toolsChecked, false, "toolsChecked does not start false");
        eq(s.toolsOk, true, "toolsOk does not start true");
        eq(s.toolError, "", "toolError does not start empty");
        eq(s.tones, {}, "tones does not start empty");
        eq(s.queue, [], "queue does not start empty");
        eq(s.sampling, "", "sampling does not start empty");
        eq(s.lastError, "", "lastError does not start empty");
        eq(s.lastNotifyAt, 0, "lastNotifyAt does not start 0");
        eq(s.lastLogAt, 0, "lastLogAt does not start 0");
        eq(s.barH, 28, "barH does not start 28");
        eq(s.gaming, false, "gaming does not start false");
        eq(s.wallpaperAccent, null, "wallpaperAccent does not start null");
        eq(s.glassClients, null, "glassClients does not start null");
        eq(s.minSampleAgeMs, 1500, "minSampleAgeMs is not 1500");
        eq(s.staggerMs, 120, "staggerMs is not 120");
        eq(s.checkRetryMs, 60000, "checkRetryMs is not 60000");
        eq(s.errorNotifyMs, 300000, "errorNotifyMs is not 300000");
        eq(s.cacheLimit, 16, "cacheLimit is not 16");
        check(String(s.toneScript).indexOf("file://") < 0, "toneScript kept a file:// prefix");
        check(String(s.toneScript).slice(-15) === "/assets/tone.sh", "toneScript does not point at assets/tone.sh");

        // Creation probes the tools once when the gates allow it.
        eq(probeCount(), 1, "service creation did not run exactly one tool probe");
        eq(FakeIo.activeAt("--check"), 1, "the creation probe was not the only active process");
        eq(s.toolsChecked, false, "toolsChecked was set before the probe exited");
    }

    function checkSampling(s) {
        var p = probeProc();
        check(p !== null, "the creation probe process is missing");
        // Real Quickshell leaves stdout/stderr null until a StdioCollector is
        // attached. finishProbe() reads .text, so a missing collector must fail
        // here instead of being masked by a always-populated stub.
        check(p.stdout !== null, "the tool probe has no stdout collector (finishProbe would throw)");
        check(p.stderr !== null, "the tool probe has no stderr collector (finishProbe would throw)");
        eq(p.command, ["sh", s.toneScript, "--check"],
           "the tool probe command is wrong");
        finishProbe(0, "ok grim=1 image=magick", "");
        check(s.toolsChecked && s.toolsOk,
              "the probe exit did not initialise auto contrast (toolsChecked/toolsOk)");
        eq(s.toolsChecked, true, "a successful probe did not set toolsChecked");
        eq(s.toolsOk, true, "a successful probe did not set toolsOk");
        eq(s.toolError, "", "a successful probe left toolError set");

        eq(sampleCount(), 1, "a successful probe did not start a due-screen sample");
        var first = sampleProc();
        check(first !== null, "the first screen sample did not start");
        if (first !== null)
            eq(first.command, ["sh", s.toneScript, "0.25", "0", "0", "1920", "28"],
               "the first sample command/geometry is wrong");
        eq(FakeIo.activeAt(" 0.25 "), 1, "more than one sample process was active");

        // One-in-flight: more sampling requests do not start a second process.
        var before = sampleCount();
        s.sampleScreens();
        s.measureBar();
        eq(sampleCount(), before, "a second sample started while one was in flight");

        var revisionBefore = s.revision;
        finishSample(0, "0.9 0.05", "");
        eq(s.toneFor("DP-1"), 1, "a bright reading did not produce tone 1");
        eq(s.fallbackFor("DP-1"), false, "a successful reading was marked fallback");
        eq(s.mixedFor("DP-1"), false, "a low spread was marked mixed");
        eq(s.barTone, 1, "barTone did not follow the measured first screen");
        check(s.revision > revisionBefore, "recording a reading did not bump revision");

        // Stagger: the next screen only starts after 120 ms.
        eq(sampleCount(), 1, "the second screen started before the stagger elapsed");
        TestClock.advance(119);
        eq(sampleCount(), 1, "the second screen started before 120 ms");
        TestClock.advance(1);
        eq(sampleCount(), 2, "the second screen did not start after 120 ms");
        var second = sampleProc();
        if (second !== null)
            eq(second.command, ["sh", s.toneScript, "0.25", "-1280", "11", "1280", "28"],
               "the second screen's rounded geometry is wrong");

        finishSample(0, "0.2 0.3", "");
        eq(s.toneFor("DP-2"), -1, "a dark reading did not produce tone -1");
        eq(s.mixedFor("DP-2"), true, "a spread of 0.3 was not marked mixed");
        eq(s.barTone, 1, "barTone changed away from the first screen");

        // Primary-screen follow, including an unmeasured primary and no screens.
        DisplayService.monitorPrimary = "DP-2";
        eq(s.barTone, -1, "barTone did not follow a changed primary");
        DisplayService.monitorPrimary = "GHOST";
        eq(s.barTone, 0, "an unmeasured primary did not yield barTone 0");
        DisplayService.monitorPrimary = "";
        eq(s.barTone, 1, "an empty primary did not fall back to the first screen");
        eq(s.toneFor(""), 1, "toneFor('') did not read the first cache entry");
        eq(s.toneFor("NOPE"), 0, "toneFor(unknown) did not read 0");
        eq(s.fallbackFor("NOPE"), false, "fallbackFor(unknown) was not false");
        eq(s.mixedFor("NOPE"), false, "mixedFor(unknown) was not false");

        for (var i = 0; i < FakeIo.starts.length; i++)
            check(FakeIo.starts[i].active <= 1,
                  "sample start " + i + " saw more than one active process");

        // barH 0 clamps the sampled strip height to 8.
        settle(s);
        Quickshell.screens = [screenA];
        s.barH = 0;
        s.sampleScreens();
        var small = sampleProc();
        check(small !== null, "barH 0 did not start a sample");
        if (small !== null)
            eq(small.command[6], "8", "barH 0 did not clamp the height to 8");
        finishSample(1, "", "done");
    }

    function checkFailures(s) {
        settle(s);
        Quickshell.screens = [screenA, screenB];
        s.toolsChecked = true;
        s.toolsOk = true;
        NotificationService.reset();
        FakeIo.reset();

        s.sampleScreens();
        var p = sampleProc();
        check(p !== null, "a sample did not start for the failure cases");
        finishSample(4, "", "tone: bad arguments");
        eq(s.toneFor("DP-1"), 0, "a failed sample did not fall back to tone 0");
        eq(s.fallbackFor("DP-1"), true, "a failed sample was not marked fallback");
        eq(s.mixedFor("DP-1"), false, "a fallback reading was marked mixed");
        eq(s.lastError, "screen DP-1: tone: bad arguments", "the failure log text is wrong");
        eq(NotificationService.posts.length, 1, "a failed sample did not notify once");
        eq(NotificationService.posts[0].title, "Auto contrast unavailable",
           "the failure notification title is wrong");
        eq(NotificationService.posts[0].body,
           "Could not measure the bar backdrop. The bar uses a solid background. tone: bad arguments",
           "the failure notification body is wrong");
        eq(s.toolsOk, true, "exit 4 marked the tools unavailable");

        TestClock.advance(120);
        eq(sampleCount(), 2, "the next screen did not run after a failed sample");
        finishSample(5, "", "");
        eq(s.lastError, "screen DP-2: tone.sh exited 5", "a silent exit reason is wrong");
        eq(s.fallbackFor("DP-2"), true, "exit 5 was not marked fallback");
        eq(NotificationService.posts.length, 1, "a second failure was not deduplicated");
        eq(s.toolsOk, true, "exit 5 marked the tools unavailable");

        // Exit 0 without a parseable line is a fallback, not a reading.
        s.tones = ({});
        s.queue = [];
        s.sampling = "";
        s.sampleScreens();
        finishSample(0, "garbage", "");
        eq(s.lastError, "screen DP-1: tone.sh returned no reading",
           "an unparseable success reason is wrong");
        eq(s.fallbackFor("DP-1"), true, "an unparseable success was not fallback");
        eq(s.toolsOk, true, "an unparseable success marked the tools unavailable");

        // Exit 2/3 makes the tools unavailable and clears the queue.
        s.tones = ({});
        s.queue = ["GHOST"];
        s.sampling = "";
        s.sampleScreens();
        finishSample(2, "", "tone: grim is not installed");
        eq(s.toolsOk, false, "exit 2 did not mark the tools unavailable");
        eq(s.toolsChecked, true, "exit 2 did not set toolsChecked");
        eq(s.toolError, "tone: grim is not installed", "exit 2 did not store the reason");
        eq(s.queue, [], "exit 2 did not clear the queue");
        var before = sampleCount();
        s.measureBar();
        eq(sampleCount(), before, "sampling continued while the tools were bad");

        // Retry tick probes again; a failed probe resets and notifies.
        s.lastNotifyAt = 0;
        NotificationService.reset();
        TestClock.advance(60000);
eq(probeCount() >= 1, true, "the 60 s retry did not start a probe");
        finishProbe(2, "", "grim is not installed");
        eq(s.toolsChecked, true, "a failed probe did not set toolsChecked");
        eq(s.toolsOk, false, "a failed probe did not clear toolsOk");
        eq(s.toolError, "grim is not installed", "a failed probe did not store the reason");
        eq(s.queue, [], "a failed probe did not clear the queue");
        eq(s.barTone, 0, "a failed probe did not reset barTone");
        eq(s.fallbackFor("DP-1"), true, "a failed probe did not mark every screen fallback");
        eq(s.fallbackFor("DP-2"), true, "a failed probe did not mark every screen fallback");
        eq(NotificationService.posts.length, 1, "a failed probe did not notify once");
        eq(NotificationService.posts[0].body,
           "Auto contrast is off: grim is not installed. The bar uses a solid background.",
           "a failed probe notification body is wrong");

        // Probe reason order: stderr, then stdout, then the exit code.
        s.lastNotifyAt = 0;
        NotificationService.reset();
        s.checkTools();
        finishProbe(3, "no image reader", "");
        eq(s.toolError, "no image reader", "the probe stdout reason was not used");
        eq(NotificationService.posts.length, 1, "the second probe failure did not notify after reset");
        eq(NotificationService.posts[0].body,
           "Auto contrast is off: no image reader. The bar uses a solid background.",
           "the stdout-reason notification body is wrong");

        s.lastNotifyAt = 0;
        NotificationService.reset();
        s.checkTools();
        finishProbe(127, "", "");
        eq(s.toolError, "tone.sh --check exited 127", "the probe exit-code reason is wrong");
        eq(NotificationService.posts[0].body,
           "Auto contrast is off: tone.sh --check exited 127. The bar uses a solid background.",
           "the exit-code notification body is wrong");

        // A later success recovers without another notification.
        NotificationService.reset();
        s.checkTools();
        finishProbe(0, "ok grim=1 image=magick", "");
        eq(s.toolsOk, true, "a successful retry did not restore toolsOk");
        eq(s.toolsChecked, true, "a successful retry changed toolsChecked");
        eq(s.toolError, "", "a successful retry did not clear toolError");
        eq(NotificationService.posts.length, 0, "a successful retry still notified");
        drainSample(s);
    }

    function checkDedupe(s) {
        settle(s);
        NotificationService.reset();
        s.lastError = "";
        s.lastLogAt = 0;
        s.lastNotifyAt = 0;

        s.report("same text");
        eq(s.lastError, "same text", "report did not store the log text");
        check(s.lastLogAt > 0, "report did not record its time");
        var loggedAt = s.lastLogAt;
        s.report("same text");
        eq(s.lastLogAt, loggedAt, "the same log text was not suppressed");
        s.report("other text");
        eq(s.lastError, "other text", "a different log text was not logged");

        s.notifyUnavailable("one");
        eq(NotificationService.posts.length, 1, "the first notification was not posted");
        var notifiedAt = s.lastNotifyAt;
        s.notifyUnavailable("two");
        eq(NotificationService.posts.length, 1, "a second notification within 5 min was not suppressed");
        eq(s.lastNotifyAt, notifiedAt, "a suppressed notification changed lastNotifyAt");
        s.lastNotifyAt = 0;
        s.notifyUnavailable("three");
        eq(NotificationService.posts.length, 2, "a notification was not posted after the window reset");

        // The budgets are independent: logging still works while notifications
        // are suppressed, and vice versa.
        s.lastLogAt = 0;
        s.report("other text");
        eq(s.lastError, "other text", "the log budget was changed by a notification");
        s.lastNotifyAt = 0;
        s.notifyUnavailable("four");
        eq(NotificationService.posts.length, 3, "the notification budget was changed by a log");
    }

    function checkGates(s) {
        settle(s);
        Quickshell.screens = [screenA, screenB];

        Settings.bar = ({ autoContrast: false });
        eq(s.autoContrast, false, "autoContrast false was not derived");
        FakeIo.reset();
        s.measureBar();
        s.checkTools();
        eq(sampleCount(), 0, "sampling ran with autoContrast off");
        eq(probeCount(), 0, "the tool probe ran with autoContrast off");
        Settings.bar = ({});

        Settings.bar = ({ barEnabled: false });
        eq(s.barEnabled, false, "barEnabled false was not derived");
        FakeIo.reset();
        s.measureBar();
        s.checkTools();
        eq(sampleCount(), 0, "sampling ran with the bar disabled");
        eq(probeCount(), 0, "the tool probe ran with the bar disabled");
        Settings.bar = ({});

        s.tones = ({ "DP-1": { tone: 1, value: 0.9, spread: 0.05, at: 0, fallback: false } });
        Settings.bar = ({ barBackgroundMode: "solid" });
        eq(s.barBackgroundMode, "solid", "solid mode was not derived");
        FakeIo.reset();
        s.measureBar();
        s.checkTools();
        eq(sampleCount(), 0, "sampling ran in solid mode");
        eq(probeCount(), 0, "the tool probe ran in solid mode");
        eq(Object.keys(s.tones).length, 1, "solid mode cleared existing readings");
        Settings.bar = ({});
        eq(Object.keys(s.tones).length, 1, "transparent mode cleared existing readings");
        TestClock.advance(350);
        eq(sampleCount(), 1, "transparent mode did not reschedule a sample");
        finishSample(1, "", "solid exit");
        drainSample(s);

        s.gaming = true;
        s.queue = ["DP-2"];
        FakeIo.reset();
        s.measureBar();
        eq(sampleCount(), 0, "sampling ran while gaming");
        eq(s.queue, ["DP-2"], "gaming cleared the pending queue");
        s.gaming = false;
        s.sampleScreens();
        eq(sampleCount(), 1, "sampling did not resume after gaming");
        finishSample(1, "", "gaming exit");
        drainSample(s);

        s.toolsChecked = false;
        s.toolsOk = true;
        s.tones = ({});
        s.queue = [];
        s.sampling = "";
        FakeIo.reset();
        s.measureBar();
        eq(sampleCount(), 0, "sampling ran before the lazy probe");
        eq(probeCount(), 1, "the lazy probe did not start");
        finishProbe(0, "ok grim=1 image=magick", "");
        eq(sampleCount(), 1, "a successful lazy probe did not queue due screens");
        finishSample(1, "", "lazy exit");
        drainSample(s);

        s.toolsChecked = true;
        s.toolsOk = false;
        FakeIo.reset();
        s.measureBar();
        eq(sampleCount(), 0, "sampling ran with failed tools");
        s.toolsOk = true;
        drainSample(s);
    }

    function checkTriggers(s) {
        settle(s);
        Quickshell.screens = [screenA, screenB];

        s.tones = ({});
        FakeIo.reset();
        s.barH = 30;
        eq(sampleCount(), 0, "barH sampled before the 350 ms debounce");
        TestClock.advance(349);
        eq(sampleCount(), 0, "barH sampled before 350 ms");
        TestClock.advance(1);
        eq(sampleCount(), 1, "barH did not restart the 350 ms debounce");
        finishSample(1, "", "barH exit");
        drainSample(s);

        s.tones = ({});
        FakeIo.reset();
        Settings.bar = ({ darkMode: false });
        eq(s.darkMode, false, "darkMode false was not derived");
        TestClock.advance(350);
        eq(sampleCount(), 1, "darkMode did not restart the debounce");
        finishSample(1, "", "dark exit");
        drainSample(s);

        s.tones = ({});
        FakeIo.reset();
        s.wallpaperAccent = "#aabbcc";
        TestClock.advance(350);
        eq(sampleCount(), 1, "wallpaperAccent did not restart the debounce");
        finishSample(1, "", "wallpaper exit");
        drainSample(s);

        s.tones = ({});
        FakeIo.reset();
        s.glassClients = ["window"];
        TestClock.advance(350);
        eq(sampleCount(), 1, "glassClients did not restart the debounce");
        finishSample(1, "", "glass exit");
        drainSample(s);

        // Re-enabling the bar or auto contrast with bad tools marks every
        // current screen fallback instead of leaving stale text.
        Settings.bar = ({ barEnabled: false });
        s.toolsChecked = true;
        s.toolsOk = false;
        s.toolError = "probe failed";
        Settings.bar = ({});
        eq(s.fallbackFor("DP-1"), true, "re-enabling the bar did not mark screens fallback");
        eq(s.fallbackFor("DP-2"), true, "re-enabling the bar did not mark every screen");
        eq(s.barTone, 0, "re-enabling the bar kept a stale barTone");

        Settings.bar = ({ autoContrast: false });
        s.toolsChecked = true;
        s.toolsOk = false;
        s.toolError = "probe failed";
        Settings.bar = ({});
        eq(s.fallbackFor("DP-1"), true, "re-enabling auto contrast did not mark screens fallback");
        eq(s.fallbackFor("DP-2"), true, "re-enabling auto contrast did not mark every screen");

        s.toolsOk = true;
        s.toolsChecked = true;
        s.toolError = "";
        drainSample(s);
    }

    function checkScreens(s) {
        settle(s);
        var a = screenA, b = screenB;
        Quickshell.screens = [a, b];
        s.tones = ({
            "DP-1": { tone: 1, value: 0.9, spread: 0.05, at: 0, fallback: false },
            "DP-2": { tone: -1, value: 0.2, spread: 0.3, at: 0, fallback: false },
            "GONE": { tone: 1, value: 0.9, spread: 0.05, at: 0, fallback: false }
        });
        s.barTone = 1;
        Quickshell.screens = [a, b];
        eq(Object.keys(s.tones).indexOf("GONE"), -1,
           "a screens change did not prune the departed screen");
        eq(s.toneFor("DP-1"), 1, "a screens change lost a live reading");

        s.toolsChecked = true;
        s.toolsOk = false;
        s.toolError = "probe failed";
        Quickshell.screens = [a];
        eq(s.toneFor("DP-2"), 0, "a screens change did not prune DP-2");
        eq(s.fallbackFor("DP-1"), true,
           "a screens change with bad tools did not mark the screen fallback");

        s.toolsOk = true;
        s.toolsChecked = true;
        s.toolError = "";
        s.tones = ({});
        FakeIo.reset();
        Quickshell.screens = [b];
        TestClock.advance(350);
        eq(sampleCount(), 1, "a screens change did not reschedule a sample");
        finishSample(1, "", "screens exit");
        drainSample(s);
    }

    function checkCache(s) {
        settle(s);
        var list = [], tones = {};
        for (var i = 1; i <= 17; i++) {
            list.push({ name: "S" + i, x: 0, y: 0, width: 100, height: 100 });
            tones["S" + i] = { tone: i === 2 ? 1 : -1, value: 0.5, spread: 0.05, at: i, fallback: false };
        }
        Quickshell.screens = list;
        s.tones = tones;
        s.toolsChecked = true;
        s.toolsOk = true;
        s.sampleScreens();
        eq(Object.keys(s.tones).length, 16, "the cache was not capped at 16 entries");
        eq(Object.keys(s.tones).indexOf("S1"), -1, "the oldest cache entry was not dropped");
        eq(Object.keys(s.tones).indexOf("S2"), 0, "the newest entries were not kept");
        eq(s.cacheLimit, 16, "cacheLimit is not 16");
        eq(s.toneFor(""), 1, "toneFor('') did not read the first insertion-order entry");
        eq(s.toneFor("S17"), -1, "toneFor did not read a named entry");
        eq(s.toneFor("NOPE"), 0, "toneFor did not read 0 for an unknown name");
        finishSample(1, "", "cache exit");
        drainSample(s);
    }

    function checkExitGate(s) {
        settle(s);
        Quickshell.screens = [screenA];
        s.tones = ({});
        FakeIo.reset();
        s.sampleScreens();
        eq(sampleCount(), 1, "the gate-close sample did not start");
        Settings.bar = ({ autoContrast: false });
        finishSample(0, "0.9 0.05", "");
        eq(s.tones, {}, "a sample that finished after the gate closed was recorded");
        eq(s.queue, [], "a gate close left a queue");
        eq(s.sampling, "", "a gate close left the sampling marker");
        eq(NotificationService.posts.length, 0, "a gate-close discard notified");
        TestClock.advance(500);
        eq(sampleCount(), 1, "a gate close still staggered another sample");
        Settings.bar = ({});
    }

    function checkMissing(s) {
        settle(s);
        Quickshell.screens = [screenB];
        s.toolsChecked = true;
        s.toolsOk = true;
        s.queue = ["GONE", "DP-2"];
        FakeIo.reset();
        s.pump();
        eq(sampleCount(), 1, "a missing queued screen stopped the next sample");
        var p = sampleProc();
        eq(p.command[3], "-1280", "the next queued screen sampled the wrong geometry");
        finishSample(1, "", "missing exit");
        drainSample(s);

        // Duplicate and empty screen names collapse to one cache key.
        Quickshell.screens = [
            { name: "DUP", x: 0, y: 0, width: 100, height: 100 },
            { name: "DUP", x: 0, y: 0, width: 200, height: 100 },
            { name: "", x: 0, y: 0, width: 100, height: 100 }
        ];
        s.tones = ({});
        FakeIo.reset();
        s.sampleScreens();
        eq(sampleCount(), 1, "duplicate screen names queued more than one sample");
        finishSample(0, "0.5 0.05", "");
        TestClock.advance(200);
        eq(sampleCount(), 1, "a duplicate screen name was sampled twice");
        eq(Object.keys(s.tones), ["DUP"], "duplicate/empty screen names produced extra cache keys");
    }

    function checkReset(s) {
        settle(s);
        s.toolsChecked = true;
        s.toolsOk = false;
        s.toolError = "probe failed";
        s.queue = ["DP-1"];
        s.sampling = "DP-2";
        s.tones = ({ "DP-1": { tone: 1, value: 0.9, spread: 0.05, at: 1, fallback: false } });
        s.barTone = 1;
        s.reset();
        eq(s.queue, [], "reset left the queue");
        eq(s.sampling, "", "reset left the sampling marker");
        eq(s.tones, {}, "reset left the readings");
        eq(s.barTone, 0, "reset left barTone");
        eq(s.toolsChecked, true, "reset cleared toolsChecked");
        eq(s.toolsOk, false, "reset cleared toolsOk");
        eq(s.toolError, "probe failed", "reset cleared toolError");
        s.toolsOk = true;
        s.toolError = "";
    }

    function checkNativeWallpaper(s) {
        settle(s);
        PathInfo.reset();
        Quickshell.screens = [screenA];
        s.barH = 28;
        Settings.bar = ({ wallpaperPath: "file:///tmp/wall%201.png" });
        TestClock.advance(400);
        // Invalid native reading falls back to tone.sh.
        eq(PathInfo.calls.length > 0, true, "static wallpaper did not call PathInfo.sampleImageTone");
        eq(PathInfo.calls[0].imagePath, "/tmp/wall 1.png", "file:// wallpaper path was not decoded");
        if (sampleProc()) finishSample(1, "", "drain");

        settle(s);
        PathInfo.reset();
        Quickshell.screens = [screenA];
        s.barH = 28;
        s.toolsChecked = false;
        s.toolsOk = false;
        s.toolError = "stale";
        PathInfo.nextReading = ({ valid: true, value: 0.9, spread: 0.05 });
        FakeIo.reset();
        Settings.bar = ({ wallpaperPath: "/tmp/native-wall.png" });
        eq(PathInfo.calls.length, 1, "native wallpaper sample did not invoke PathInfo once");
        eq(PathInfo.calls[0].imagePath, "/tmp/native-wall.png", "native wallpaper path mismatch");
        eq(sampleCount(), 0, "successful native wallpaper sample spawned tone.sh");
        eq(s.toneFor("DP-1"), 1, "native bright reading did not produce tone 1");
        eq(s.barTone, 1, "native reading did not update barTone");
        eq(s.toolsChecked, false, "native wallpaper sample should leave toolsChecked false for video fallback");
        eq(s.toolError, "", "native wallpaper sample left toolError set");

        PathInfo.reset();
        Settings.bar = ({});
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-tone: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-tone: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-tone: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        Settings.bar = ({});
        Quickshell.screens = [screenA, screenB];
        var s = ToneService;
        checkDefaults(s);
        checkSampling(s);
        settle(s);
        checkFailures(s);
        checkDedupe(s);
        checkGates(s);
        checkTriggers(s);
        checkScreens(s);
        checkCache(s);
        checkExitGate(s);
        checkMissing(s);
        checkReset(s);
        checkNativeWallpaper(s);
        finish();
    }

    Component.onCompleted: {
        try {
            Qt.uiLanguage = "en";
            run();
        } catch (e) {
            console.error("backend-tone: exception: " + e);
            Qt.exit(2);
        }
    }
}
