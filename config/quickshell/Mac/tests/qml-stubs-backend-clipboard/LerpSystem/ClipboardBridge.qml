pragma Singleton
import QtQml

QtObject {
    id: bridge

    property bool available: true
    property bool active: false
    readonly property int count: mockEntries.length

    property var mockEntries: []
    property var mockEmojiFont: ({ family: "Noto Color Emoji", color: true })
    property var mockEmojiData: []
    property var mockMaterializedPaths: ({})

    property var startCalls: []
    property int stopCalls: 0
    property var maxEntriesCalls: []
    property var copyTextCalls: []
    property var copyEntryCalls: []
    property var materializeTextCalls: []
    property var removeEntryCalls: []
    property int wipeCalls: 0
    property int emojiFontCalls: 0
    property var emojiDataCalls: []

    signal entriesChanged()
    signal entryAdded(int id)

    function reset() {
        available = true;
        active = false;
        mockEntries = [];
        mockEmojiFont = ({ family: "Noto Color Emoji", color: true });
        mockEmojiData = [];
        mockMaterializedPaths = ({});
        startCalls = [];
        stopCalls = 0;
        maxEntriesCalls = [];
        copyTextCalls = [];
        copyEntryCalls = [];
        materializeTextCalls = [];
        removeEntryCalls = [];
        wipeCalls = 0;
        emojiFontCalls = 0;
        emojiDataCalls = [];
    }

    function start(cacheDir) {
        var next = startCalls.slice();
        next.push(cacheDir === undefined ? "" : String(cacheDir));
        startCalls = next;
        active = available;
    }

    function stop() {
        stopCalls++;
        active = false;
    }

    function setMaxEntries(limit) {
        var next = maxEntriesCalls.slice();
        next.push(Number(limit));
        maxEntriesCalls = next;
    }

    function entries() {
        return mockEntries;
    }

    function copyText(text) {
        var next = copyTextCalls.slice();
        next.push(String(text));
        copyTextCalls = next;
        return true;
    }

    function copyEntry(id) {
        var next = copyEntryCalls.slice();
        next.push(Number(id));
        copyEntryCalls = next;
        return true;
    }

    function materializeText(id) {
        var numId = Number(id);
        var next = materializeTextCalls.slice();
        next.push(numId);
        materializeTextCalls = next;
        if (Object.prototype.hasOwnProperty.call(mockMaterializedPaths, String(numId)))
            return String(mockMaterializedPaths[String(numId)] || "");
        return numId > 0 ? "/tmp/lerp-clip/open-" + numId + ".txt" : "";
    }

    function removeEntry(id) {
        var next = removeEntryCalls.slice();
        next.push(Number(id));
        removeEntryCalls = next;
        return true;
    }

    function wipe() {
        wipeCalls++;
    }

    function emojiFontInfo() {
        emojiFontCalls++;
        return mockEmojiFont;
    }

    function loadEmojiData(path) {
        var next = emojiDataCalls.slice();
        next.push(path === undefined ? "" : String(path));
        emojiDataCalls = next;
        return mockEmojiData;
    }

    function pushEntries(list) {
        mockEntries = list;
        entriesChanged();
    }
}
