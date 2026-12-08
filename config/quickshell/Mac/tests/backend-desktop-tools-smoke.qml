// Behaviour smoke for the real services/DesktopToolsService.qml.
//
// Run by backend-desktop-tools.test.sh with a temporary import path:
//   QtQuick            fake Timer + TestClock (260/40/250 ms timers)
//   Quickshell         screens, env and recording execDetached
//   Quickshell.Hyprland socket path + recording HyprlandRequest
//   Quickshell.Io      fake Process/StdioCollector/FileView
//   LerpSystem         fake SystemInhibitor with an injectable error
//   LerpTestServices   copied service + fake Settings/NotificationService/Paths
//   ui/I18n.js         identity translator
//
// Every assertion is on observable state, process argv, requests, Settings
// writes or notification pairs. No real fd/find/bash/hyprsunset runs and no
// source text is inspected.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import LerpSystem
import LerpTestServices 1.0

Scope {
    id: t

    property var failures: []
    property int checks: 0

    readonly property string nightMessage: "Night Shift could not start (hyprsunset is missing or failed)."
    readonly property string awakeMessage: "Keep Awake could not start (systemd-inhibit is missing or failed)."

    function check(condition, message) {
        checks++;
        if (!condition) failures.push(message);
    }

    function eq(actual, expected, message) {
        checks++;
        var a = JSON.stringify(actual);
        var e = JSON.stringify(expected);
        if (a !== e)
            failures.push(message + " | expected " + e + " | got " + a);
    }

    function hasSuffix(value, suffix) {
        var s = String(value);
        return s.length >= suffix.length && s.slice(s.length - suffix.length) === suffix;
    }

    function searchProcess() {
        return ProcessLog.byPrefix("sh");
    }

    function recentProcess() {
        return ProcessLog.bySuffix("recent-files.sh");
    }

    function nightProcess() {
        return ProcessLog.byPrefix("hyprsunset");
    }

    function lastWrite(service) {
        var calls = Settings.calls;
        return calls.length > 0 ? calls[calls.length - 1] : null;
    }

    function resetSearch() {
        var p = searchProcess();
        if (p) p.abort();
        DesktopToolsService.fileQuery = "";
        DesktopToolsService.fileSearchFor = "";
        DesktopToolsService.fileSearchPending = false;
        DesktopToolsService.fileHits = [];
        DesktopToolsService.fileCache = ({});
        if (p) {
            p.invocations = [];
            p.starts = 0;
            p.stops = 0;
        }
        TestClock.advance(300);
    }

    function resetRecent() {
        var p = recentProcess();
        if (p) p.abort();
        DesktopToolsService.recentHits = [];
        DesktopToolsService.recentLoading = false;
        if (p) {
            p.invocations = [];
            p.starts = 0;
            p.stops = 0;
        }
        TestClock.advance(10);
    }

    function startSearch(query) {
        resetSearch();
        DesktopToolsService.updateFileSearch(query);
        TestClock.advance(260);
        return searchProcess();
    }

    function relResult(offset) {
        // Use the fractional current time so Math.round(d) sees exactly the
        // requested offset, not offset + sub-second fraction from flooring.
        var now = Date.now() / 1000;
        return DesktopToolsService.relTime(now - offset);
    }

    function setup() {
        // First access constructs the singleton and its three Process objects.
        var service = DesktopToolsService;
        Settings.reset();
        NotificationService.reset();
        Quickshell.reset();
        HyprlandRequest.reset();
        ProcessLog.clear();
        SystemInhibitorLog.reset();
        service.fileQuery = "";
        service.fileSearchFor = "";
        service.fileSearchPending = false;
        service.fileHits = [];
        service.fileCache = ({});
        service.recentHits = [];
        service.recentLoading = false;
        service.dnd = false;
        service.nightError = "";
        service.awakeError = "";
    }

    // ── T1, T14: surface, initial state and strict Settings inputs ──────────
    function testSurface() {
        eq(DesktopToolsService.fileQuery, "", "fileQuery is not initially empty");
        eq(DesktopToolsService.fileSearchFor, "", "fileSearchFor is not initially empty");
        eq(DesktopToolsService.fileSearchPending, false, "fileSearchPending is not initially false");
        eq(DesktopToolsService.fileHits, [], "fileHits is not initially empty");
        eq(DesktopToolsService.fileCache, {}, "fileCache is not initially empty");
        eq(DesktopToolsService.recentHits, [], "recentHits is not initially empty");
        eq(DesktopToolsService.recentLoading, false, "recentLoading is not initially false");
        eq(DesktopToolsService.dnd, false, "dnd is not initially false");
        eq(DesktopToolsService.nightTemp, 4000, "nightTemp default is not 4000");
        eq(DesktopToolsService.nightOn, false, "nightOn is not initially false");
        eq(DesktopToolsService.nightError, "", "nightError is not initially empty");
        eq(DesktopToolsService.keepAwake, false, "keepAwake is not initially false");
        eq(DesktopToolsService.awakeError, "", "awakeError is not initially empty");

        check(typeof DesktopToolsService.host === "undefined",
              "the tool service declares a host property");
        var fns = ["cacheRemember", "updateFileSearch", "loadRecents", "openPath",
                   "relTime", "toggleDnd", "setNightOn", "toggleNight",
                   "setKeepAwake", "toggleKeepAwake"];
        for (var i = 0; i < fns.length; i++)
            check(typeof DesktopToolsService[fns[i]] === "function",
                  "public function " + fns[i] + " is missing");

        check(hasSuffix(DesktopToolsService.recentScript, "/assets/recent-files.sh"),
              "recentScript does not resolve to assets/recent-files.sh");
        check(hasSuffix(DesktopToolsService.openPathScript, "/assets/open-path.sh"),
              "openPathScript does not resolve to assets/open-path.sh");
        check(DesktopToolsService.recentScript.charAt(0) === "/",
              "recentScript is not an absolute path");
        check(DesktopToolsService.openPathScript.charAt(0) === "/",
              "openPathScript is not an absolute path");

        Settings.system = null;
        Settings.power = null;
        eq(DesktopToolsService.nightTemp, 4000, "a missing Settings.system lost the 4000 default");
        eq(DesktopToolsService.nightOn, false, "a missing Settings.system made nightOn true");
        eq(DesktopToolsService.keepAwake, false, "a missing Settings.power made keepAwake true");

        Settings.system = ({ nightTemp: 2500, nightOn: false });
        Settings.power = ({ keepAwake: false });
        eq(DesktopToolsService.nightTemp, 2500, "nightTemp did not read 2500");
        Settings.system = ({ nightTemp: 6000, nightOn: false });
        eq(DesktopToolsService.nightTemp, 6000, "nightTemp did not read 6000");
        Settings.system = ({ nightTemp: null, nightOn: false });
        eq(DesktopToolsService.nightTemp, 0, "a null nightTemp was not coerced by Number");
        Settings.system = ({ nightOn: false });
        eq(DesktopToolsService.nightTemp, 4000, "an absent nightTemp lost the 4000 default");

        Settings.system = ({ nightTemp: 4000, nightOn: 1 });
        Settings.power = ({ keepAwake: 1 });
        eq(DesktopToolsService.nightOn, false, "nightOn 1 was treated as true");
        eq(DesktopToolsService.keepAwake, false, "keepAwake 1 was treated as true");
        Settings.system = ({ nightTemp: 4000, nightOn: "true" });
        Settings.power = ({ keepAwake: "true" });
        eq(DesktopToolsService.nightOn, false, "nightOn \"true\" was treated as true");
        eq(DesktopToolsService.keepAwake, false, "keepAwake \"true\" was treated as true");
        Settings.system = ({ nightTemp: 4000, nightOn: null });
        Settings.power = ({ keepAwake: null });
        eq(DesktopToolsService.nightOn, false, "a null nightOn was treated as true");
        eq(DesktopToolsService.keepAwake, false, "a null keepAwake was treated as true");
        Settings.system = ({ nightTemp: 4000, nightOn: true });
        Settings.power = ({ keepAwake: false });
        eq(DesktopToolsService.nightOn, true, "a strict true nightOn was not read");
        Settings.system = ({ nightTemp: 4000, nightOn: false });
        eq(DesktopToolsService.nightOn, false, "nightOn did not follow the store back to false");
    }

    // ── T2-T4: search command, argv, debounce result parsing ───────────────
    function testSearchCommand() {
        var q = "needle with spaces";
        var p = startSearch(q);
        eq(DesktopToolsService.fileQuery, q, "fileQuery did not hold the requested query");
        eq(DesktopToolsService.fileSearchFor, q, "fileSearchFor did not hold the started query");
        eq(DesktopToolsService.fileSearchPending, true, "fileSearchPending was not true while running");
        eq(p.invocations.length, 1, "the search process was not started exactly once");

        var argv = p.invocations[0];
        eq(argv.length, 5, "the search argv did not have five entries");
        eq(argv[0], "sh", "the search did not run through sh");
        eq(argv[1], "-c", "the search did not use sh -c");
        eq(argv[3], "sh", "the search did not pass $0 to the shell");
        eq(argv[4], q, "the query was not passed as one positional argument");
        var script = String(argv[2]);
        check(script.indexOf("fd") >= 0, "the search command has no fd branch");
        check(script.indexOf("fdfind") >= 0, "the search command has no fdfind branch");
        check(script.indexOf("find") >= 0, "the search command has no find branch");
        check(script.indexOf("timeout 3") >= 0, "the fd branch lost its 3 second timeout");
        check(script.indexOf("timeout 4") >= 0, "the find branch lost its 4 second timeout");
        check(script.indexOf("--max-results 60") >= 0, "the fd branch lost the 60 result cap");
        check(script.indexOf("head -n 60") >= 0, "the find branch lost the 60 result cap");
        check(script.indexOf("\\( -type f -o -type d \\)") >= 0,
              "the find fallback lost its grouped -type f -o -type d filter");
        check(script.indexOf("--exclude .cache") >= 0, "the fd branch lost the .cache exclusion");
        check(script.indexOf("--exclude .git") >= 0, "the fd branch lost the .git exclusion");
        check(script.indexOf("--exclude node_modules") >= 0, "the fd branch lost the node_modules exclusion");
        check(script.indexOf("--exclude Trash") >= 0, "the fd branch lost the Trash exclusion");
        check(script.indexOf("'*/.local/share/Trash/*'") >= 0,
              "the find branch lost the Trash exclusion");
        check(script.indexOf("-not -path '*/.git/*'") >= 0,
              "the find branch lost the .git exclusion");
        check(script.indexOf("-not -path '*/node_modules/*'") >= 0,
              "the find branch lost the node_modules exclusion");
        check(script.indexOf("$HOME") >= 0, "the search does not root at $HOME");
        check(script.indexOf(q) < 0, "the query was interpolated into the shell script");

        p.finish(0, "one\n\n two \nthree\n");
        eq(DesktopToolsService.fileHits, ["one", " two ", "three"],
           "search output was not trimmed/dropped-empty-lines as contract");
        eq(DesktopToolsService.fileSearchPending, false, "pending stayed true after results");
        eq(DesktopToolsService.fileCache[q], ["one", " two ", "three"],
           "the current query result was not cached");

        var lines = [];
        for (var i = 0; i < 61; i++) lines.push("/tmp/lerp-result-" + i);
        p = startSearch("many");
        p.finish(0, lines.join("\n") + "\n");
        eq(DesktopToolsService.fileHits.length, 61,
           "a fake 61-line output was re-capped by the client");

        var quoted = "a\tb\"c -lead";
        p = startSearch(quoted);
        eq(p.invocations[0][4], quoted,
           "a query with a tab, quote and leading dash was not one argv entry");
        check(String(p.invocations[0][2]).indexOf(quoted) < 0,
              "a quoted query was interpolated into the shell script");
        p.finish(0, "");

        p = startSearch("-lead");
        eq(p.invocations[0][4], "-lead",
           "a leading-dash query was not passed as one argv entry");
        check(String(p.invocations[0][2]).indexOf("-lead") < 0,
              "a leading-dash query was interpolated into the shell script");
        check(String(p.invocations[0][2]).indexOf("-- \"$1\" \"$HOME\"") >= 0,
              "the fd/fdfind branches do not shield a leading-dash query with --");
        p.finish(0, "");
    }

    // ── T5: debounce 260 ms, empty query, equal uncached query ─────────────
    function testDebounce() {
        resetSearch();
        DesktopToolsService.updateFileSearch("one");
        TestClock.advance(100);
        DesktopToolsService.updateFileSearch("two");
        TestClock.advance(100);
        DesktopToolsService.updateFileSearch("three");
        TestClock.advance(259);
        eq(searchProcess().invocations.length, 0,
           "the 260 ms debounce fired one millisecond early");
        TestClock.advance(1);
        eq(searchProcess().invocations.length, 1,
           "three rapid queries did not coalesce into one process");
        eq(searchProcess().invocations[0][4], "three",
           "the debounce did not start the latest query");

        resetSearch();
        DesktopToolsService.updateFileSearch("");
        TestClock.advance(300);
        eq(searchProcess().invocations.length, 0, "an empty query started a process");
        eq(DesktopToolsService.fileSearchPending, true,
           "an empty query did not leave pending true");
        eq(DesktopToolsService.fileHits, [], "an empty query did not clear hits");

        resetSearch();
        DesktopToolsService.updateFileSearch("same");
        TestClock.advance(150);
        DesktopToolsService.updateFileSearch("same");
        TestClock.advance(259);
        eq(searchProcess().invocations.length, 0,
           "a repeated equal query started before the debounce");
        TestClock.advance(1);
        eq(searchProcess().invocations.length, 1,
           "a repeated uncached query did not start exactly once");
        eq(searchProcess().invocations[0][4], "same",
           "the repeated query started with the wrong argument");

        resetSearch();
        DesktopToolsService.cacheRemember("cached", ["hit"]);
        DesktopToolsService.updateFileSearch("other");
        DesktopToolsService.updateFileSearch("cached");
        eq(DesktopToolsService.fileHits, ["hit"], "a cache hit did not apply immediately");
        eq(DesktopToolsService.fileSearchPending, false,
           "a cache hit did not clear pending");
        TestClock.advance(300);
        eq(searchProcess().invocations.length, 0,
           "a cache hit left the debounce running");
    }

    // ── T6: cache LRU, empty result, 32-entry cap ──────────────────────────
    function testCache() {
        resetSearch();
        for (var i = 0; i < 33; i++)
            DesktopToolsService.cacheRemember("q" + i, ["v" + i]);
        var keys = Object.keys(DesktopToolsService.fileCache);
        eq(keys.length, 32, "the cache did not stop at 32 entries");
        check(DesktopToolsService.fileCache.q0 === undefined,
              "the 33rd insert did not evict the oldest query");
        check(DesktopToolsService.fileCache.q1 !== undefined,
              "the cache evicted the second-oldest query too");
        check(DesktopToolsService.fileCache.q32 !== undefined,
              "the newest query is missing from the cache");
        eq(keys[0], "q1", "the cache's recency order does not start at q1");
        eq(keys[31], "q32", "the cache's recency order does not end at q32");

        DesktopToolsService.cacheRemember("q5", ["moved"]);
        keys = Object.keys(DesktopToolsService.fileCache);
        eq(keys.length, 32, "re-inserting a cached query changed the entry count");
        eq(keys[31], "q5", "re-inserting a cached query did not move it to the newest end");
        eq(DesktopToolsService.fileCache.q5, ["moved"],
           "re-inserting a cached query did not replace its value");

        DesktopToolsService.cacheRemember("empty", []);
        var p = searchProcess();
        p.invocations = [];
        DesktopToolsService.updateFileSearch("empty");
        eq(DesktopToolsService.fileHits, [], "an empty cached array was not applied as a hit");
        eq(DesktopToolsService.fileSearchPending, false,
           "an empty cached array did not clear pending");
        eq(p.invocations.length, 0, "an empty cached array started a process");

        DesktopToolsService.cacheRemember("hit", ["a", "b"]);
        DesktopToolsService.updateFileSearch("hit");
        eq(DesktopToolsService.fileHits, ["a", "b"], "an immediate cache hit lost its list");
        eq(DesktopToolsService.fileSearchPending, false,
           "an immediate cache hit did not clear pending");
        eq(p.invocations.length, 0, "an immediate cache hit started a process");
        TestClock.advance(10000);
        DesktopToolsService.updateFileSearch("hit");
        eq(DesktopToolsService.fileHits, ["a", "b"],
           "a cache entry expired or changed after time passed");
    }

    // ── T7: cache hit while an older process runs; stale result ────────────
    function testStale() {
        resetSearch();
        DesktopToolsService.cacheRemember("cached", ["cached-hit"]);
        DesktopToolsService.updateFileSearch("alpha");
        TestClock.advance(260);
        var p = searchProcess();
        eq(p.invocations.length, 1, "the alpha search did not start");
        eq(DesktopToolsService.fileSearchFor, "alpha",
           "the alpha search was not recorded as started");
        check(p.running, "the alpha process is not running");

        DesktopToolsService.updateFileSearch("cached");
        eq(DesktopToolsService.fileHits, ["cached-hit"],
           "a cache hit while an older process ran did not apply immediately");
        eq(DesktopToolsService.fileSearchPending, false,
           "a cache hit while an older process ran did not clear pending");
        check(p.running, "the cache hit cancelled the older process");

        p.finish(0, "stale");
        eq(DesktopToolsService.fileHits, ["cached-hit"],
           "a stale result replaced the cached hit");
        TestClock.advance(260);
        eq(p.invocations.length, 2,
           "the stale exit did not schedule the redundant latest search");
        eq(p.invocations[1][4], "cached",
           "the redundant search did not use the cached query");
        p.finish(0, "fresh");
        eq(DesktopToolsService.fileHits, ["fresh"],
           "the redundant latest search did not apply its result");
    }

    // ── T8: empty stdout, exit without stdout, never emits, failure ---------
    function testProcessEdges() {
        var p = startSearch("emptyout");
        p.finish(0, "");
        eq(DesktopToolsService.fileHits, [], "empty stdout did not apply an empty list");
        eq(DesktopToolsService.fileSearchPending, false,
           "empty stdout did not clear pending");
        eq(DesktopToolsService.fileCache.emptyout, [],
           "empty stdout was not cached as an empty list");

        p = startSearch("exitonly");
        p.exitOnly(1);
        eq(DesktopToolsService.fileHits, [], "an exit without stdout produced hits");
        eq(DesktopToolsService.fileSearchPending, true,
           "an exit without stdout changed pending (current contract)");
        eq(NotificationService.posts.length, 0,
           "a search failure posted a notification");

        p = startSearch("never");
        eq(DesktopToolsService.fileSearchPending, true,
           "a running search did not leave pending true");
        eq(DesktopToolsService.fileHits, [], "a running search produced hits early");
        p.finish(0, "never-hit");
        eq(DesktopToolsService.fileHits, ["never-hit"],
           "a search that finally emitted stdout did not apply its result");

        p = startSearch("failed");
        p.finish(1, "partial");
        eq(DesktopToolsService.fileHits, ["partial"],
           "a nonzero exit discarded its stdout result");
        eq(DesktopToolsService.fileSearchPending, false,
           "a nonzero exit left pending true after stdout");

        p = startSearch("first");
        DesktopToolsService.updateFileSearch("second");
        eq(DesktopToolsService.fileHits, [], "a newer query did not clear the old hits");
        p.finish(0, "stale-first");
        eq(DesktopToolsService.fileHits, [],
           "a result for a no-longer-current query was applied");
        TestClock.advance(260);
        eq(p.invocations.length, 2,
           "the mismatched result did not start the latest query");
        eq(p.invocations[1][4], "second",
           "the restarted search did not use the latest query");
        p.finish(0, "fresh-second");
        eq(DesktopToolsService.fileHits, ["fresh-second"],
           "the latest query's result was not applied");
    }

    // ── T9-T10: recents parser and loading guard ───────────────────────────
    function testRecents() {
        resetRecent();
        var p = recentProcess();
        DesktopToolsService.loadRecents();
        eq(DesktopToolsService.recentLoading, true, "loadRecents did not set loading");
        eq(p.invocations.length, 1, "loadRecents did not start exactly one process");
        eq(p.invocations[0][0], "bash", "recents did not run through bash");
        eq(p.invocations[0][1], DesktopToolsService.recentScript,
           "recents used the wrong script path");
        eq(p.invocations[0][2], "40", "recents did not request 40 records");
        DesktopToolsService.loadRecents();
        eq(p.invocations.length, 1, "a second loadRecents while running started a process");

        var text = "1700000000\tf\t/tmp/a\n"
                 + "1700000001\td\t/tmp/dir\n"
                 + "broken\n"
                 + "1700000002\tf\t\n"
                 + "1700000003\tf\t/tmp/tab\tname\n"
                 + "notnum\tf\t/tmp/nonnum\n"
                 + "1700000000\tf\t/tmp/a\n";
        p.finish(0, text);
        eq(DesktopToolsService.recentHits,
           [{ t: 1700000000, kind: "f", path: "/tmp/a" },
            { t: 1700000001, kind: "d", path: "/tmp/dir" },
            { t: 1700000003, kind: "f", path: "/tmp/tab\tname" },
            { t: 0, kind: "f", path: "/tmp/nonnum" },
            { t: 1700000000, kind: "f", path: "/tmp/a" }],
           "the recents parser changed the record shape or kept duplicates incorrectly");
        eq(DesktopToolsService.recentLoading, false, "recents loading did not clear on finish");

        DesktopToolsService.recentHits = [{ t: 1, kind: "f", path: "/tmp/keep" }];
        p.invocations = [];
        p.abort();
        DesktopToolsService.recentLoading = false;
        DesktopToolsService.loadRecents();
        p.exitOnly(1);
        eq(DesktopToolsService.recentHits, [{ t: 1, kind: "f", path: "/tmp/keep" }],
           "a failed recents run replaced the previous list");
        eq(DesktopToolsService.recentLoading, false,
           "a failed recents exit did not clear loading");

        p.invocations = [];
        DesktopToolsService.loadRecents();
        p.finish(0, "");
        eq(DesktopToolsService.recentHits, [],
           "an empty recents stream did not produce an empty list");
        eq(DesktopToolsService.recentLoading, false,
           "an empty recents stream left loading true");
    }

    // ── T11: openPath argv, no wait, no service notification ───────────────
    function testOpenPath() {
        Quickshell.reset();
        NotificationService.reset();
        var p = searchProcess();
        var before = p.invocations.length;
        DesktopToolsService.openPath("/tmp/lerp a b\tc");
        eq(Quickshell.calls.length, 1, "openPath did not call execDetached once");
        eq(Quickshell.calls[0], ["bash", DesktopToolsService.openPathScript, "/tmp/lerp a b\tc"],
           "openPath did not pass the path as one argv entry");
        DesktopToolsService.openPath("/tmp/lerp-missing");
        eq(Quickshell.calls.length, 2, "openPath on a missing path was skipped or waited");
        eq(NotificationService.posts.length, 0,
           "openPath posted a notification from the service");
        eq(p.invocations.length, before, "openPath started a Process");
    }

    // ── T13: DND is local only ─────────────────────────────────────────────
    function testDnd() {
        Settings.reset();
        Quickshell.reset();
        NotificationService.reset();
        DesktopToolsService.dnd = false;
        DesktopToolsService.toggleDnd();
        eq(DesktopToolsService.dnd, true, "toggleDnd did not set dnd true");
        DesktopToolsService.toggleDnd();
        eq(DesktopToolsService.dnd, false, "toggleDnd did not set dnd false");
        eq(Settings.calls.length, 0, "toggleDnd wrote a settings key");
        eq(Quickshell.calls.length, 0, "toggleDnd ran an external DND daemon");
        eq(NotificationService.posts.length, 0, "toggleDnd posted a notification");
    }

    // ── T12: relTime thresholds and date fallback ─────────────────────────
    function testRelTime() {
        eq(relResult(0), "Just now", "relTime(now) is not Just now");
        eq(relResult(10), "Just now", "relTime(10 s) is not Just now");
        eq(relResult(89), "Just now", "relTime(89 s) is not Just now");
        eq(relResult(90), "2 min ago", "relTime(90 s) is not 2 min ago");
        eq(relResult(3599), "60 min ago", "relTime(3599 s) is not 60 min ago");
        eq(relResult(3600), "1 hour ago", "relTime(3600 s) is not 1 hour ago");
        eq(relResult(7199), "2 hours ago", "relTime(7199 s) is not 2 hours ago");
        eq(relResult(86399), "24 hours ago", "relTime(86399 s) is not 24 hours ago");
        eq(relResult(86400), "Yesterday", "relTime(86400 s) is not Yesterday");
        eq(relResult(172799), "Yesterday", "relTime(172799 s) is not Yesterday");
        eq(relResult(172800), "2 days ago", "relTime(172800 s) is not 2 days ago");
        eq(relResult(2591999), "30 days ago", "relTime(2591999 s) is not 30 days ago");
        var t = Date.now() / 1000 - 2592000;
        eq(DesktopToolsService.relTime(t),
           Qt.formatDate(new Date(t * 1000), "d MMM yyyy"),
           "relTime(2592000 s) did not use the date fallback");
        eq(DesktopToolsService.relTime(Date.now() / 1000 + 1000),
           "Just now", "a future timestamp is not Just now");
    }

    // ── T20-T22: Keep Awake authority and inhibitor rollback ───────────────
    function testKeepAwake() {
        Settings.reset();
        NotificationService.reset();
        SystemInhibitorLog.reset();
        var inhibitor = SystemInhibitorLog.first();
        check(inhibitor !== null, "the service did not create a SystemInhibitor");
        eq(DesktopToolsService.keepAwake, false, "keepAwake is not initially false");
        eq(inhibitor.active, false, "the inhibitor is not initially inactive");

        DesktopToolsService.setKeepAwake(true);
        eq(lastWrite(), { section: "power", key: "keepAwake", value: true },
           "setKeepAwake(true) did not write the strict boolean");
        eq(DesktopToolsService.keepAwake, true, "keepAwake did not follow the store");
        eq(inhibitor.active, true, "the inhibitor did not follow keepAwake");

        DesktopToolsService.awakeError = "stale";
        var writes = Settings.calls.length;
        DesktopToolsService.setKeepAwake(true);
        eq(DesktopToolsService.awakeError, "", "a same-state setKeepAwake did not clear the error");
        eq(Settings.calls.length, writes, "a same-state setKeepAwake wrote the store");
        eq(DesktopToolsService.keepAwake, true, "a same-state setKeepAwake changed keepAwake");
        eq(inhibitor.active, true, "a same-state setKeepAwake changed the inhibitor");

        DesktopToolsService.setKeepAwake(false);
        eq(lastWrite(), { section: "power", key: "keepAwake", value: false },
           "setKeepAwake(false) did not write false");
        eq(DesktopToolsService.keepAwake, false, "keepAwake did not follow false");
        eq(inhibitor.active, false, "the inhibitor did not follow false");

        DesktopToolsService.toggleKeepAwake();
        eq(DesktopToolsService.keepAwake, true, "toggleKeepAwake did not turn Keep Awake on");
        eq(inhibitor.active, true, "toggleKeepAwake did not activate the inhibitor");
        DesktopToolsService.setKeepAwake(false);

        DesktopToolsService.setKeepAwake(1);
        eq(DesktopToolsService.keepAwake, false,
           "setKeepAwake(1) was treated as the strict boolean true");
        DesktopToolsService.awakeError = "x";
        writes = Settings.calls.length;
        DesktopToolsService.setKeepAwake("true");
        eq(DesktopToolsService.keepAwake, false, "setKeepAwake(\"true\") was treated as true");
        eq(DesktopToolsService.awakeError, "", "a same-state string setKeepAwake did not clear the error");
        eq(Settings.calls.length, writes, "a same-state string setKeepAwake wrote the store");

        DesktopToolsService.setKeepAwake(true);
        NotificationService.reset();
        DesktopToolsService.awakeError = "";
        writes = Settings.calls.length;
        inhibitor.error = "boom";
        eq(DesktopToolsService.keepAwake, false, "an inhibitor error did not roll keepAwake back");
        eq(inhibitor.active, false, "an inhibitor error left the inhibitor active");
        eq(DesktopToolsService.awakeError, awakeMessage,
           "an inhibitor error did not set the exact awakeError text");
        eq(NotificationService.posts,
           [{ title: "Keep Awake", body: awakeMessage }],
           "an inhibitor error did not post the exact Keep Awake notification");
        eq(lastWrite(), { section: "power", key: "keepAwake", value: false },
           "an inhibitor error did not write keepAwake false");
        eq(Settings.calls.length, writes + 1,
           "an inhibitor error wrote the store more than once");

        DesktopToolsService.awakeError = "";
        NotificationService.reset();
        writes = Settings.calls.length;
        inhibitor.error = "off-boom";
        eq(Settings.calls.length, writes,
           "an inhibitor error while off wrote the store");
        eq(NotificationService.posts.length, 0,
           "an inhibitor error while off posted a notification");
        eq(DesktopToolsService.awakeError, "",
           "an inhibitor error while off changed awakeError");
        inhibitor.error = "";

        Settings.setResult = false;
        DesktopToolsService.setKeepAwake(false);
        writes = Settings.calls.length;
        DesktopToolsService.setKeepAwake(true);
        eq(lastWrite(), { section: "power", key: "keepAwake", value: true },
           "a rejected Keep Awake write was not attempted");
        eq(Settings.calls.length, writes + 1,
           "a rejected Keep Awake write produced more than one Settings call");
        eq(DesktopToolsService.keepAwake, false,
           "a rejected Keep Awake write left a local on flag");
        eq(inhibitor.active, false,
           "a rejected Keep Awake write activated the inhibitor");
        eq(DesktopToolsService.awakeError, "",
           "a rejected Keep Awake write left an error");
        Settings.setResult = true;
    }

    // ── T15-T19: Night Shift store authority, process and guard ────────────
    function testNight() {
        Settings.reset();
        NotificationService.reset();
        HyprlandRequest.reset();
        var p = nightProcess();
        check(p !== null, "the service did not create the hyprsunset Process");
        // Do not abort the process here: running is bound to nightOn, and the
        // binding must stay live for the start/stop cases below.
        p.invocations = [];
        p.starts = 0;
        p.stops = 0;
        DesktopToolsService.nightError = "";
        eq(DesktopToolsService.nightOn, false, "nightOn is not initially false");
        eq(p.running, false, "the night process is initially running");

        DesktopToolsService.setNightOn(true);
        eq(lastWrite(), { section: "system", key: "nightOn", value: true },
           "setNightOn(true) did not write the strict boolean");
        eq(DesktopToolsService.nightOn, true, "nightOn did not follow the store");
        eq(p.running, true, "the night process did not start with nightOn");
        eq(p.invocations.length, 1, "turning Night Shift on did not start one process");
        eq(p.invocations[0], ["hyprsunset", "-t", "4000"],
           "the night process command changed");

        DesktopToolsService.setNightOn(false);
        eq(lastWrite(), { section: "system", key: "nightOn", value: false },
           "setNightOn(false) did not write false");
        eq(DesktopToolsService.nightOn, false, "nightOn did not follow false");
        eq(p.running, false, "the night process did not stop with nightOn");
        DesktopToolsService.setNightOn(1);
        eq(lastWrite(), { section: "system", key: "nightOn", value: false },
           "setNightOn(1) did not normalise to false");
        eq(DesktopToolsService.nightOn, false, "setNightOn(1) turned nightOn on");

        DesktopToolsService.nightError = "old";
        DesktopToolsService.toggleNight();
        eq(DesktopToolsService.nightError, "", "toggleNight did not clear nightError");
        eq(DesktopToolsService.nightOn, true, "toggleNight did not turn Night Shift on");
        DesktopToolsService.toggleNight();
        eq(DesktopToolsService.nightOn, false, "toggleNight did not turn Night Shift off");

        DesktopToolsService.nightError = "keep";
        DesktopToolsService.setNightOn(true);
        eq(DesktopToolsService.nightError, "keep",
           "a direct setNightOn cleared nightError");
        DesktopToolsService.setNightOn(false);

        DesktopToolsService.setNightOn(false);
        p.invocations = [];
        Settings.setResult = false;
        DesktopToolsService.setNightOn(true);
        eq(lastWrite(), { section: "system", key: "nightOn", value: true },
           "a rejected Night Shift write was not attempted");
        eq(DesktopToolsService.nightOn, false,
           "a rejected Night Shift write left a local on flag");
        eq(p.running, false, "a rejected Night Shift write started the process");
        eq(p.invocations.length, 0, "a rejected Night Shift write started a process");
        Settings.setResult = true;

        Settings.system = ({ nightTemp: 5000, nightOn: false });
        p.invocations = [];
        DesktopToolsService.setNightOn(true);
        eq(p.invocations[0], ["hyprsunset", "-t", "5000"],
           "the night process did not use the current temperature");
        DesktopToolsService.setNightOn(false);

        // Temperature changes while on/running use one 40 ms live IPC request
        // and do not restart the process.
        Settings.system = ({ nightTemp: 4000, nightOn: false });
        DesktopToolsService.setNightOn(true);
        Settings.system = ({ nightTemp: 4000, nightOn: true });
        HyprlandRequest.reset();
        var starts = p.starts;
        Settings.system = ({ nightTemp: 5000, nightOn: true });
        TestClock.advance(39);
        eq(HyprlandRequest.calls.length, 0,
           "the 40 ms temperature timer fired one millisecond early");
        TestClock.advance(1);
        eq(HyprlandRequest.calls.length, 1,
           "a temperature change did not send exactly one live request");
        eq(HyprlandRequest.calls[0].socket,
           "/tmp/.hyprsunset.sock",
           "the live request used the wrong socket path");
        eq(HyprlandRequest.calls[0].command, "temperature 5000",
           "the live request did not carry the latest temperature");
        eq(p.starts, starts, "a temperature change restarted the hyprsunset process");

        HyprlandRequest.reset();
        Settings.system = ({ nightTemp: 4500, nightOn: true });
        TestClock.advance(20);
        Settings.system = ({ nightTemp: 5500, nightOn: true });
        TestClock.advance(39);
        eq(HyprlandRequest.calls.length, 0,
           "rapid temperature changes did not coalesce");
        TestClock.advance(1);
        eq(HyprlandRequest.calls.length, 1,
           "rapid temperature changes produced more than one request");
        eq(HyprlandRequest.calls[0].command, "temperature 5500",
           "the coalesced request did not use the latest temperature");

        DesktopToolsService.setNightOn(false);
        HyprlandRequest.reset();
        Settings.system = ({ nightTemp: 6000, nightOn: false });
        TestClock.advance(50);
        eq(HyprlandRequest.calls.length, 0,
           "a temperature change while Night Shift is off sent a request");

        // Exit while on: the 250 ms guard rolls the store back and notifies.
        Settings.system = ({ nightTemp: 4000, nightOn: false });
        DesktopToolsService.setNightOn(true);
        NotificationService.reset();
        DesktopToolsService.nightError = "";
        p.finish(127, "", "missing");
        eq(DesktopToolsService.nightOn, true,
           "the store was rolled back before the 250 ms guard");
        TestClock.advance(249);
        eq(DesktopToolsService.nightError, "", "the guard fired before 250 ms");
        eq(NotificationService.posts.length, 0, "the guard notified before 250 ms");
        TestClock.advance(1);
        eq(DesktopToolsService.nightOn, false,
           "the guard did not roll the store back to false");
        eq(DesktopToolsService.nightError, nightMessage,
           "the guard did not set the exact Night Shift error text");
        eq(NotificationService.posts,
           [{ title: "Night Shift", body: nightMessage }],
           "the guard did not post the exact Night Shift notification");
        eq(lastWrite(), { section: "system", key: "nightOn", value: false },
           "the guard did not write nightOn false");

        // Exit while off: the guard is silent.
        NotificationService.reset();
        DesktopToolsService.nightError = "";
        var writes = Settings.calls.length;
        p.emitExit(1);
        TestClock.advance(250);
        eq(NotificationService.posts.length, 0,
           "an exit while Night Shift was off posted a notification");
        eq(DesktopToolsService.nightError, "",
           "an exit while Night Shift was off set nightError");
        eq(Settings.calls.length, writes,
           "an exit while Night Shift was off wrote the store");
    }

    // ── T25: no external daemon, no own file, no unexpected process ---------
    function testNoExternalDaemons() {
        var calls = Settings.calls;
        for (var i = 0; i < calls.length; i++) {
            check((calls[i].section === "system" && calls[i].key === "nightOn")
                  || (calls[i].section === "power" && calls[i].key === "keepAwake"),
                  "the service wrote an unexpected settings key: " + calls[i].section + "." + calls[i].key);
        }
        var commands = ProcessLog.instances;
        for (var p = 0; p < commands.length; p++) {
            var command = commands[p].command;
            if (!command || command.length === 0) continue;
            check(command[0] === "sh" || command[0] === "bash" || command[0] === "hyprsunset",
                  "an unexpected process was started: " + command[0]);
            check(String(command).indexOf("notify-send") < 0,
                  "the service used notify-send");
            check(String(command).indexOf("dunstctl") < 0,
                  "the service used dunstctl");
            check(String(command).indexOf("makoctl") < 0,
                  "the service used makoctl");
            check(String(command).indexOf("swaync") < 0,
                  "the service used swaync");
        }
        for (var q = 0; q < Quickshell.calls.length; q++)
            check(Quickshell.calls[q][0] === "bash"
                  && hasSuffix(Quickshell.calls[q][1], "/assets/open-path.sh"),
                  "Quickshell.execDetached was used for something other than openPath");
        eq(FileDisk.writes.length, 0, "the tool service wrote a file of its own");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-desktop-tools: FAIL " + failures.length
                          + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-desktop-tools: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-desktop-tools: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        setup();
        testSurface();
        testSearchCommand();
        testDebounce();
        testCache();
        testStale();
        testProcessEdges();
        testRecents();
        testOpenPath();
        testDnd();
        testRelTime();
        testKeepAwake();
        testNight();
        testNoExternalDaemons();
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-desktop-tools: exception: " + e);
            Qt.exit(2);
        }
    }
}
