// Behaviour smoke for the real services/ClipboardService.qml.
//
// Run by backend-clipboard.test.sh with a temporary import path: fake
// Process/StdioCollector with controllable completion, fake Settings/Paths/
// AppHelpers, a writable ToplevelManager, an identity I18n, a five-field
// EmojiData fixture and a TestClock. No cliphist, wl-paste, wl-copy, fc-match,
// xdg-open, clipboard, emoji dataset or Wayland session is used.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import LerpTestServices 1.0

QtObject {
    id: t

    property var failures: []
    property int checks: 0
    property var initialEmoji: []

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

    function has(value, needle, message) {
        checks++;
        if (String(value).indexOf(needle) < 0)
            failures.push(message + " | missing " + needle);
    }

    function last(list) {
        return list.length === 0 ? null : list[list.length - 1];
    }

    function processContaining(needle) {
        var all = ProcessLog.all();
        for (var i = 0; i < all.length; i++) {
            var joined = "";
            for (var j = 0; j < all[i].command.length; j++)
                joined += String(all[i].command[j]) + " ";
            if (joined.indexOf(needle) >= 0) return all[i];
        }
        return null;
    }

    function probeProcess() { return processContaining("pgrep -x wl-paste"); }
    function listProcess() { return processContaining("@@TIMES@@"); }
    function textWatch() { return processContaining("wl-paste --type text --watch"); }
    function imageWatch() { return processContaining("wl-paste --type image --watch"); }
    function fontProcess() { return processContaining("fc-match -f"); }
    function emojiProcess() { return processContaining("emoji-test.txt"); }

    function baseEmoji() {
        return [
            ["😀", "grinning face", "smile happy", 0, "grinning face smile happy"],
            ["😁", "beaming face with smiling eyes", "grin", 0, "beaming face with smiling eyes grin"],
            ["🐶", "dog face", "puppy pet", 2, "dog face puppy pet"],
            ["🍎", "red apple", "fruit food", 3, "red apple fruit food"],
            ["🚀", "rocket", "space launch", 4, "rocket space launch"]
        ];
    }

    function resetProcess(process) {
        process.starts = 0;
        process.stops = 0;
        process.invocations = [];
    }

    function answerProbe(text) {
        var probe = probeProcess();
        if (!probe.running) ClipboardService.clipWatch();
        probe.finish(0, text);
    }

    function checkInitial() {
        initialEmoji = baseEmoji();
        eq(Settings.ready, true, "the Settings fixture is not ready");
        eq(Settings.bar, {}, "the Settings bar fixture is not empty");
        eq(ClipboardService.barEnabled, true, "barEnabled is not true by default");
        eq(ClipboardService.clipHistory, true, "clipHistory is not true by default");
        eq(ClipboardService.clipAutoPaste, true, "clipAutoPaste is not true by default");
        eq(ClipboardService.emojiRecent, [], "emojiRecent is not empty by default");
        eq(ClipboardService.use24h, true, "use24h is not true by default");
        eq(ClipboardService.clipWanted, true, "clipWanted is not true with ready settings");
        eq(ClipboardService.clipState, "unknown", "clipState does not start unknown");
        eq(ClipboardService.clipEntries, [], "clipEntries does not start empty");
        eq(ClipboardService.clipLoading, false, "clipLoading does not start false");
        eq(ClipboardService.clipDir, Paths.cache("lerp/bar"),
           "clipDir is not Paths.cache('lerp/bar')");
        eq(ClipboardService.clipTimes, ClipboardService.clipDir + "/clip-times",
           "clipTimes is not clipDir/clip-times");
        eq(ClipboardService.emojiFont, "Noto Color Emoji",
           "emojiFont does not start as Noto Color Emoji");
        eq(ClipboardService.emojiSource, "bundled", "emojiSource does not start bundled");
        eq(ClipboardService.emojiList.length, 5, "the bundled emoji fixture was not attached");
        eq(ClipboardService.emojiIndex["🐶"], baseEmoji()[2],
           "emojiIndex does not map glyph to row");

        var probe = probeProcess();
        check(probe !== null, "the cliphist probe process was not declared");
        check(probe.running, "the probe did not start while the gate is wanted");
        eq(probe.command.length, 5, "the probe argv is not [sh,-c,script,sh,dir]");
        eq(probe.command[0], "sh", "the probe does not run through sh");
        eq(probe.command[1], "-c", "the probe is not a -c shell command");
        eq(probe.command[3], "sh", "the probe script lacks its $0");
        eq(probe.command[4], ClipboardService.clipDir,
           "the probe did not receive clipDir as one argument");
        has(probe.command[2], "if ! command -v wl-paste", "the probe does not check wl-paste");
        has(probe.command[2], "command -v cliphist", "the probe does not check cliphist");
        has(probe.command[2], "mkdir -p \"$1/clip\"", "the probe does not create the clip cache");
        has(probe.command[2], "pgrep -x wl-paste", "the probe does not use exact pgrep");
        has(probe.command[2], "/proc/$p/cmdline", "the probe does not inspect cmdlines");
        has(probe.command[2], "echo external", "the probe cannot report external");
        has(probe.command[2], "echo ok", "the probe cannot report ok");

        var font = fontProcess();
        check(font !== null, "the font probe process was not declared");
        eq(font.command,
           ["sh", "-c", "fc-match -f '%{family[0]}|%{color}' emoji 2>/dev/null"],
           "the font probe argv changed");

        var list = listProcess();
        check(list !== null, "the cliphist list process was not declared");
        eq(list.command.length, 5, "the list argv is not [sh,-c,script,sh,dir]");
        eq(list.command[4], ClipboardService.clipDir,
           "the list process did not receive clipDir as one argument");

        var loader = emojiProcess();
        check(loader !== null, "the emoji load process was not declared");
        eq(loader.command.length, 3, "the emoji loader is not [sh,-c,script]");
        has(loader.command[2], "@@TEST@@", "the emoji loader lost the test marker");
        has(loader.command[2], "@@CLDR@@", "the emoji loader lost the CLDR marker");
        has(loader.command[2], "@@NONE@@", "the emoji loader lost the no-file marker");
    }

    function checkFont() {
        eq(ClipboardService.emojiFont, "Noto Color Emoji",
           "emojiFont changed before the font probe answered");
        fontProcess().finish(0, "Fake Emoji|true\n");
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "a valid colour font did not replace emojiFont");
        fontProcess().stdout.text = "Bad Emoji|false";
        fontProcess().stdout.streamFinished();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "an invalid font reply replaced emojiFont");
        fontProcess().stdout.text = "|true";
        fontProcess().stdout.streamFinished();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "an empty font family replaced emojiFont");
    }

    function checkProbe() {
        var probe = probeProcess();
        answerProbe("missing\n");
        eq(ClipboardService.clipState, "missing", "a missing-tools probe was not reported");
        eq(textWatch().running, false, "the text watcher started while tools are missing");
        eq(imageWatch().running, false, "the image watcher started while tools are missing");

        ClipboardService.clipWatch();
        answerProbe(" external \n");
        eq(ClipboardService.clipState, "external", "the probe reply was not trimmed");
        eq(textWatch().running, false, "the text watcher started for an external watcher");
        eq(imageWatch().running, false, "the image watcher started for an external watcher");

        ClipboardService.clipWatch();
        answerProbe("ok\n");
        eq(ClipboardService.clipState, "ok", "an ok probe was not reported");
        eq(textWatch().running, true, "the text watcher did not start for ok");
        eq(imageWatch().running, true, "the image watcher did not start for ok");
        eq(textWatch().command,
           ["wl-paste", "--type", "text", "--watch", "sh", "-c",
            ClipboardService.clipStoreCmd, "sh", ClipboardService.clipTimes],
           "the text watcher argv changed");
        eq(imageWatch().command,
           ["wl-paste", "--type", "image", "--watch", "sh", "-c",
            ClipboardService.clipStoreCmd, "sh", ClipboardService.clipTimes],
           "the image watcher argv changed");
        eq(textWatch().command[8], ClipboardService.clipTimes,
           "the times path was not passed as one argument");
        has(ClipboardService.clipStoreCmd, "cliphist store", "the store command lost cliphist store");
        has(ClipboardService.clipStoreCmd, "cliphist list | head -n1", "the store command lost the newest id");
        has(ClipboardService.clipStoreCmd, "tail -n1", "the store command does not read the last timestamp");
        has(ClipboardService.clipStoreCmd, "printf '%s\\t%s\\n'", "the store command lost its tab row");
        check(ClipboardService.clipStoreCmd.indexOf("wl-paste") < 0,
              "the watcher store spawns wl-paste instead of consuming watcher stdin");
        check(ClipboardService.clipStoreCmd.indexOf("| cliphist store") < 0,
              "the watcher store pipes another producer into cliphist store");
    }

    function checkGate() {
        ClipboardService.clipState = "ok";
        Settings.bar = ({ barEnabled: false });
        eq(ClipboardService.clipWanted, false, "clipWanted stayed true with the bar off");
        eq(ClipboardService.clipHistory, true, "barEnabled false changed clipHistory");
        eq(textWatch().running, false, "the text watcher survived a gate close");
        eq(imageWatch().running, false, "the image watcher survived a gate close");
        eq(ClipboardService.clipState, "ok", "a gate close cleared clipState");

        Settings.bar = ({});
        eq(ClipboardService.clipWanted, true, "the gate did not reopen");
        answerProbe("ok\n");
        eq(textWatch().running, true, "the watchers did not restart after the gate reopened");

        Settings.ready = false;
        eq(ClipboardService.clipWanted, false, "clipWanted stayed true before Settings is ready");
        eq(textWatch().running, false, "the text watcher ran before Settings was ready");
        Settings.ready = true;
        answerProbe("ok\n");

        Settings.spotlight = ({ clipHistory: false });
        eq(ClipboardService.clipWanted, false, "clipWanted ignored clipHistory false");
        eq(ClipboardService.barEnabled, true, "clipHistory false changed barEnabled");
        eq(textWatch().running, false, "the text watcher ran with history off");
        Settings.spotlight = ({});

        Settings.bar = ({ barEnabled: false, use24h: false });
        Settings.spotlight = ({
            clipHistory: false, clipAutoPaste: false, emojiRecent: ["😀"]
        });
        eq(ClipboardService.barEnabled, false, "barEnabled did not read false");
        eq(ClipboardService.clipHistory, false, "clipHistory did not read false");
        eq(ClipboardService.clipAutoPaste, false, "clipAutoPaste did not read false");
        eq(ClipboardService.use24h, false, "use24h did not read false");
        eq(ClipboardService.emojiRecent, ["😀"], "emojiRecent was not read");

        Settings.patches = [];
        ClipboardService.setAutoPaste(true);
        eq(Settings.patches, [{ section: "spotlight", values: { clipAutoPaste: true } }],
           "setAutoPaste did not persist exactly clipAutoPaste");
        ClipboardService.setAutoPaste(0);
        eq(last(Settings.patches).values, { clipAutoPaste: false },
           "setAutoPaste did not coerce to a boolean");

        Settings.bar = ({});
        Settings.spotlight = ({});
        eq(ClipboardService.clipWanted, true, "the gate did not return to the default");
        answerProbe("ok\n");
    }

    function checkList() {
        var list = listProcess();
        resetProcess(list);
        ClipboardService.clipLoading = false;
        ClipboardService.refresh();
        eq(ClipboardService.clipLoading, true, "refresh did not mark loading");
        eq(list.starts, 1, "refresh did not start the list process once");
        eq(list.command,
           ["sh", "-c", ClipboardService.clipListCmd, "sh", ClipboardService.clipDir],
           "the list argv changed");
        has(ClipboardService.clipListCmd, "timeout 10 cliphist list",
            "the list does not bound cliphist with timeout 10");
        has(ClipboardService.clipListCmd, "head -n 300",
            "the list does not cap the newest 300 rows");
        has(ClipboardService.clipListCmd, "tail -n 3000",
            "the list does not trim the times file to 3000 rows");
        has(ClipboardService.clipListCmd, "head -n 30",
            "the list does not decode at most 30 images");
        has(ClipboardService.clipListCmd, "mtime +3",
            "the list does not delete images older than 3 days");
        has(ClipboardService.clipListCmd, "cliphist decode",
            "the list does not decode image entries");
        has(ClipboardService.clipListCmd, "@@MISSING@@",
            "the list lost the missing marker");
        has(ClipboardService.clipListCmd, "@@TIMES@@",
            "the list lost the times marker");

        ClipboardService.refresh();
        eq(list.starts, 1, "a second refresh while loading was not single-flight");

        var now = Math.floor(new Date().getTime() / 1000);
        list.finish(0, "1\tHello\n3\tWorld\n@@TIMES@@\n1\t" + now + "\n");
        eq(ClipboardService.clipLoading, false, "a completed list did not clear loading");
        eq(ClipboardService.clipEntries.length, 2, "the list did not produce two entries");
        eq(ClipboardService.clipEntries[0].id, "1", "the list order changed");
        eq(ClipboardService.clipEntries[0].text, "Hello", "the entry content changed");
        eq(ClipboardService.clipEntries[1].id, "3", "the list dropped a row");
        eq(ClipboardService.clipState, "ok", "a successful list changed clipState away from the probe value");

        resetProcess(list);
        ClipboardService.refresh();
        list.finish(0, "@@MISSING@@\n");
        eq(ClipboardService.clipState, "missing", "the missing marker did not set clipState");
        eq(ClipboardService.clipEntries, [], "the missing marker did not clear entries");
        eq(ClipboardService.clipLoading, false, "the missing marker left loading set");

        resetProcess(list);
        ClipboardService.refresh();
        list.exitOnly(1);
        eq(ClipboardService.clipLoading, false,
           "onExited did not clear loading after a crashed list");
        ClipboardService.refresh();
        eq(list.starts, 2, "a refresh after a crash was not possible");
        list.finish(0, "1\tHello\n@@TIMES@@\n");
        eq(ClipboardService.clipState, "missing",
           "a successful list changed clipState to ok without a probe");
        ClipboardService.clipState = "ok";
    }

    function checkParse() {
        var out = "1\tOne\nBADROW\n:\tcolon\twith\ttab\n\n@@TIMES@@\n1\t100\n:\tbad\n";
        var entries = ClipboardService.clipParse(out);
        eq(entries.length, 2, "clipParse accepted a row without a tab or dropped a valid row");
        eq(entries[0].id, "1", "clipParse changed the first id");
        eq(entries[0].text, "One", "clipParse changed the first text");
        eq(entries[1].id, ":", "clipParse lost a one-character id");
        eq(entries[1].text, "colon\twith\ttab",
           "clipParse did not keep content after the first tab");
        eq(entries[1].sub, "Text", "a zero timestamp did not leave only the label");

        var nothing = ClipboardService.clipParse("@@TIMES@@\n");
        eq(nothing, [], "an empty list produced entries");
    }

    function checkKinds() {
        var image = ClipboardService.clipEntry(
            "a#b?", "[[ binary data 12.3 KB PNG 100x200 ]]", 0);
        eq(image.kind, "image", "a binary row was not classified as an image");
        eq(image.title, "Image 100×200", "the image title changed");
        eq(image.label, "Image • PNG • 12.3 KB", "the image label changed");
        eq(image.thumb,
           "file://" + encodeURI(ClipboardService.clipDir + "/clip/a#b?.img")
               .replace(/#/g, "%23").replace(/\?/g, "%3F"),
           "the image thumb path was not encoded");
        check(image.thumb.indexOf("%20") >= 0,
              "the image thumb did not URI-encode a space in clipDir");
        check(image.thumb.indexOf("root dir") < 0,
              "the image thumb left the raw clipDir in place");
        eq(image.sub, image.label, "a zero timestamp added a time to the image sub");

        var url = ClipboardService.clipEntry("2", "https://example.com/a?b#c", 0);
        eq(url.kind, "url", "an https row was not classified as a URL");
        eq(url.host, "example.com", "the URL host was not cut at / ? #");
        eq(url.label, "URL • example.com", "the URL label changed");

        var ftp = ClipboardService.clipEntry("3", "ftp://files.example.org/x", 0);
        eq(ftp.kind, "url", "an ftp row was not classified as a URL");
        var www = ClipboardService.clipEntry("4", "www.example.com/x", 0);
        eq(www.kind, "url", "a www row with a second dot was not a URL");
        eq(www.host, "www.example.com", "the www host changed");
        eq(ClipboardService.clipEntry("5", "www.example", 0).kind, "text",
           "a www row without a second dot was accepted");

        var shortColor = ClipboardService.clipEntry("6", "#abc", 0);
        eq(shortColor.kind, "color", "a 3-digit colour was not classified");
        eq(shortColor.label, "Color", "the colour label changed");
        eq(shortColor.color, "#abc", "the colour value changed");
        eq(ClipboardService.clipEntry("7", "#AABBCC", 0).kind, "color",
           "a 6-digit colour was not classified");
        eq(ClipboardService.clipEntry("8", "#aabbccdd", 0).kind, "color",
           "an 8-digit colour was not classified");
        eq(ClipboardService.clipEntry("9", "#abcd", 0).kind, "text",
           "a 4-digit colour was accepted");

        var text = ClipboardService.clipEntry("10", "plain text", 0);
        eq(text.kind, "text", "plain text was not classified as text");
        eq(text.title, "plain text", "the text title changed");
        eq(text.label, "Text", "the text label changed");
        eq(text.sub, "Text", "a zero timestamp added a time to the text sub");
    }

    function checkWhen() {
        Settings.bar = ({});
        eq(ClipboardService.clipWhen(0), "", "clipWhen(0) was not empty");
        eq(ClipboardService.clipWhen(undefined), "", "clipWhen(undefined) was not empty");

        var today = new Date();
        today.setHours(12, 0, 0, 0);
        var todayTs = Math.floor(today.getTime() / 1000);
        eq(ClipboardService.clipWhen(todayTs),
           "Copied " + Qt.formatDateTime(new Date(todayTs * 1000), "HH:mm"),
           "the today time label changed");

        var yesterday = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 1, 12, 0, 0, 0);
        var yesterdayTs = Math.floor(yesterday.getTime() / 1000);
        eq(ClipboardService.clipWhen(yesterdayTs),
           "Copied Yesterday, " + Qt.formatDateTime(new Date(yesterdayTs * 1000), "HH:mm"),
           "the yesterday time label changed");

        var old = new Date(2020, 0, 15, 9, 5, 0, 0);
        var oldTs = Math.floor(old.getTime() / 1000);
        eq(ClipboardService.clipWhen(oldTs),
           "Copied 1 Jan, " + Qt.formatDateTime(new Date(oldTs * 1000), "HH:mm"),
           "the older time label did not use the translated date");

        Settings.bar = ({ use24h: false });
        eq(ClipboardService.clipWhen(todayTs),
           "Copied " + Qt.formatDateTime(new Date(todayTs * 1000), "h:mm ap"),
           "the 12-hour time label changed");
        Settings.bar = ({});
    }

    function checkFiltered() {
        var entries = [];
        for (var i = 0; i < 160; i++)
            entries.push({
                id: String(i), text: "item " + i, kind: "text", title: "item " + i,
                label: "Text", host: "", thumb: "", color: "", sub: "Text"
            });
        entries[0].text = "Needle Here";
        ClipboardService.clipEntries = entries;
        var all = ClipboardService.clipFiltered("");
        eq(all.length, 150, "clipFiltered did not cap at 150");
        eq(all[0].confirm, false, "a filtered row did not carry confirm false");
        check(typeof all[0].run === "function", "a filtered row has no run closure");
        all[0].text = "mutated";
        eq(ClipboardService.clipEntries[0].text, "Needle Here",
           "clipFiltered returned the source objects instead of fresh rows");

        var deep = [];
        for (var j = 0; j < 260; j++)
            deep.push({
                id: String(j), text: "item " + j, kind: "text", title: "item " + j,
                label: "Text", host: "", thumb: "", color: "", sub: "Text"
            });
        deep[200].text = "DeepMatch";
        ClipboardService.clipEntries = deep;
        var deepHits = ClipboardService.clipFiltered("deepmatch");
        eq(deepHits.length, 1,
           "clipFiltered stopped scanning before an index-200 match");
        eq(deepHits[0].id, "200",
           "clipFiltered lost the index-200 match");
        var capped = ClipboardService.clipFiltered("");
        eq(capped.length, 150,
           "clipFiltered did not cap the result rows at 150 after scanning");
        eq(capped[149].id, "149",
           "clipFiltered did not keep the first 150 matches in order");
        ClipboardService.clipEntries = entries;

        Settings.spotlight = ({ clipAutoPaste: false });
        AppHelpers.shCalls = [];
        Quickshell.calls = [];
        var runnerEntry = { id: "7", text: "runner", label: "Text", kind: "text" };
        var factory = ClipboardService.clipRunner(runnerEntry);
        check(typeof factory === "function",
              "clipRunner is an argv executor, not a row-closure factory");
        eq(Quickshell.calls, [],
           "clipRunner executed its argument instead of returning a closure");
        if (typeof factory === "function") {
            factory();
            eq(last(AppHelpers.shCalls), "cliphist decode 7 | wl-copy",
               "a clipRunner closure did not pick its entry");
        }

        var hits = ClipboardService.clipFiltered("  needle  ");
        eq(hits.length, 1, "clipFiltered did not match text case-insensitively");
        eq(hits[0].id, "0", "clipFiltered matched the wrong entry");

        ClipboardService.clipEntries[1].label = "Needle Label";
        eq(ClipboardService.clipFiltered("needle").length, 2,
           "clipFiltered did not match the label");
        Settings.spotlight = ({ clipAutoPaste: false });
        AppHelpers.shCalls = [];
        ClipboardService.clipFiltered("needle")[0].run();
        eq(last(AppHelpers.shCalls), "cliphist decode 0 | wl-copy",
           "a filtered row run did not copy its entry");
        Settings.spotlight = ({});
    }

    function checkPickAndPaste() {
        Settings.spotlight = ({ clipAutoPaste: true });
        AppHelpers.kinds = ({ "org.terminal": "terminal" });
        ToplevelManager.activeToplevel = { appId: "org.terminal" };

        AppHelpers.shCalls = [];
        Quickshell.calls = [];
        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "12" }, undefined);
        eq(last(AppHelpers.shCalls), "cliphist decode 12 | wl-copy",
           "clipPick did not run cliphist decode | wl-copy");
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl+shift", "v", ""],
           "a terminal did not receive Ctrl+Shift+V");
        TestClock.advance(229);
        eq(Quickshell.calls, [], "the paste chord ran before 230 ms");
        TestClock.advance(1);
        eq(last(Quickshell.calls), ClipboardService.pasteCmd,
           "the stored paste chord did not run at 230 ms");
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl+shift", "v", ""],
           "the paste command was cleared after running");

        var shCount = AppHelpers.shCalls.length;
        ClipboardService.clipPick({ id: "not-a-number" }, false);
        eq(AppHelpers.shCalls.length, shCount, "clipPick acted on a non-numeric id");

        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "13" }, false);
        eq(ClipboardService.pasteCmd, null,
           "an explicit paste=false still queued a paste");
        TestClock.advance(300);
        eq(Quickshell.calls.length, 1, "paste=false still ran a chord");

        Settings.spotlight = ({ clipAutoPaste: false });
        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "14" }, true);
        check(ClipboardService.pasteCmd !== null, "an explicit paste=true did not queue a paste");
        TestClock.advance(230);
        eq(last(Quickshell.calls), ClipboardService.pasteCmd,
           "an explicit paste=true chord did not run");

        Settings.spotlight = ({ clipAutoPaste: true });
        ToplevelManager.activeToplevel = null;
        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "15" }, true);
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl", "v", ""],
           "no active toplevel did not use Ctrl+V");
    }

    function checkOpen() {
        Quickshell.calls = [];
        ClipboardService.clipOpen({ id: "3", kind: "url", text: "https://example.com/x" });
        eq(last(Quickshell.calls), ["xdg-open", "https://example.com/x"],
           "clipOpen did not open a URL");
        ClipboardService.clipOpen({ id: "4", kind: "url", text: "www.example.com" });
        eq(last(Quickshell.calls), ["xdg-open", "https://www.example.com"],
           "clipOpen did not prepend https:// to a www URL");

        Quickshell.calls = [];
        ClipboardService.clipOpen({ id: "5", kind: "image", label: "Image • WEBP • 12.3 KB" });
        var call = last(Quickshell.calls);
        eq(call.slice(0, 2), ["sh", "-c"], "clipOpen did not use a shell adapter");
        eq(call.slice(3), ["sh", "5", "webp"],
           "clipOpen used the wrong id/extension or $0");
        has(call[2], 'base="${XDG_RUNTIME_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}}"',
            "clipOpen lost the private runtime/cache base directory");
        has(call[2], 'd="$base/lerp-clip"',
            "clipOpen lost the lerp-clip subdirectory");
        has(call[2], 'umask 077',
            "clipOpen lost umask 077");
        has(call[2], 'cliphist decode "$1" > "$f" && exec xdg-open "$f"',
            "clipOpen does not only open after a successful decode");

        Quickshell.calls = [];
        ClipboardService.clipOpen({ id: "6", kind: "image", label: "Image • PNG • 1 KB" });
        eq(last(Quickshell.calls)[5], "png", "an image without a known label extension did not use png");
        ClipboardService.clipOpen({ id: "7", kind: "text", label: "Text" });
        eq(last(Quickshell.calls)[5], "txt", "a text entry did not use the txt extension");

        Quickshell.calls = [];
        ClipboardService.clipOpen({ id: "NaN", kind: "text", label: "Text" });
        eq(Quickshell.calls, [], "clipOpen acted on a non-numeric id");
    }

    function checkDeleteClear() {
        var bad = { id: "x", text: "bad" };
        ClipboardService.clipEntries = [{ id: "1", text: "a" }, { id: "2", text: "b" }, bad];
        Quickshell.calls = [];
        ClipboardService.clipDelete({ id: "1", text: "a" });
        eq(ClipboardService.clipEntries.length, 2,
           "clipDelete did not remove the row immediately");
        eq(ClipboardService.clipEntries[0].id, "2", "clipDelete removed the wrong row");
        var call = last(Quickshell.calls);
        eq(call.slice(0, 2), ["sh", "-c"], "clipDelete did not use a shell adapter");
        eq(call.slice(3), ["sh", "1", ClipboardService.clipDir + "/clip/1.img"],
           "clipDelete passed the wrong id/cache path");
        has(call[2], "printf '%s\\t\\n' \"$1\" | cliphist delete",
            "clipDelete lost the cliphist delete pipe");
        has(call[2], "rm -f \"$2\"", "clipDelete lost the image removal");

        var before = ClipboardService.clipEntries.length;
        var calls = Quickshell.calls.length;
        ClipboardService.clipDelete(null);
        ClipboardService.clipDelete({ id: "x" });
        eq(ClipboardService.clipEntries.length, before,
           "clipDelete acted on null or a non-numeric id");
        eq(Quickshell.calls.length, calls,
           "clipDelete ran a command for null or a non-numeric id");

        ClipboardService.clipEntries = [{ id: "1" }, { id: "2" }];
        Quickshell.calls = [];
        ClipboardService.clipClear();
        eq(ClipboardService.clipEntries, [], "clipClear did not clear entries immediately");
        eq(last(Quickshell.calls),
           ["sh", "-c", "cliphist wipe; rm -f \"$1/clip-times\" \"$1/clip/\"*",
            "sh", ClipboardService.clipDir],
           "clipClear ran the wrong wipe/cache command");
    }

    function emojiFixture(rowsPerGroup) {
        var out = "@@TEST@@\n# group: Smileys & Emotion\n";
        for (var i = 0; i < rowsPerGroup; i++)
            out += "1F600 ; fully-qualified # A E1.0 face " + i + "\n";
        out += "1F601 ; fully-qualified # A E1.0 face skin tone\n";
        out += "# group: People & Body\n";
        for (var j = 0; j < rowsPerGroup; j++)
            out += "1F602 ; fully-qualified # B E1.0 person " + j + "\n";
        out += "# group: Component\n";
        out += "1F603 ; fully-qualified # C E1.0 hair\n";
        out += "@@CLDR@@\n";
        out += '<annotation cp="A\uFE0F">grin &amp; smile</annotation>\n';
        out += '<annotation cp="A\uFE0F" type="tts">ignored tts</annotation>\n';
        return out;
    }

    function checkEmojiLoad() {
        ClipboardService.emojiList = baseEmoji();
        ClipboardService.emojiSource = "bundled";
        ClipboardService.emojiLoad("no markers here");
        eq(ClipboardService.emojiSource, "bundled", "a marker-less load replaced the bundle");
        eq(ClipboardService.emojiList.length, 5, "a marker-less load replaced the bundle rows");

        ClipboardService.emojiLoad("@@CLDR@@\n@@TEST@@\n");
        eq(ClipboardService.emojiSource, "bundled", "a reversed marker order was accepted");

        ClipboardService.emojiLoad(emojiFixture(399));
        eq(ClipboardService.emojiSource, "bundled", "fewer than 800 rows replaced the bundle");
        eq(ClipboardService.emojiList.length, 5, "fewer than 800 rows replaced the bundle rows");

        var full = emojiFixture(400);
        ClipboardService.emojiLoad(full);
        eq(ClipboardService.emojiSource, "system", "800 parsed rows did not switch to system");
        eq(ClipboardService.emojiList.length, 800, "the system dataset did not replace emojiList");
        eq(ClipboardService.emojiList[0][0], "A", "the first emoji glyph changed");
        eq(ClipboardService.emojiList[0][3], 0, "Smileys & Emotion did not map to category 0");
        eq(ClipboardService.emojiList[799][0], "B", "the second group was not appended");
        eq(ClipboardService.emojiList[799][3], 1, "People & Body did not map to category 1");
        eq(ClipboardService.emojiList[0][2], "grin & smile",
           "CLDR entities were not decoded or tts was not ignored");
        eq(ClipboardService.emojiList[0][4],
           "face 0 grin & smile", "the emoji search text was not composed");
        check(ClipboardService.emojiList[1][1].indexOf("skin tone") < 0,
              "a skin-tone variant was not skipped");

        ClipboardService.emojiLoad(emojiFixture(399));
        eq(ClipboardService.emojiList.length, 800,
           "a later bad dataset reverted the installed system list");
        eq(ClipboardService.emojiSource, "system", "a later bad dataset changed the source");

        resetProcess(emojiProcess());
        ClipboardService.emojiTried = false;
        ClipboardService.ensure();
        eq(emojiProcess().starts, 1, "ensure did not start the emoji loader once");
        ClipboardService.ensure();
        eq(emojiProcess().starts, 1, "ensure retried the emoji loader");
        emojiProcess().finish(0, full);
        eq(ClipboardService.emojiSource, "system", "the loader completion was not parsed");
    }

    function checkEmojiSearch() {
        var ranking = [
            ["A", "exact", "", 0, "exact"],
            ["B", "exact name", "", 0, "exact name"],
            ["G", "exactzzz", "", 0, "exactzzz"],
            ["C", "other", "exact", 0, "other exact"],
            ["D", "some exact thing", "", 0, "some exact thing"],
            ["E", "zzz", "", 0, "exact tail"],
            ["F", "zzz", "", 0, "aaexact"]
        ];
        ClipboardService.emojiList = ranking;
        var glyphs = [];
        var hits = ClipboardService.emojiItems("exact", 99);
        for (var i = 0; i < hits.length; i++) glyphs.push(hits[i][0]);
        eq(glyphs, ["A", "B", "G", "C", "D", "E", "F"],
           "emoji search rank order changed");

        var many = [];
        for (var j = 0; j < 250; j++)
            many.push(["g" + j, "name " + j, "", 0, "q"]);
        ClipboardService.emojiList = many;
        eq(ClipboardService.emojiItems("q", 0).length, 240,
           "emoji search did not cap at 240");

        ClipboardService.emojiList = baseEmoji();
        Settings.spotlight = ({ emojiRecent: ["🐶", "missing", "😀"] });
        var recents = ClipboardService.emojiItems("", 0);
        eq(recents.length, 2, "recents did not skip an unknown glyph");
        eq(recents[0][0], "🐶", "recents lost their stored order");
        eq(recents[1][0], "😀", "recents lost their second glyph");

        eq(ClipboardService.emojiItems("", 1).length, 2,
           "category 1 did not select stored category 0");
        eq(ClipboardService.emojiItems("", 3)[0][0], "🐶",
           "category 3 did not select stored category 2");
        eq(ClipboardService.emojiItems("", 99), [],
           "an unknown category returned rows");
        Settings.spotlight = ({});
        eq(ClipboardService.emojiItems("", 0), [], "empty recents produced rows");
    }

    function checkEmojiPick() {
        Settings.spotlight = ({});
        ClipboardService.emojiList = baseEmoji();
        var patches = Settings.patches.length;
        ClipboardService.emojiPick(null);
        eq(Settings.patches.length, patches, "emojiPick acted on null");

        Settings.spotlight = ({ emojiRecent: ["😀", "😀", "🐶"] });
        Settings.patches = [];
        Quickshell.calls = [];
        ClipboardService.pasteCmd = null;
        ToplevelManager.activeToplevel = null;
        var picked = ["😁", "beaming face with smiling eyes", "grin", 0,
                      "beaming face with smiling eyes grin"];
        ClipboardService.emojiPick(picked);
        eq(last(Settings.patches).values,
           { emojiRecent: ["😁", "😀", "😀", "🐶"] },
           "emojiPick did not put the glyph first and keep duplicates");
        eq(last(Quickshell.calls),
           ["sh", "-c", "printf %s \"$1\" | wl-copy", "sh", "😁"],
           "emojiPick did not copy the glyph with wl-copy");
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl", "v", ""],
           "emojiPick did not paste when auto-paste is on");

        Settings.spotlight = ({ emojiRecent: [], clipAutoPaste: false });
        ClipboardService.pasteCmd = null;
        ClipboardService.emojiPick(picked);
        eq(ClipboardService.pasteCmd, null,
           "emojiPick pasted with auto-paste off");

        var recent30 = [];
        for (var i = 0; i < 30; i++) recent30.push("g" + i);
        Settings.spotlight = ({ emojiRecent: recent30, clipAutoPaste: false });
        ClipboardService.emojiPick(picked);
        var saved = last(Settings.patches).values.emojiRecent;
        eq(saved.length, 24, "emoji recents were not capped at 24");
        eq(saved[0], "😁", "the capped recents lost the picked glyph");
        eq(saved[23], "g22", "the capped recents kept the wrong tail");
    }

    function finish() {
        if (failures.length > 0) {
            console.error("backend-clipboard: FAIL " + failures.length + " of " + checks + " checks");
            for (var i = 0; i < failures.length; i++)
                console.error("backend-clipboard: " + failures[i]);
            Qt.exit(1);
            return;
        }
        console.log("backend-clipboard: " + checks + " behaviour checks");
        Qt.exit(0);
    }

    function run() {
        checkInitial();
        checkFont();
        checkProbe();
        checkGate();
        checkList();
        checkParse();
        checkKinds();
        checkWhen();
        checkFiltered();
        checkPickAndPaste();
        checkOpen();
        checkDeleteClear();
        checkEmojiLoad();
        checkEmojiSearch();
        checkEmojiPick();
        finish();
    }

    Component.onCompleted: {
        try {
            run();
        } catch (e) {
            console.error("backend-clipboard: exception: " + e);
            Qt.exit(2);
        }
    }
}
