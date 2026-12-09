// Behaviour smoke for the real services/ClipboardService.qml.
//
// Run by backend-clipboard.test.sh with a temporary import path: fake
// ClipboardBridge, Settings/Paths/AppHelpers, a writable ToplevelManager,
// an identity I18n, a five-field EmojiData fixture and a TestClock. No real
// clipboard, emoji dataset, xdg-open or Wayland session is used.
import QtQml
import QtQuick
import Quickshell
import Quickshell.Wayland
import LerpSystem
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

    function baseEmoji() {
        return [
            ["😀", "grinning face", "smile happy", 0, "grinning face smile happy"],
            ["😁", "beaming face with smiling eyes", "grin", 0, "beaming face with smiling eyes grin"],
            ["🐶", "dog face", "puppy pet", 2, "dog face puppy pet"],
            ["🍎", "red apple", "fruit food", 3, "red apple fruit food"],
            ["🚀", "rocket", "space launch", 4, "rocket space launch"]
        ];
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
        eq(ClipboardService.clipState, "ok", "clipState did not reflect available bridge on startup");
        eq(ClipboardService.clipEntries, [], "clipEntries does not start empty");
        eq(ClipboardService.clipLoading, false, "clipLoading does not start false");
        eq(ClipboardService.clipDir, Paths.cache("lerp/bar"),
           "clipDir is not Paths.cache('lerp/bar')");
        eq(ClipboardService.clipTimes, ClipboardService.clipDir + "/clip-times",
           "clipTimes is not clipDir/clip-times");
        eq(ClipboardService.emojiFont, "Noto Color Emoji",
           "emojiFont does not start as Noto Color Emoji");
        eq(ClipboardService.emojiColorFont, true, "emojiColorFont does not start true");
        eq(ClipboardService.emojiSource, "bundled", "emojiSource does not start bundled");
        eq(ClipboardService.emojiList.length, 5, "the bundled emoji fixture was not attached");
        eq(ClipboardService.emojiIndex["🐶"], baseEmoji()[2],
           "emojiIndex does not map glyph to row");

        eq(ClipboardBridge.emojiFontCalls, 1, "startup did not query emojiFontInfo once");
        check(ClipboardBridge.maxEntriesCalls.length >= 1, "startup did not call setMaxEntries");
        eq(last(ClipboardBridge.maxEntriesCalls), 300, "startup did not configure 300 max entries");
        check(ClipboardBridge.startCalls.length >= 1, "startup did not call start");
        eq(last(ClipboardBridge.startCalls), ClipboardService.clipDir,
           "startup did not start ClipboardBridge with clipDir");
        eq(ClipboardBridge.active, true, "startup did not activate ClipboardBridge");
    }

    function checkFont() {
        ClipboardBridge.mockEmojiFont = ({ family: "Fake Emoji", color: true });
        ClipboardService.loadEmojiFont();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "a valid colour font did not replace emojiFont");
        eq(ClipboardService.emojiColorFont, true,
           "a valid colour font did not set emojiColorFont true");

        ClipboardBridge.mockEmojiFont = ({ family: "Bad Emoji", color: false });
        ClipboardService.loadEmojiFont();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "a non-colour font replaced emojiFont");
        eq(ClipboardService.emojiColorFont, false,
           "a non-colour font did not set emojiColorFont false");

        ClipboardBridge.mockEmojiFont = ({ family: "   ", color: true });
        ClipboardService.loadEmojiFont();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "an empty font family replaced emojiFont");
        eq(ClipboardService.emojiColorFont, true,
           "a colour font with empty family did not set emojiColorFont true");

        ClipboardBridge.mockEmojiFont = null;
        ClipboardService.loadEmojiFont();
        eq(ClipboardService.emojiFont, "Fake Emoji",
           "a null emojiFontInfo changed emojiFont");
    }

    function checkBridgeState() {
        ClipboardBridge.available = false;
        ClipboardBridge.active = false;
        eq(ClipboardService.clipState, "missing",
           "unavailable inactive bridge was not reported as missing");

        ClipboardBridge.available = true;
        eq(ClipboardService.clipState, "missing",
           "started inactive bridge did not stay missing when available is true");

        ClipboardBridge.available = false;
        ClipboardBridge.active = true;
        eq(ClipboardService.clipState, "ok",
           "active bridge did not keep clipState ok");

        ClipboardBridge.available = true;
        ClipboardBridge.active = true;
    }

    function checkGate() {
        ClipboardBridge.startCalls = [];
        ClipboardBridge.stopCalls = 0;

        Settings.bar = ({ barEnabled: false });
        eq(ClipboardService.clipWanted, false, "clipWanted stayed true with the bar off");
        eq(ClipboardService.clipHistory, true, "barEnabled false changed clipHistory");
        eq(ClipboardBridge.stopCalls, 1, "closing the bar gate did not stop ClipboardBridge");
        eq(ClipboardBridge.active, false, "ClipboardBridge stayed active after gate close");

        Settings.bar = ({});
        eq(ClipboardService.clipWanted, true, "the gate did not reopen");
        eq(ClipboardBridge.startCalls, [ClipboardService.clipDir],
           "reopening the gate did not restart ClipboardBridge");
        eq(ClipboardBridge.active, true, "ClipboardBridge did not become active on reopen");

        Settings.ready = false;
        eq(ClipboardService.clipWanted, false, "clipWanted stayed true before Settings is ready");
        eq(ClipboardBridge.stopCalls, 2, "unready Settings did not stop ClipboardBridge");
        Settings.ready = true;
        eq(ClipboardBridge.active, true, "ready Settings did not restart ClipboardBridge");

        Settings.spotlight = ({ clipHistory: false });
        eq(ClipboardService.clipWanted, false, "clipWanted ignored clipHistory false");
        eq(ClipboardService.barEnabled, true, "clipHistory false changed barEnabled");
        eq(ClipboardBridge.active, false, "clipHistory false left ClipboardBridge active");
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
        eq(ClipboardBridge.active, true, "the bridge did not return to active");
    }

    function checkListAndBridgeEntry() {
        var now = Math.floor(new Date().getTime() / 1000);
        var imgPath = ClipboardService.clipDir + "/clip/a#b?.png";
        ClipboardBridge.pushEntries([
            { id: 1, kind: "text", text: "Hello\nWorld", preview: "Hello World", ts: now },
            { id: 2, kind: "image", dims: "100x200", ext: "png", bytes: 1536, path: imgPath, ts: 0 },
            { id: 3, kind: "text", text: "https://example.com/a?b#c", preview: "https://example.com/a?b#c", ts: 0 },
            { id: 4, kind: "text", text: "#0a84ff", preview: "#0a84ff", ts: 0 }
        ]);
        eq(ClipboardService.clipLoading, false, "entriesChanged left clipLoading true");
        eq(ClipboardService.clipEntries.length, 4, "entriesChanged did not sync four entries");
        eq(ClipboardService.clipEntries[0].id, "1", "the first entry id changed");
        eq(ClipboardService.clipEntries[0].text, "Hello\nWorld", "the first entry text changed");
        eq(ClipboardService.clipEntries[0].title, "Hello World", "preview did not override text title");
        eq(ClipboardService.clipEntries[0].ext, "txt", "text entry ext was not txt");

        var img = ClipboardService.clipEntries[1];
        eq(img.kind, "image", "bridge image entry was not classified as image");
        eq(img.title, "Image 100×200", "bridge image title changed");
        eq(img.label, "Image • PNG • 1.5 KB", "bridge image label changed");
        eq(img.path, imgPath, "bridge image path was lost");
        eq(img.ext, "png", "bridge image ext was lost");
        eq(img.thumb,
           "file://" + encodeURI(imgPath).replace(/#/g, "%23").replace(/\?/g, "%3F"),
           "bridge image thumb path was not encoded");
        check(img.thumb.indexOf("%20") >= 0,
              "bridge image thumb did not URI-encode a space in clipDir");
        eq(img.sub, img.label, "a zero timestamp added a time to image sub");

        eq(ClipboardService.clipEntries[2].kind, "url", "bridge URL entry was not classified");
        eq(ClipboardService.clipEntries[2].host, "example.com", "bridge URL host changed");
        eq(ClipboardService.clipEntries[3].kind, "color", "bridge color entry was not classified");
        eq(ClipboardService.clipEntries[3].color, "#0a84ff", "bridge color value changed");

        eq(ClipboardService.formatBytes(0), "", "formatBytes(0) was not empty");
        eq(ClipboardService.formatBytes(512), "512 B", "formatBytes bytes changed");
        eq(ClipboardService.formatBytes(2048), "2.0 KB", "formatBytes KB changed");
        eq(ClipboardService.formatBytes(2 * 1024 * 1024), "2.0 MB", "formatBytes MB changed");

        ClipboardBridge.mockEntries = [{ id: 9, kind: "text", text: "Refreshed", preview: "Refreshed", ts: 0 }];
        ClipboardService.clipLoading = true;
        ClipboardService.refresh();
        eq(ClipboardService.clipLoading, false, "refresh did not clear clipLoading");
        eq(ClipboardService.clipEntries.length, 1, "refresh did not pull entries from bridge");
        eq(ClipboardService.clipEntries[0].id, "9", "refresh did not update entry id");
    }

    function checkKinds() {
        var spoofedBinary = ClipboardService.clipEntry(
            "a#b?", "[[ binary data 12.3 KB PNG 100x200 ]]", 0);
        eq(spoofedBinary.kind, "text", "a legacy binary text row was misclassified as an image");
        eq(spoofedBinary.thumb, "", "a legacy binary text row produced a thumbnail path");
        eq(spoofedBinary.sub, "Text", "a zero timestamp added a time to the text sub");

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
        ClipboardBridge.copyEntryCalls = [];
        Quickshell.calls = [];
        var runnerEntry = { id: "7", text: "runner", label: "Text", kind: "text" };
        var factory = ClipboardService.clipRunner(runnerEntry);
        check(typeof factory === "function",
              "clipRunner is an argv executor, not a row-closure factory");
        eq(Quickshell.calls, [],
           "clipRunner executed its argument instead of returning a closure");
        eq(ClipboardBridge.copyEntryCalls, [],
           "clipRunner called copyEntry before invocation");
        if (typeof factory === "function") {
            factory();
            eq(ClipboardBridge.copyEntryCalls, [7],
               "a clipRunner closure did not call ClipboardBridge.copyEntry");
        }

        var hits = ClipboardService.clipFiltered("  needle  ");
        eq(hits.length, 1, "clipFiltered did not match text case-insensitively");
        eq(hits[0].id, "0", "clipFiltered matched the wrong entry");

        ClipboardService.clipEntries[1].label = "Needle Label";
        eq(ClipboardService.clipFiltered("needle").length, 2,
           "clipFiltered did not match the label");
        Settings.spotlight = ({ clipAutoPaste: false });
        ClipboardBridge.copyEntryCalls = [];
        ClipboardService.clipFiltered("needle")[0].run();
        eq(ClipboardBridge.copyEntryCalls, [0],
           "a filtered row run did not copy its entry through ClipboardBridge");
        Settings.spotlight = ({});
    }

    function checkPickAndPaste() {
        Settings.spotlight = ({ clipAutoPaste: true });
        AppHelpers.kinds = ({ "org.terminal": "terminal" });
        ToplevelManager.activeToplevel = { appId: "org.terminal" };

        ClipboardBridge.copyEntryCalls = [];
        Quickshell.calls = [];
        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "12" }, undefined);
        eq(ClipboardBridge.copyEntryCalls, [12],
           "clipPick did not call ClipboardBridge.copyEntry(12)");
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl+shift", "v", ""],
           "a terminal did not receive Ctrl+Shift+V");
        TestClock.advance(229);
        eq(Quickshell.calls, [], "the paste chord ran before 230 ms");
        TestClock.advance(1);
        eq(last(Quickshell.calls), ClipboardService.pasteCmd,
           "the stored paste chord did not run at 230 ms");
        eq(ClipboardService.pasteCmd, ["lerp-keys", "ctrl+shift", "v", ""],
           "the paste command was cleared after running");

        var copyCount = ClipboardBridge.copyEntryCalls.length;
        ClipboardService.clipPick({ id: "not-a-number" }, false);
        eq(ClipboardBridge.copyEntryCalls.length, copyCount, "clipPick acted on a non-numeric id");

        ClipboardService.pasteCmd = null;
        ClipboardService.clipPick({ id: "13" }, false);
        eq(last(ClipboardBridge.copyEntryCalls), 13, "clipPick(paste=false) did not copy entry");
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
        ClipboardService.clipOpen({ id: "5", kind: "image", path: "/tmp/clip/5.webp" });
        eq(last(Quickshell.calls), ["xdg-open", "/tmp/clip/5.webp"],
           "clipOpen did not open an image path directly");

        Quickshell.calls = [];
        ClipboardBridge.materializeTextCalls = [];
        ClipboardBridge.mockMaterializedPaths = ({ "7": "/tmp/lerp-clip/open-7.txt", "8": "" });
        ClipboardService.clipOpen({ id: "7", kind: "text", text: "hello world" });
        eq(ClipboardBridge.materializeTextCalls, [7],
           "clipOpen text did not call ClipboardBridge.materializeText(7)");
        eq(last(Quickshell.calls), ["xdg-open", "/tmp/lerp-clip/open-7.txt"],
           "clipOpen text did not open the materialized path with xdg-open");

        Quickshell.calls = [];
        ClipboardBridge.materializeTextCalls = [];
        ClipboardService.clipOpen({ id: "8", kind: "text", text: "" });
        eq(ClipboardBridge.materializeTextCalls, [8],
           "clipOpen did not delegate empty-text lookup to materializeText");
        eq(Quickshell.calls, [], "clipOpen launched xdg-open when materializeText returned empty");

        Quickshell.calls = [];
        ClipboardBridge.materializeTextCalls = [];
        ClipboardService.clipOpen({ id: "NaN", kind: "text", text: "hello" });
        eq(ClipboardBridge.materializeTextCalls, [], "clipOpen called materializeText for a non-numeric id");
        eq(Quickshell.calls, [], "clipOpen acted on a non-numeric id");
        ClipboardBridge.mockMaterializedPaths = ({});
    }

    function checkDeleteClear() {
        var bad = { id: "x", text: "bad" };
        ClipboardService.clipEntries = [{ id: "1", text: "a" }, { id: "2", text: "b" }, bad];
        ClipboardBridge.removeEntryCalls = [];
        ClipboardService.clipDelete({ id: "1", text: "a" });
        eq(ClipboardService.clipEntries.length, 2,
           "clipDelete did not remove the row immediately");
        eq(ClipboardService.clipEntries[0].id, "2", "clipDelete removed the wrong row");
        eq(ClipboardBridge.removeEntryCalls, [1],
           "clipDelete did not call ClipboardBridge.removeEntry(1)");

        var before = ClipboardService.clipEntries.length;
        ClipboardService.clipDelete(null);
        ClipboardService.clipDelete({ id: "x" });
        eq(ClipboardService.clipEntries.length, before,
           "clipDelete acted on null or a non-numeric id");
        eq(ClipboardBridge.removeEntryCalls, [1],
           "clipDelete called removeEntry for null or a non-numeric id");

        ClipboardService.clipEntries = [{ id: "1" }, { id: "2" }];
        ClipboardBridge.wipeCalls = 0;
        ClipboardService.clipClear();
        eq(ClipboardService.clipEntries, [], "clipClear did not clear entries immediately");
        eq(ClipboardBridge.wipeCalls, 1, "clipClear did not call ClipboardBridge.wipe");
    }

    function makeEmojiRows(count) {
        var rows = [];
        for (var i = 0; i < count; i++) {
            var cat = i < 400 ? 0 : 1;
            var glyph = cat === 0 ? "A" : "B";
            rows.push([glyph, "emoji " + i, "kw " + i, cat, "emoji " + i + " kw " + i]);
        }
        return rows;
    }

    function checkEmojiLoad() {
        ClipboardService.emojiList = baseEmoji();
        ClipboardService.emojiSource = "bundled";
        ClipboardService.emojiTried = false;
        ClipboardBridge.emojiDataCalls = [];
        ClipboardBridge.mockEmojiData = makeEmojiRows(799);
        ClipboardService.ensure();
        eq(ClipboardBridge.emojiDataCalls.length, 1, "ensure did not call loadEmojiData once");
        eq(ClipboardService.emojiSource, "bundled", "fewer than 800 rows replaced the bundle");
        eq(ClipboardService.emojiList.length, 5, "fewer than 800 rows replaced the bundle rows");

        ClipboardService.ensure();
        eq(ClipboardBridge.emojiDataCalls.length, 1, "ensure retried loadEmojiData after trying once");

        ClipboardService.emojiTried = false;
        ClipboardBridge.mockEmojiData = makeEmojiRows(800).concat([["short"]]);
        ClipboardService.ensure();
        eq(ClipboardService.emojiSource, "system", "800 rows did not switch emojiSource to system");
        eq(ClipboardService.emojiList.length, 800, "system dataset did not ignore malformed row and keep 800");
        eq(ClipboardService.emojiList[0][0], "A", "first system emoji glyph changed");
        eq(ClipboardService.emojiList[799][3], 1, "last system emoji category changed");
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
        ClipboardBridge.copyTextCalls = [];
        ClipboardService.pasteCmd = null;
        ToplevelManager.activeToplevel = null;
        var picked = ["😁", "beaming face with smiling eyes", "grin", 0,
                      "beaming face with smiling eyes grin"];
        ClipboardService.emojiPick(picked);
        eq(last(Settings.patches).values,
           { emojiRecent: ["😁", "😀", "😀", "🐶"] },
           "emojiPick did not put the glyph first and keep duplicates");
        eq(ClipboardBridge.copyTextCalls, ["😁"],
           "emojiPick did not copy the glyph via ClipboardBridge.copyText");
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
        checkBridgeState();
        checkGate();
        checkListAndBridgeEntry();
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
